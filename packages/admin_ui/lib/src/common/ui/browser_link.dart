import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show kMiddleMouseButton;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../browser_link.dart';

/// Whether the keyboard's keys, held now, have a browser open a link in
/// another tab: ⌘ on a Mac, Ctrl elsewhere.
@internal
bool get opensInNewTab => _apple
    ? HardwareKeyboard.instance.isMetaPressed
    : HardwareKeyboard.instance.isControlPressed;

bool get _apple =>
    defaultTargetPlatform == TargetPlatform.macOS ||
    defaultTargetPlatform == TargetPlatform.iOS;

/// What the semantics node of a target that calls [onTap], and is a link to
/// [uri] unless that is null, says besides `link: true`.
///
/// With the browser's accessibility tree on, the node is an `<a>` over the
/// [BrowserLink]'s, and has the browser's menu for a link too. Its identifier
/// tells it from an app's own links.
@internal
({Uri? url, String? identifier, VoidCallback? onTap}) linkSemanticsOf(
  Uri? uri,
  VoidCallback? onTap,
) {
  if (!kIsWeb || uri == null || onTap == null) {
    return (url: uri, identifier: null, onTap: onTap);
  }
  return (
    url: browserAddress(uri),
    identifier: _identifier,
    // A click can come as this action alone, with no press ahead of it.
    onTap: () {
      if (!opensInNewTab) {
        onTap();
      } else if (!browserFollowed) {
        openInNewTab(uri);
      }
    },
  );
}

const _identifier = 'admin_ui-link';

/// Makes a tap target a link to [uri] in a browser: ⌘ or Ctrl and a click, or
/// a middle click, opens it in another tab, Shift and a click in another
/// window, a right-click brings the browser's menu for a link, and the status
/// bar shows the address. A plain click is [onTap]'s, as anywhere else.
///
/// [builder] builds the target around the tap it is given, which is [onTap]
/// left out of the clicks the browser takes. Off the web, or with no [onTap],
/// it is that target alone.
///
/// Flutter draws the page, so the browser sees no link in it: an invisible
/// `<a>` is laid under the target while the pointer is over it. One at a
/// time, it costs a long table nothing, and covers nothing that opens over
/// the page. `Link` of `url_launcher` keeps one on every target, and has a
/// plain click push the address on the `Navigator`, past [onTap].
///
/// A control inside the target, such as a row's own button or a card's
/// checkbox, keeps its clicks, whatever key is held: only its right-click is
/// the link's. It is told by its cursor, so the target's own [CursorRegion]
/// goes around this widget.
@internal
class const BrowserLink({
  super.key,
  required final Uri uri,
  required final VoidCallback? onTap,
  required final Widget Function(VoidCallback? onTap) builder,
}) extends StatefulWidget {
  @override
  State<BrowserLink> createState() => _BrowserLinkState();
}

class _BrowserLinkState extends State<BrowserLink> {
  bool _over = false;

  /// Whether the last press was on the target, not on a control in it.
  bool _own = false;

  /// Whether it had a key held that makes it the browser's.
  bool _browsers = false;

  /// Whether that key opens the link elsewhere.
  bool _opens = false;

  /// Whether it was the middle button's.
  bool _middle = false;

  void _setOver(bool over) {
    if (mounted && over != _over) setState(() => _over = over);
  }

  /// Ahead of the tap, which can wait for a second one: the keys may be up
  /// again by then.
  void _onPointerDown(PointerDownEvent event) {
    final keys = HardwareKeyboard.instance;
    _own = _isOwn(event);
    _opens = keys.isShiftPressed || opensInNewTab;
    // Ctrl and a click is a Mac's right-click.
    _browsers = _opens || (_apple && keys.isControlPressed);
    _middle = event.buttons == kMiddleMouseButton;
  }

  /// A middle click is no tap.
  void _onPointerUp(PointerUpEvent event) {
    final box = context.findRenderObject()! as RenderBox;
    if (_middle && _own && box.size.contains(event.localPosition)) _open();
  }

  /// Whether [event] lands on no control inside the target: every one shows a
  /// cursor of its own.
  bool _isOwn(PointerDownEvent event) {
    final result = HitTestResult();
    RendererBinding.instance.hitTestInView(
      result,
      event.position,
      event.viewId,
    );
    final box = context.findRenderObject();
    return !result.path
        .map((entry) => entry.target)
        .takeWhile((target) => !identical(target, box))
        .whereType<MouseTrackerAnnotation>()
        .any(
          (target) =>
              target.cursor != MouseCursor.defer &&
              // An HTML element's, which the browser shows.
              target.cursor != MouseCursor.uncontrolled,
        );
  }

  void _tap() {
    if (!_browsers) return widget.onTap?.call();
    if (_opens) _open();
  }

  /// Opens the link in another tab, unless the browser does: its own click
  /// comes after this one. It does not where the press beat the `<a>` to its
  /// place, nor on a table's cell with its accessibility tree on, which lies
  /// over it.
  void _open() => Timer.run(() {
    if (mounted && !browserFollowed) openInNewTab(widget.uri);
  });

  @override
  Widget build(BuildContext context) {
    if (!kIsWeb || widget.onTap == null) return widget.builder(widget.onTap);
    watchLinks(_identifier);
    return Listener(
      onPointerDown: _onPointerDown,
      onPointerUp: _onPointerUp,
      child: MouseRegion(
        onEnter: (_) => _setOver(true),
        onExit: (_) => _setOver(false),
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            // Under the target, so that a link inside it has its own above.
            if (_over)
              Positioned.fill(
                key: ValueKey(widget.uri),
                child: ExcludeFocus(
                  child: ExcludeSemantics(
                    child: HtmlElementView.fromTagName(
                      tagName: 'a',
                      isVisible: false,
                      hitTestBehavior: PlatformViewHitTestBehavior.transparent,
                      onElementCreated: (element) =>
                          dressLink(element, widget.uri, isOwn: () => _own),
                    ),
                  ),
                ),
              ),
            KeyedSubtree(
              key: const ValueKey('target'),
              child: widget.builder(_tap),
            ),
          ],
        ),
      ),
    );
  }
}
