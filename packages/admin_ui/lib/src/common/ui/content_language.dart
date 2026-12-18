import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/widgets.dart';

/// Tells what is under it which language it is written in. A `LaneLanguage`
/// mounts one, and answers for it outside this layer.
@internal
class const ContentLanguage({
  super.key,
  required final String code,
  required super.child,
}) extends InheritedWidget {
  static String? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ContentLanguage>()?.code;

  @override
  bool updateShouldNotify(ContentLanguage old) => code != old.code;
}
