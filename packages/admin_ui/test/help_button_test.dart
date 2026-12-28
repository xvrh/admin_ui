import 'package:admin_ui/src/common/ui/popover_menu.dart';
import 'package:admin_ui/src/fields/ui/field_shell.dart';
import 'package:admin_ui/src/fields/ui/help_button.dart';
import 'package:admin_ui/src/fields/ui/text_body.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('help opens from the field label row and keeps the field focus', (
    tester,
  ) async {
    final focusNode = FocusNode();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: FieldShell(
              label: 'Title',
              help: const HelpButton(text: 'Help body text.'),
              child: TextBody(focusNode: focusNode),
            ),
          ),
        ),
      ),
    );

    // Focus the field, then open help.
    focusNode.requestFocus();
    await tester.pump();
    expect(focusNode.hasFocus, isTrue);
    expect(find.text('Help body text.'), findsNothing);

    await tester.tap(find.text('?'));
    await tester.pumpAndSettle();
    expect(find.text('Help body text.'), findsOneWidget);
    // Read-only tip must not steal the editor's cursor.
    expect(focusNode.hasFocus, isTrue);

    // Re-tap closes.
    await tester.tap(find.text('?'));
    await tester.pumpAndSettle();
    expect(find.text('Help body text.'), findsNothing);
  });

  testWidgets('a help text taller than the screen scrolls in it, with the '
      'keyboard too', (tester) async {
    tester.view.physicalSize = const Size(800, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final text = List.filled(200, 'What to write here.').join(' ');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SizedBox(
              height: 2000,
              child: Align(
                alignment: Alignment.topLeft,
                child: HelpButton(text: text),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    final surface = tester.getRect(find.byType(PopoverMenuSurface));
    expect(surface.bottom, lessThanOrEqualTo(400 - 8));
    expect(tester.getRect(find.text(text)).height, greaterThan(1000));

    // The trigger keeps the focus, and the key still scrolls the text.
    final top = tester.getTopLeft(find.text(text)).dy;
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text(text)).dy, lessThan(top - 200));
    expect(tester.getRect(find.byType(PopoverMenuSurface)), surface);
  });
}
