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
/// What a field submits often disables it or takes it away: the keyboard is
/// then on the page, as [focusAnew] says, or in the dialog that opens as the
/// field goes, as [pageHasKeyboard] says.
@internal
void endEditing(TextEditingController controller) {
  controller.clearComposing();
  final field = FocusManager.instance.primaryFocus;
  if (field == null) return;
  focusAnew(field);
  final page = field.enclosingScope;
  SchedulerBinding.instance
    ..addPostFrameCallback((_) {
      if (page != null) pageHasKeyboard(page);
    })
    // Nothing moves on the screen, and what the app asks for after the frame
    // is not to wait for the cursor to blink.
    ..ensureVisualUpdate();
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
///
/// A dialog or a page that opens in that same frame asks for the keyboard
/// before the control goes, and Flutter then gives it to the page under it,
/// where Escape does not close the dialog. This gives it back.
@internal
bool pageHasKeyboard(FocusScopeNode page) {
  final focus = FocusManager.instance..applyFocusChangesIfNeeded();
  if (focus.primaryFocus != page) return false;
  // What is over the page can be over the navigator it is in.
  for (FocusScopeNode? at = page; at != null; at = at.enclosingScope) {
    final context = at.context;
    if (context != null && ModalRoute.isCurrentOf(context) == false) {
      at.unfocus(disposition: UnfocusDisposition.previouslyFocusedChild);
      return false;
    }
  }
  return true;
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
