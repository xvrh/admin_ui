import 'dart:js_interop';
import 'dart:ui' show Offset;
import 'dart:ui_web' as ui_web;

import 'package:web/web.dart' as web;

var _listening = false;

/// Whether the last press, or the last key, opened a menu of the kit's.
var _replaced = false;

/// Whether the browser's last press was one with Control held. With the
/// browser's accessibility tree on, Flutter tells of a press on a button or a
/// link a moment later, when the key may be up again.
bool get browserPressHasControl => _pressHasControl;
var _pressHasControl = false;

/// Keeps the browser's own menu closed where a right-click opens one of the
/// kit's, as [where] says of a position in the view of that id. Everywhere
/// else it opens.
///
/// The browser asks the page with an event each time it is about to open its
/// menu, and this answers that one time. Flutter's `BrowserContextMenu` is a
/// switch for the whole page instead, which a region has to turn back on, and
/// which selectable text reads whenever it builds: a page built while the
/// pointer was over a table had nothing for the browser to copy.
void replaceBrowserMenu(bool Function(Offset position, int viewId) where) {
  if (_listening) return;
  _listening = true;
  web.window.addEventListener(
    'contextmenu',
    ((web.MouseEvent event) {
      if (_replaced || _isAt(event, where)) event.preventDefault();
    }).toJS,
    true.toJS,
  );
  web.window.addEventListener(
    'pointerdown',
    ((web.PointerEvent event) {
      _pressHasControl = event.ctrlKey;
    }).toJS,
    true.toJS,
  );
}

/// Asked of the place, and not of the press: with the browser's accessibility
/// tree on, Flutter holds a press on a button or a link back for a moment, and
/// a Mac's browser asks for its menu before the kit has heard of it.
bool _isAt(
  web.MouseEvent event,
  bool Function(Offset position, int viewId) where,
) {
  // A key's event is of no pointer, and its position is only the middle of
  // the element that has the focus, often the whole page.
  if (event.isA<web.PointerEvent>() &&
      (event as web.PointerEvent).pointerType.isEmpty) {
    return false;
  }
  // The innermost element there. In an app that a page holds in a shadow root,
  // the event's own target is the element around that root.
  final target = event.composedPath().toDart.firstOrNull;
  if (target == null || !target.isA<web.Element>()) return false;
  final view = (target as web.Element).closest('flutter-view');
  if (view == null) return false;
  final id = int.tryParse(view.getAttribute('flt-view-id') ?? '') ?? 0;
  // Another Flutter app on the page numbers its views alike.
  if (view.parentElement != ui_web.views.getHostElement(id)) return false;
  final box = view.getBoundingClientRect();
  return where(Offset(event.clientX - box.left, event.clientY - box.top), id);
}

/// Says that a press or a key has just opened a menu of the kit's: the
/// browser's stays closed until the next one.
///
/// A Mac's browser asks for its menu as the button goes down, before the kit
/// opens its own. On Windows it asks as the button comes up, once the kit's
/// is open, and for the menu key as that is let go, wherever the pointer is.
void browserMenuReplaced() {
  _replaced = true;
  // Anew where they are there already: the key that is opening this menu is
  // on its way to them, and is not the next one.
  for (final type in const ['pointerdown', 'keydown']) {
    web.window
      ..removeEventListener(type, _next, true.toJS)
      ..addEventListener(type, _next, true.toJS);
  }
}

/// The next press or key, which may be for the browser's menu. A key held
/// down repeats and is still the same one.
final JSFunction _next = ((web.Event event) {
  if (event.isA<web.KeyboardEvent>() && (event as web.KeyboardEvent).repeat) {
    return;
  }
  _replaced = false;
  for (final type in const ['pointerdown', 'keydown']) {
    web.window.removeEventListener(type, _next, true.toJS);
  }
}).toJS;
