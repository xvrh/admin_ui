import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/widgets.dart';

/// Whether the pointer is on a field shell or focus is in its body, for a
/// capability in its label row that shows only then.
@internal
class FieldActiveScope extends InheritedWidget {
  final bool active;

  const FieldActiveScope({
    super.key,
    required this.active,
    required super.child,
  });

  /// Null outside a field.
  static bool? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FieldActiveScope>()?.active;

  @override
  bool updateShouldNotify(FieldActiveScope old) => active != old.active;
}
