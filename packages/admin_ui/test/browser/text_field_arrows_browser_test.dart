@TestOn('browser')
library;

import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// While an input method composes a word in a browser, ↑ and ↓ choose from its
// list: the field leaves them alone. Run with
// `fvm flutter test --platform chrome test/browser`.

void main() {
  testWidgets('Shift+↑ selects in a text field, but not while a word is being '
      'composed', (tester) async {
    final text = TextEditingController();
    addTearDown(text.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(defaultTokens),
        home: AdminScope(
          child: Material(child: TextField(controller: text, maxLines: 4)),
        ),
      ),
    );
    await tester.tap(find.byType(TextField), kind: .mouse);
    await tester.pumpAndSettle();
    for (final (composing, extent) in [
      (TextRange.empty, 3),
      (const TextRange(start: 8, end: 11), 11),
    ]) {
      text.value = TextEditingValue(
        text: 'one two\nthree four',
        selection: const TextSelection.collapsed(offset: 11),
        composing: composing,
      );
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
      expect(text.selection.extentOffset, extent);
    }
  }, variant: const TargetPlatformVariant({.macOS, .windows}));
}
