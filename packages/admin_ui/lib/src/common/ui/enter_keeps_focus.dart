import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';

/// The `onEditingComplete` of a text field that can hold one line, over the
/// text of [controller]: Enter ends its editing and leaves the keyboard in it.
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
    controller.clearComposing,
  _ => null,
};
