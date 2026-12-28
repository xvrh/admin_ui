import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/scheduler.dart';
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

/// Around a filter that may leave the toolbar with its menu open, as one
/// cleared from there does: the menu goes with it without closing, and the
/// toolbar is let go all the same.
@internal
class const ToolbarHolder({super.key, required final Widget child})
    extends StatefulWidget {
  @override
  State<ToolbarHolder> createState() => _ToolbarHolderState();
}

class _ToolbarHolderState extends State<ToolbarHolder> {
  /// The toolbar's [ToolbarHold.onHold], while the filter holds it.
  ValueChanged<bool>? _held;

  void _onHold(bool open) {
    final toolbar =
        _held ?? context.getInheritedWidgetOfExactType<ToolbarHold>()?.onHold;
    _held = open ? toolbar : null;
    toolbar?.call(open);
  }

  @override
  void dispose() {
    if (_held case final toolbar?) {
      // The toolbar is being built, and cannot be told to build again.
      SchedulerBinding.instance.addPostFrameCallback((_) => toolbar(false));
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      ToolbarHold(onHold: _onHold, child: widget.child);
}
