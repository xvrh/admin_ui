import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../browser_menu.dart';
import 'browser_menu_hold.dart';

/// Opens a menu where [child] is right-clicked, or where a finger
/// long-presses it, in place of the browser's own on the web. On a Mac,
/// Control and a click is a right-click too, and no click for [child].
///
/// The browser's stays closed only as it is about to open there: it opens
/// everywhere else. Where [opens] says that there is no menu to show, a
/// right-click goes to what it would have without this: to the text under
/// it, for its Copy. A text field in [child] keeps it for its own menu, and
/// text with a selection area of its own for its Copy.
///
/// What opens a menu from here, or from a key, calls [browserMenuReplaced]
/// as it does.
@internal
class const MenuPress({
  super.key,

  /// Opens the menu at a global position. Null, with no menu, leaves the
  /// presses to [child] and to what holds it, and the browser its own menu.
  required final ValueChanged<Offset>? onOpen,

  /// Whether [onOpen] has a menu to open now, asked at each right-click.
  /// Null when it always has.
  final ValueGetter<bool>? opens,

  /// What opens the menu with a long press: a finger or a pen by default,
  /// as a mouse's long press is a slow click and its menu the right
  /// button's. Null for every pointer.
  final Set<PointerDeviceKind>? longPress = const {
    PointerDeviceKind.touch,
    PointerDeviceKind.stylus,
    PointerDeviceKind.invertedStylus,
  },
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<MenuPress> createState() => _MenuPressState();
}

class _MenuPressState extends State<MenuPress> {
  final _fieldMenu = BrowserMenuHold();

  @override
  void didUpdateWidget(MenuPress old) {
    super.didUpdateWidget(old);
    if (widget.onOpen == null) _fieldMenu.over = false;
  }

  @override
  void dispose() {
    _fieldMenu.over = false;
    super.dispose();
  }

  /// Turns the browser's menu off over a text field that is not being typed
  /// in, so that Flutter opens its own: a browser that is asked before the
  /// right-click has given the field the keyboard knows of no field yet, and
  /// its menu has no Paste. In one that has the keyboard it has them all, but
  /// only over the line of text, where the browser has a field of its own: in
  /// the room around it the menu is the page's, as in any other field.
  ///
  /// Decided at each move, and once more at the press, as the keyboard comes
  /// and goes under a pointer that rests. Not for a press of the main button:
  /// a Mac's Control and a click opens the browser's menu alone, as Flutter
  /// takes it for a click.
  ///
  /// A press for the browser's menu closes the one that Flutter left open in
  /// the field: a Mac's browser keeps the release to itself, and the field
  /// does not hear of the click.
  void _onPointer(PointerEvent event) {
    RenderEditable? field;
    if (widget.onOpen != null) {
      final box = context.findRenderObject()! as RenderBox;
      final hit = BoxHitTestResult();
      box.hitTest(hit, position: box.globalToLocal(event.position));
      for (final entry in hit.path) {
        field ??= _fieldAt(entry);
      }
    }
    _fieldMenu.over =
        field != null && !field.hasFocus && event.buttons != kPrimaryButton;
    if (field != null && event is PointerDownEvent && browserMenuOn) {
      ContextMenuController.removeAny();
    }
  }

  /// Opens the menu, in place of one that a text left open elsewhere: a
  /// right-click here is not one that the text hears of.
  void _open(Offset position) {
    ContextMenuController.removeAny();
    widget.onOpen?.call(position);
  }

  @override
  Widget build(BuildContext context) {
    final onOpen = widget.onOpen;
    final opens = onOpen == null ? _never : widget.opens ?? _always;
    final child = MenuPlace(
      opens: opens,
      child: RawGestureDetector(
        behavior: HitTestBehavior.translucent,
        excludeFromSemantics: true,
        gestures: {
          _RightClick: GestureRecognizerFactoryWithHandlers<_RightClick>(
            _RightClick.new,
            (click) => click
              ..opens = opens
              ..onTapUp = ((details) => _open(details.globalPosition))
              ..onSecondaryTapUp = (details) => _open(details.globalPosition),
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          excludeFromSemantics: true,
          supportedDevices: widget.longPress,
          onLongPressStart: onOpen == null
              ? null
              : (details) => _open(details.globalPosition),
          child: widget.child,
        ),
      ),
    );
    if (!kIsWeb) return child;
    // Lets the presses through as the rest of it does. Not with `opaque`
    // false, which has it answer no hit test: what holds it, such as a
    // table's cell, would see no pointer land.
    return MouseRegion(
      hitTestBehavior: HitTestBehavior.translucent,
      onEnter: _onPointer,
      onHover: _onPointer,
      onExit: (_) => _fieldMenu.over = false,
      child: Listener(onPointerDown: _onPointer, child: child),
    );
  }
}

bool _always() => true;
bool _never() => false;

/// A right-click that opens a menu, and none where there is no menu to open.
///
/// Flutter reports a Mac's Control and a click as it is, a click of the main
/// button. This takes it at once, before what is clicked can.
///
/// While the browser's menu is on, it goes by [_opensAt], as the browser's
/// does: no place opens both.
class _RightClick extends TapGestureRecognizer {
  ValueGetter<bool> opens = _never;

  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      super.isPointerAllowed(event) &&
      (event.buttons == kPrimaryButton
          ? _isControlClick(event)
          : !browserMenuOn || _opensAt(event.position, event.viewId)) &&
      opens();

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    if (event.buttons == kPrimaryButton) resolve(GestureDisposition.accepted);
  }

  /// Not in a text field, nor in text with a selection area of its own, which
  /// have the click as they have the right-click.
  static bool _isControlClick(PointerDownEvent event) =>
      defaultTargetPlatform == TargetPlatform.macOS &&
      event.kind == PointerDeviceKind.mouse &&
      (HardwareKeyboard.instance.isControlPressed || browserPressHasControl) &&
      _opensAt(event.position, event.viewId);
}

/// Whether a right-click at [position] of the view [viewId] opens a menu of
/// the kit's, or is on an open one: whether there is a [MenuPlace] there, and
/// inside it no text field nor selection area, whose menu is its own, nor an
/// HTML element of the app's, which takes the press.
bool _opensAt(Offset position, int viewId) {
  final hit = HitTestResult();
  WidgetsBinding.instance.hitTestInView(hit, position, viewId);
  for (final entry in hit.path) {
    final target = entry.target;
    if (target is PlatformViewRenderBox ||
        target is RenderTapRegion && target.groupId == SelectableRegion ||
        _fieldAt(entry) != null) {
      return false;
    }
    if (target case RenderMetaData(metaData: MenuPlace(:final opens))
        when opens()) {
      return true;
    }
  }
  return false;
}

/// The text field that [entry] is a part of: its text, or the region that a
/// [TextField] puts around it with its padding and its icons. Not the wider
/// one that an app puts around a field and its button, to keep the keyboard
/// in the field while the button is pressed.
RenderEditable? _fieldAt(HitTestEntry entry) => switch (entry.target) {
  final RenderEditable field => field,
  final RenderTapRegion region when region.groupId == EditableText => _fieldIn(
    region,
    within: 1,
  ),
  _ => null,
};

/// The text field in [parent], no more than [within] such regions further in:
/// a field's text has one of its own, inside that of its [TextField].
RenderEditable? _fieldIn(RenderObject parent, {required int within}) {
  RenderEditable? field;
  parent.visitChildren((child) {
    if (field != null) return;
    if (child is RenderEditable) {
      field = child;
      return;
    }
    final region = child is RenderTapRegion && child.groupId == EditableText;
    final left = region ? within - 1 : within;
    if (left >= 0) field = _fieldIn(child, within: left);
  });
  return field;
}

/// Marks [child] as a place where the browser's own menu stays closed: a
/// right-click opens one of the kit's there, if [opens] says so, or is on a
/// row of an open one.
@internal
class const MenuPlace({
  super.key,
  final ValueGetter<bool> opens = _always,
  required final Widget child,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    replaceBrowserMenu(_opensAt);
    return MetaData(
      metaData: this,
      behavior: HitTestBehavior.translucent,
      child: child,
    );
  }
}
