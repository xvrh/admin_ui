/// @docImport 'focus_ring.dart';
/// @docImport 'tappable.dart';
/// @docImport 'tip.dart';
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Whether the focus shows, wherever it is: the one answer that every
/// [FocusRing], [Tappable] and [Tip] reads, as a browser's `:focus-visible`
/// is.
///
/// It shows in Flutter's keyboard highlight mode, unless the last input was a
/// press: a mouse sets that mode too, and a desktop starts in it. So a press
/// hides the ring that is up, and the next key shows it where the focus is by
/// then. An app whose [FocusManager.highlightStrategy] is
/// [FocusHighlightStrategy.alwaysTraditional] shows it after a press too.
///
/// The last input is watched once, while anything that reads the answer is
/// mounted; see [KeyboardFocusWatch].
@internal
class KeyboardFocus extends ChangeNotifier {
  static final instance = KeyboardFocus._();

  KeyboardFocus._();

  var _readers = 0;

  /// Whether the last input was a press rather than a key.
  var _pressed = false;

  bool get shows {
    final manager = FocusManager.instance;
    return manager.highlightMode == FocusHighlightMode.traditional &&
        (!_pressed ||
            manager.highlightStrategy ==
                FocusHighlightStrategy.alwaysTraditional);
  }

  /// Counts a reader in, until its [removeReader].
  void addReader() {
    if (_readers++ > 0) return;
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
    HardwareKeyboard.instance.addHandler(_onKey);
    FocusManager.instance.addHighlightModeListener(_onHighlightMode);
  }

  void removeReader() {
    if (--_readers > 0) return;
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
    HardwareKeyboard.instance.removeHandler(_onKey);
    FocusManager.instance.removeHighlightModeListener(_onHighlightMode);
    _pressed = false;
  }

  /// Shows the focus until the next press, though the last input may be one:
  /// for a row the user comes back to, whose ring says which one it was.
  void showUntilPress() => _setPressed(false);

  void _setPressed(bool pressed) {
    final shown = shows;
    _pressed = pressed;
    if (shows != shown) notifyListeners();
  }

  void _onHighlightMode(FocusHighlightMode _) => notifyListeners();

  void _onPointer(PointerEvent event) {
    if (event is PointerDownEvent) _setPressed(true);
  }

  bool _onKey(KeyEvent event) {
    // A modifier alone may be the user leaving for another window.
    if (event is KeyDownEvent && !_modifiers.contains(event.logicalKey)) {
      _setPressed(false);
    }
    return false;
  }

  static final _modifiers = {
    LogicalKeyboardKey.shiftLeft,
    LogicalKeyboardKey.shiftRight,
    LogicalKeyboardKey.controlLeft,
    LogicalKeyboardKey.controlRight,
    LogicalKeyboardKey.altLeft,
    LogicalKeyboardKey.altRight,
    LogicalKeyboardKey.metaLeft,
    LogicalKeyboardKey.metaRight,
  };
}

/// The state of a widget that shows the focus it holds, by the answer of
/// [KeyboardFocus].
///
/// It listens only while it holds the focus, so a press or a key calls the
/// focused control alone, however many a page has.
@internal
mixin KeyboardFocusWatch<W extends StatefulWidget> on State<W> {
  var _holdsFocus = false;

  /// Whether the widget holds the focus, for its state to keep up to date.
  bool get holdsFocus => _holdsFocus;
  set holdsFocus(bool holds) {
    if (holds == _holdsFocus) return;
    _holdsFocus = holds;
    holds
        ? KeyboardFocus.instance.addListener(onKeyboardFocus)
        : KeyboardFocus.instance.removeListener(onKeyboardFocus);
  }

  /// Whether the widget holds the focus and it shows.
  bool get showsFocus => _holdsFocus && KeyboardFocus.instance.shows;

  /// Called as [showsFocus] may have changed with the user's last input.
  void onKeyboardFocus() => setState(() {});

  @override
  void initState() {
    super.initState();
    KeyboardFocus.instance.addReader();
  }

  @override
  void dispose() {
    holdsFocus = false;
    KeyboardFocus.instance.removeReader();
    super.dispose();
  }
}
