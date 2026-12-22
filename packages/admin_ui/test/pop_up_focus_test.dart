import 'dart:async';

import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Each way the kit opens a pop-up over the page, by name.
final _openers =
    <String, Future<void> Function(BuildContext context, Widget body)>{
      'showModal': (context, body) =>
          showModal<void>(context, builder: (_) => Modal(body: body)),
      'showSideSheet': (context, body) =>
          showSideSheet<void>(context, builder: (_) => SideSheet(child: body)),
      'ModalAnchor.show': (context, body) =>
          ModalAnchor.of(context).show<void>(builder: (_) => Modal(body: body)),
      'ModalAnchor.showSheet': (context, body) =>
          ModalAnchor.of(context)
              .showSheet<void>(builder: (_) => SideSheet(child: body)),
    };

/// Opens [body] with [open] from a page whose own field has the keyboard.
Future<void> _open(
  WidgetTester tester,
  Future<void> Function(BuildContext context, Widget body) open,
  Widget body,
) async {
  late BuildContext page;
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(defaultTokens),
      home: AdminScope(
        child: Scaffold(
          body: Builder(
            builder: (context) {
              page = context;
              return const InputField(label: 'Page', autofocus: true);
            },
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  expect(_typesIn(tester), 'Page');
  open(page, body);
  await tester.pumpAndSettle();
}

/// The label of the field that has the keyboard, or null for none. Tests
/// here read it rather than enter text in a field, which focuses it first.
String? _typesIn(WidgetTester tester) {
  for (final field in find.byType(InputField).evaluate()) {
    final editable = tester.state<EditableTextState>(
      find.descendant(
        of: find.byWidget(field.widget),
        matching: find.byType(EditableText),
      ),
    );
    if (editable.widget.focusNode.hasPrimaryFocus) {
      return (field.widget as InputField).label;
    }
  }
  return null;
}

/// A form whose field asks for the keyboard once [ready] is.
class const _Loading(final Future<void> ready) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: ready,
    builder: (context, snapshot) =>
        snapshot.connectionState == ConnectionState.done
        ? const InputField(label: 'Loaded', autofocus: true)
        : const Text('Loading'),
  );
}

void main() {
  for (final MapEntry(key: name, value: open) in _openers.entries) {
    group(name, () {
      testWidgets('a field with autofocus has the keyboard as it opens, and '
          'gives it back', (tester) async {
        await _open(
          tester,
          open,
          const Column(
            children: [
              InputField(label: 'First'),
              InputField(label: 'Asks', autofocus: true),
            ],
          ),
        );
        expect(_typesIn(tester), 'Asks');
        tester.testTextInput.enterText('typed');
        await tester.pump();
        expect(find.text('typed'), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.byType(InputField), findsOneWidget);
        expect(_typesIn(tester), 'Page');
      });

      testWidgets('a field that comes in later has it too', (tester) async {
        final ready = Completer<void>();
        await _open(tester, open, _Loading(ready.future));
        expect(find.text('Loading'), findsOneWidget);
        expect(_typesIn(tester), isNull);

        ready.complete();
        await tester.pumpAndSettle();
        expect(_typesIn(tester), 'Loaded');
      });

      testWidgets('with none that asks, no field has it, Tab goes round the '
          'pop-up, and Escape closes it', (tester) async {
        final pressed = <String>[];
        await _open(
          tester,
          open,
          Row(
            children: [
              Button('One', onPressed: () => pressed.add('One')),
              Button('Two', onPressed: () => pressed.add('Two')),
            ],
          ),
        );
        expect(_typesIn(tester), isNull);
        for (var i = 0; i < 3; i++) {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pump();
        }
        expect(pressed, ['One', 'Two', 'One']);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text('One'), findsNothing);
      });

      testWidgets('Escape closes it before anything has been focused', (
        tester,
      ) async {
        await _open(tester, open, const Text('Body'));
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text('Body'), findsNothing);
        expect(_typesIn(tester), 'Page');
      });
    });
  }

  testWidgets('Escape closes a side sheet a click outside does not', (
    tester,
  ) async {
    await _open(
      tester,
      (context, body) => showSideSheet<void>(
        context,
        barrierDismissible: false,
        builder: (_) => SideSheet(child: body),
      ),
      const Text('Body'),
    );
    await tester.tapAt(const Offset(20, 300));
    await tester.pumpAndSettle();
    expect(find.text('Body'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Body'), findsNothing);
  });
}
