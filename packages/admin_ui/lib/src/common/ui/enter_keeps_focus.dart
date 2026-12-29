import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// The `onEditingComplete` of a text field that can hold one line, over the
/// text of [controller]: Enter ends its editing and leaves the keyboard in it,
/// as [endEditing] does.
///
/// Flutter's own lets go of it. What is typed next then goes nowhere, and Tab
/// starts again from the top of the page, where a browser's fields keep the
/// cursor. The field's `onSubmitted` is called either way.
///
/// Null, which is Flutter's own, on a phone or a tablet, where the key is the
/// on-screen keyboard's and closes it; and for a field whose [action] is to
/// move to the next one or the previous one, which it does everywhere.
///
/// A field that writes its text out as it is left has to do it on Enter too,
/// in its `onSubmitted`.
///
/// Every text field of the kit that can hold one line is given it, except the
/// search box of a pop-up, which answers Enter itself.
@internal
VoidCallback? enterKeepsFocus(
  TextEditingController controller, {
  TextInputAction? action,
}) => switch ((defaultTargetPlatform, action)) {
  (_, TextInputAction.next || TextInputAction.previous) => null,
  (TargetPlatform.macOS || TargetPlatform.windows || TargetPlatform.linux, _) =>
    () => endEditing(controller),
  _ => null,
};

/// Ends the editing of the text field over [controller], which has the
/// keyboard and keeps it.
///
/// What a field submits often disables it or takes it away, at once or when a
/// server has answered: the keyboard is then on the page, as [focusAnew] says,
/// or in the dialog that opens as the field goes, as [handOver] says.
@internal
void endEditing(TextEditingController controller) {
  controller.clearComposing();
  final focus = FocusManager.instance;
  final field = focus.primaryFocus;
  if (field == null) return;
  focusAnew(field);
  if (field.enclosingScope case final page?) {
    _ended[page] = field;
    focus
      // Another Enter in the field does not add a second one.
      ..removeListener(_onKeyboardMoved)
      ..addListener(_onKeyboardMoved);
    SchedulerBinding.instance.addPostFrameCallback((_) => _leavePage(page));
  }
  // Nothing moves on the screen, and what the app asks for after the frame
  // is not to wait for the cursor to blink.
  SchedulerBinding.instance.ensureVisualUpdate();
}

/// The field of each page whose editing ended last, for as long as it is the
/// one its page has the keyboard on, or gives it back to once what is over the
/// page closes.
final Map<FocusScopeNode, FocusNode> _ended = {};

/// Listens to where the keyboard is, until it has left every field of [_ended]:
/// the app can ask something in a dialog, or wait for its server, before it
/// takes the field away.
void _onKeyboardMoved() {
  final left = [
    for (final MapEntry(key: page, value: field) in _ended.entries)
      if (page.focusedChild != field) page,
  ];
  // Out of the map first: a page left moves the keyboard, which is heard here.
  left.forEach(_ended.remove);
  if (_ended.isEmpty) FocusManager.instance.removeListener(_onKeyboardMoved);
  left.forEach(_leavePage);
}

/// Hands over the keyboard that a field has left to [page]. A control of the
/// page that the app gave it to keeps it.
void _leavePage(FocusScopeNode page) {
  if (pageHasKeyboard(page)) handOver(page);
}

/// Gives [node] the keyboard, or leaves it there, and has the page forget which
/// of its controls had it before.
///
/// When a control with the keyboard is disabled or goes, Flutter gives the
/// keyboard to the last one the page remembers, and the next Enter presses
/// that. After this the page has none: the keyboard is on the page itself,
/// where Tab starts from the top, unless the app gives it to a control.
@internal
void focusAnew(FocusNode node) => node
  ..requestFocus()
  // Letting go is what makes the page forget. Asked for again at once, the
  // keyboard has not moved for anything that listens.
  ..unfocus()
  ..requestFocus();

/// Whether [page] itself has the keyboard, and none of its controls nor
/// anything over it. To be asked after the frame that took the control that had
/// it from the page, or disabled it.
@internal
bool pageHasKeyboard(FocusScopeNode page) {
  final focus = FocusManager.instance..applyFocusChangesIfNeeded();
  return focus.primaryFocus == page;
}

/// Gives the keyboard to what is over [page], a dialog or another page, if
/// [page] or one of its controls has it. Returns whether it did. To be called
/// after the frame that took the control that had it from the page, or disabled
/// it.
///
/// A dialog or a page that opens in that same frame asks for the keyboard
/// before the control goes, and Flutter then gives it to the page under it,
/// where Escape does not close the dialog and Enter can press another control.
@internal
bool handOver(FocusScopeNode page) {
  FocusManager.instance.applyFocusChangesIfNeeded();
  if (!page.hasFocus) return false;
  // The outermost scope that is covered lets go, or the keyboard would stay
  // under the dialog: a side sheet has a scope of its own in the page's, and
  // what is over the page can be over the navigator it is in.
  FocusScopeNode? covered;
  for (FocusScopeNode? at = page; at != null; at = at.enclosingScope) {
    final context = at.context;
    if (context != null && ModalRoute.isCurrentOf(context) == false) {
      covered = at;
    }
  }
  covered?.unfocus(disposition: UnfocusDisposition.previouslyFocusedChild);
  return covered != null;
}

/// An `onKeyEvent` that takes the repeats of an Enter held down, for a field
/// whose Enter moves the keyboard to another of its controls, which the repeats
/// would press.
@internal
KeyEventResult dropHeldEnter(FocusNode _, KeyEvent event) {
  final enter =
      event.logicalKey == LogicalKeyboardKey.enter ||
      event.logicalKey == LogicalKeyboardKey.numpadEnter;
  return enter && event is KeyRepeatEvent
      ? KeyEventResult.handled
      : KeyEventResult.ignored;
}
