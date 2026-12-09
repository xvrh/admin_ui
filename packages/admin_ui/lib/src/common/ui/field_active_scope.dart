import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/widgets.dart';

/// Whether the pointer is on a field shell or focus is in its body, for a
/// capability in its label row that shows only then.
@internal
class const FieldActiveScope({
  super.key,
  required final bool active,
  required super.child,
}) extends InheritedWidget {
  /// Null outside a field.
  static bool? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FieldActiveScope>()?.active;

  @override
  bool updateShouldNotify(FieldActiveScope old) => active != old.active;
}
