import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show TextInputAction;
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
/// then on the page, as [focusAnew] says.
@internal
void endEditing(TextEditingController controller) {
  controller.clearComposing();
  if (FocusManager.instance.primaryFocus case final field?) focusAnew(field);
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
