import 'dart:async';
import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

/// [uri] in full, as the browser shows and copies it. The address of a page
/// of the app, which has no scheme, goes through the app's
/// [ui_web.UrlStrategy] first, which writes it after a `#` or under the
/// folder the app is served from.
Uri browserAddress(Uri uri) {
  if (uri.hasScheme) return uri;
  final written = ui_web.urlStrategy?.prepareExternalUrl('$uri') ?? '$uri';
  return Uri.parse(web.URL(written, web.document.baseURI).href);
}

/// Makes [element], an `<a>` that lies under the pointer, a link to [uri] for
/// what only a browser does with one: opening it in another tab or window,
/// its own menu, and the address in its status bar. A plain click is left to
/// Flutter, which hears of every press on the element.
///
/// [isOwn] is asked at each click that would open it elsewhere whether the
/// press was for the link, rather than for a button on it.
void dressLink(Object element, Uri uri, {required bool Function() isOwn}) {
  final link = element as web.HTMLAnchorElement;
  final onClick = ((web.MouseEvent event) => _onClick(event, isOwn)).toJS;
  link
    ..href = '${browserAddress(uri)}'
    ..rel = 'noopener'
    ..tabIndex = -1
    ..draggable = false
    // The default of an `<a>`, inline, has no size.
    ..style.display = 'block'
    // Flutter's own cursor.
    ..style.cursor = 'inherit'
    ..addEventListener(
      'pointerdown',
      ((web.PointerEvent event) => _onPress(link, event)).toJS,
    )
    // It would give the element the keyboard, and start a drag of its
    // address.
    ..addEventListener(
      'mousedown',
      ((web.Event event) => event.preventDefault()).toJS,
    )
    ..addEventListener('click', onClick)
    ..addEventListener('auxclick', onClick);
}

/// Has the browser follow its link on this click, where that is for it to do.
void _onClick(web.MouseEvent event, bool Function() isOwn) {
  // The right button's, which opened the menu.
  if (event.button == 2) return;
  if (_opensElsewhere(event) && isOwn()) {
    _followed = true;
  } else {
    event.preventDefault();
  }
}

bool _followed = false;

/// Whether the browser has opened a link for the last press.
bool get browserFollowed => _followed;

/// What Flutter's engine does for a press on the page it draws, and not for
/// one on an HTML element: the view follows the pointer out of the window,
/// for a drag, and has the keyboard.
void _onPress(web.Element link, web.PointerEvent event) {
  final view = link.closest('flutter-view') as web.HTMLElement?;
  if (view == null) return;
  if (event.button == 0 &&
      !event.shiftKey &&
      !event.ctrlKey &&
      !event.metaKey) {
    view.setPointerCapture(event.pointerId);
  }
  Timer.run(() {
    if (!view.contains(web.document.activeElement)) {
      view.focus(web.FocusOptions(preventScroll: true));
    }
  });
}

/// Whether the browser opens a link elsewhere on this click. An older Safari
/// sends a plain one for the middle button.
bool _opensElsewhere(web.MouseEvent event) =>
    event.button == 1 ||
    event.shiftKey ||
    (_apple ? event.metaKey : event.ctrlKey);

bool get _apple =>
    defaultTargetPlatform == TargetPlatform.macOS ||
    defaultTargetPlatform == TargetPlatform.iOS;

/// Opens [uri] in another tab: behind this one, as for a link clicked with ⌘
/// or Ctrl, or in front, which is the browser's choice.
void openInNewTab(Uri uri) {
  final link = web.document.createElement('a') as web.HTMLAnchorElement
    ..href = '${browserAddress(uri)}'
    // For a browser that takes no notice of the keys below.
    ..target = '_blank'
    ..rel = 'noopener';
  link.dispatchEvent(
    web.MouseEvent(
      'click',
      web.MouseEventInit(cancelable: true, metaKey: _apple, ctrlKey: !_apple),
    ),
  );
}

bool _watching = false;

/// Has the links of Flutter's semantics nodes behave as [dressLink]'s: with
/// the browser's accessibility tree on, a node with a `linkUrl` is an `<a>`
/// over them, and a plain click would load its address over the page. They
/// are told by the [identifier] of their node.
void watchLinks(String identifier) {
  if (_watching) return;
  _watching = true;

  void listen<E extends web.Event>(String type, void Function(E event) on) =>
      web.window.addEventListener(
        type,
        ((web.Event event) => on(event as E)).toJS,
        // Before the engine, which stops some of them there.
        web.AddEventListenerOptions(capture: true),
      );

  void onClick(web.MouseEvent event) {
    final target = event.target;
    if (!target.isA<web.Element>()) return;
    final element = target! as web.Element;
    final link = element.closest('a');
    if (link?.getAttribute('flt-semantics-identifier') != identifier) return;
    // Another control's node inside the link's has the same mark as it.
    _onClick(event, () => element.closest('[flt-tappable],input,a') == link);
  }

  listen('pointerdown', (_) => _followed = false);
  listen('click', onClick);
  listen('auxclick', onClick);
}
