import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The focus rings drawn on screen in the colours of [tokens], by any widget:
/// an outline in the ring's own colour and width. A [FocusRing] that is told
/// it is focused may draw none, so a test looks for these.
Finder paintedRings(AdminTokens tokens) => find.byWidgetPredicate((w) {
  if (w is! DecoratedBox) return false;
  final decoration = w.decoration;
  if (decoration is! BoxDecoration) return false;
  final border = decoration.border;
  return border is Border &&
      border.isUniform &&
      border.top.style == BorderStyle.solid &&
      border.top.color == tokens.palette.focusRing &&
      border.top.width == tokens.focus.width;
});

/// A click of the mouse on [target]. The default pointer of a test is an
/// Android finger, which no ring shows after.
Future<void> clickOn(WidgetTester tester, Finder target) =>
    clickAt(tester, tester.getCenter(target));

Future<void> clickAt(WidgetTester tester, Offset at) async {
  await tester.tapAt(at, kind: PointerDeviceKind.mouse);
  await tester.pumpAndSettle();
}
