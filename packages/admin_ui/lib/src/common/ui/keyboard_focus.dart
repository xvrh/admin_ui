/// @docImport 'button.dart';
/// @docImport 'focus_ring.dart';
/// @docImport 'press_focus.dart';
/// @docImport 'tappable.dart';
/// @docImport 'tip.dart';
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Whether the focus of the app shows where it is: the one answer that every
/// [FocusRing], [Tappable] and [Tip] reads, as a browser's `:focus-visible`
/// is.
///
/// It is settled as the focus arrives somewhere, and holds until it moves on:
/// it shows, unless the last input was a press. From then on a key shows it,
/// but a press that leaves the focus where it is hides nothing: the next
/// Enter still goes there. What sends the user somewhere on purpose shows it
/// whatever the last input was; see [show] and [showOnReturn].
///
/// All of it in Flutter's keyboard highlight mode, which a desktop starts in
/// and a mouse leaves on. A finger turns it off, and the next key on. An app
/// whose [FocusManager.highlightStrategy] is
/// [FocusHighlightStrategy.alwaysTraditional] shows the focus after a press
/// too.
@internal
class KeyboardFocus {
  static KeyboardFocus? _last;

  /// The one of the app's [FocusManager], which it follows from the first
  /// read on. Each test has a manager of its own, and so another answer.
  static KeyboardFocus get instance {
    final manager = FocusManager.instance;
    if (_last case final last? when last._manager == manager) return last;
    _last?._leave();
    return _last = KeyboardFocus._(manager);
  }

  /// Hears the user's inputs from now on, for a widget that reads the answer
  /// once the focus comes to it.
  static void watch() => instance;

  final FocusManager _manager;

  KeyboardFocus._(this._manager) {
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
    HardwareKeyboard.instance.addHandler(_onKey);
    _manager
      ..addListener(_onFocus)
      ..addHighlightModeListener(_onHighlightMode);
  }

  /// The manager is gone, and what listened to it with it.
  void _leave() {
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
    HardwareKeyboard.instance.removeHandler(_onKey);
  }

  final _listeners = ObserverList<VoidCallback>();

  /// Whether the last input was a press rather than a key.
  bool get pressed => _pressed;
  var _pressed = false;

  /// The key that is down, if the last input was one; no modifier. Not what
  /// [HardwareKeyboard] says: a browser tells no release of a key that took the
  /// user out of the page, and it holds on to that one for good.
  LogicalKeyboardKey? get keyDown => _keyDown;
  LogicalKeyboardKey? _keyDown;

  /// What has the focus, as last seen, and whether it shows there.
  FocusNode? _focus;
  var _shown = true;

  /// The nodes the focus shows on as it next arrives there.
  final _awaited = Expando<bool>();

  /// The control whose press or key may be opening something, while it has the
  /// focus.
  FocusNode? _opener;

  /// The last answer the listeners were told.
  bool? _told;

  /// Whether Flutter's keyboard highlight mode is on.
  bool get highlights =>
      _manager.highlightMode == FocusHighlightMode.traditional;

  bool get shows {
    _follow();
    return highlights &&
        (_shown ||
            _manager.highlightStrategy ==
                FocusHighlightStrategy.alwaysTraditional);
  }

  /// Settles whether the focus shows where it has arrived. A read does it too:
  /// a control hears of its focus before the listeners of the manager do.
  ///
  /// The root scope has the focus while the window is left, and gives it back
  /// to the control that had it, as it was.
  void _follow() {
    final focus = _manager.primaryFocus;
    if (focus == null || focus == _focus || focus == _manager.rootScope) return;
    if (_opener case final opener?) _awaited[opener] = true;
    _opener = null;
    _focus = focus;
    _shown = !_pressed || _awaited[focus] == true;
    _awaited[focus] = null;
  }

  /// Shows the focus on [node] whatever the last input was, now if it has it
  /// or as it next arrives there, and until it moves on: the user is sent
  /// there, and finds the place by it.
  void show(FocusNode node) {
    if (!node.hasPrimaryFocus) {
      _awaited[node] = true;
      return;
    }
    _follow();
    _shown = true;
    _tell();
  }

  /// Shows the focus on [node] as it comes back from what its control is about
  /// to open, a click on Back included. An input before the focus has left it
  /// says that nothing was opened.
  void showOnReturn(FocusNode node) {
    if (node.hasPrimaryFocus) _opener = node;
  }

  /// Takes a [show] or [showOnReturn] back, as a press gives [node] the focus;
  /// see [focusOnPress].
  void forget(FocusNode node) => _awaited[node] = null;

  /// Calls [listener] as [shows] changes, and the highlight mode with it.
  void addListener(VoidCallback listener) => _listeners.add(listener);

  void removeListener(VoidCallback listener) => _listeners.remove(listener);

  /// Compared with what was told last, not with what it was before this input:
  /// a new [FocusManager.highlightStrategy] alone tells no one.
  void _tell() {
    final shows = this.shows;
    if (shows == _told) return;
    _told = shows;
    for (final listener in _listeners.toList()) {
      if (_listeners.contains(listener)) listener();
    }
  }

  void _onFocus() {
    // The window is left.
    if (_manager.primaryFocus == _manager.rootScope) _keyDown = null;
    _tell();
  }

  void _onHighlightMode(FocusHighlightMode _) {
    // A pinned focus shows by the mode alone.
    _told = null;
    _tell();
  }

  void _onPointer(PointerEvent event) {
    if (event is! PointerDownEvent) return;
    _pressed = true;
    _keyDown = null;
    _opener = null;
    _tell();
  }

  bool _onKey(KeyEvent event) {
    if (event is KeyUpEvent && event.logicalKey == _keyDown) _keyDown = null;
    if (event is! KeyDownEvent) return false;
    if (!isModifier(event.logicalKey)) {
      _pressed = false;
      _keyDown = event.logicalKey;
      _opener = null;
      // Hidden, it may be so by a build that nobody was told of: the first one
      // after the app stopped asking for the highlight always.
      if (!_shown) _told = null;
      _shown = true;
    }
    _tell();
    return false;
  }

  /// Whether [key] is a modifier, which shows nothing alone: it may be the
  /// user leaving for another window.
  static bool isModifier(LogicalKeyboardKey key) => _modifiers.contains(key);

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
/// It listens only while it holds the focus, so a key calls the focused
/// control alone, however many a page has.
@internal
mixin KeyboardFocusWatch<W extends StatefulWidget> on State<W> {
  final _keyboardFocus = KeyboardFocus.instance;
  var _holdsFocus = false;

  /// Whether the widget holds the focus, for its state to keep up to date.
  bool get holdsFocus => _holdsFocus;
  set holdsFocus(bool holds) {
    if (holds == _holdsFocus) return;
    _holdsFocus = holds;
    holds
        ? _keyboardFocus.addListener(onKeyboardFocus)
        : _keyboardFocus.removeListener(onKeyboardFocus);
  }

  /// Whether the widget holds the focus and it shows.
  bool get showsFocus => _holdsFocus && _keyboardFocus.shows;

  /// Called as [showsFocus] may have changed with the user's last input.
  void onKeyboardFocus() => setState(() {});

  @override
  void dispose() {
    holdsFocus = false;
    super.dispose();
  }
}

/// Says whether the focused state of a control is [pinned] on it, through its
/// [Button.statesController] or a [Tappable]'s, with the focus itself
/// elsewhere. The [FocusRing] of the control, [child] or below it, then shows
/// it whatever the last input was.
@internal
class const FocusPin({
  super.key,
  required final bool pinned,
  required super.child,
}) extends InheritedWidget {
  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FocusPin>()?.pinned ?? false;

  @override
  bool updateShouldNotify(FocusPin oldWidget) => pinned != oldWidget.pinned;
}
