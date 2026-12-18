import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/widgets.dart';

/// How a filter tells the toolbar around it that its menu is open.
///
/// What is picked in the menu makes the filters wider, and a toolbar short of
/// room makes way for them: it would move the filter, and the menu with it,
/// from under the pointer. It stays as it is until the menu closes instead.
@internal
class const ToolbarHold({
  super.key,
  required final ValueChanged<bool> onHold,
  required super.child,
}) extends InheritedWidget {
  static void hold(BuildContext context, bool open) =>
      context.getInheritedWidgetOfExactType<ToolbarHold>()?.onHold(open);

  @override
  bool updateShouldNotify(ToolbarHold oldWidget) => false;
}
