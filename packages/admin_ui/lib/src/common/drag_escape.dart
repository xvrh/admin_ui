import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Listens for Escape while something is dragged, to call the drag off, or
/// while a chart's card shows, to put it away.
///
/// It hears the key before any widget does, and keeps the whole press from
/// them, its repeats and its release included: the press that puts a card
/// back must not also close the dialog around it.
class DragEscape {
  /// Calls the drag off.
  final VoidCallback onEscape;

  bool _dragging = false;

  /// Whether the press that called a drag off is still down.
  bool _pressed = false;

  DragEscape(this.onEscape);

  /// A drag starts.
  void start() {
    if (_dragging) return;
    _dragging = true;
    // Once, though it is still there for the last drag's press.
    FocusManager.instance
      ..removeEarlyKeyEventHandler(_onKey)
      ..addEarlyKeyEventHandler(_onKey);
  }

  /// The drag is over, called off or not.
  void end() {
    _dragging = false;
    if (!_pressed) dispose();
  }

  void dispose() {
    _dragging = _pressed = false;
    FocusManager.instance.removeEarlyKeyEventHandler(_onKey);
  }

  KeyEventResult _onKey(KeyEvent event) {
    if (event.logicalKey != LogicalKeyboardKey.escape) {
      return KeyEventResult.ignored;
    }
    if (_dragging && event is KeyDownEvent) {
      _pressed = true;
      onEscape();
      return KeyEventResult.handled;
    }
    if (!_pressed) return KeyEventResult.ignored;
    if (event is KeyRepeatEvent) return KeyEventResult.handled;
    // Released, or pressed anew when its release was never heard, as in a
    // window that lost the keyboard meanwhile.
    _pressed = false;
    if (!_dragging) dispose();
    return event is KeyUpEvent
        ? KeyEventResult.handled
        : KeyEventResult.ignored;
  }
}
