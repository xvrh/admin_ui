import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _kind = ValueKey('kind');
const _owner = ValueKey('owner');

/// Two selects side by side, as a page's filters are.
Widget _filters() {
  String? kind = 'all';
  String? owner = 'anyone';
  return MaterialApp(
    theme: buildAppTheme(defaultTokens),
    home: Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(40),
        child: StatefulBuilder(
          builder: (context, setState) => Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Select<String>(
                key: _kind,
                width: 180,
                value: kind,
                options: const [
                  SelectOption(value: 'all', label: 'All kinds'),
                  SelectOption(value: 'note', label: 'Note'),
                ],
                onChanged: (v) => setState(() => kind = v),
              ),
              const SizedBox(width: 24),
              Select<String>(
                key: _owner,
                width: 180,
                value: owner,
                options: const [
                  SelectOption(value: 'anyone', label: 'Anyone'),
                  SelectOption(value: 'me', label: 'Me'),
                ],
                onChanged: (v) => setState(() => owner = v),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The select that holds the focus, by its key.
Key? _focused() {
  Key? key;
  FocusManager.instance.primaryFocus?.context?.visitAncestorElements((e) {
    if (e.widget is Select) {
      key = e.widget.key;
      return false;
    }
    return true;
  });
  return key;
}

Finder _button(Key select) => find.descendant(
  of: find.byKey(select),
  matching: find.byType(FieldTrigger),
);

Future<TestGesture> _mouse(WidgetTester tester) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(mouse.removePointer);
  await mouse.addPointer(location: const Offset(700, 500));
  return mouse;
}

Future<void> _click(WidgetTester tester, TestGesture mouse, Offset at) async {
  await mouse.moveTo(at);
  await mouse.down(at);
  await mouse.up();
  await tester.pumpAndSettle();
}

/// Opens the first select, then the second straight from the first's list.
Future<TestGesture> _openOneThenTheOther(WidgetTester tester) async {
  await tester.pumpWidget(_filters());
  final mouse = await _mouse(tester);
  await _click(tester, mouse, tester.getCenter(_button(_kind)));
  expect(find.text('Note'), findsOneWidget, reason: 'the first list is open');
  await _click(tester, mouse, tester.getCenter(_button(_owner)));
  expect(find.text('Note'), findsNothing, reason: 'the first list closed');
  expect(find.text('Me'), findsOneWidget, reason: 'the second list is open');
  return mouse;
}

/// Picks in the first select, which keeps the focus, then opens the second.
Future<TestGesture> _pickThenOpenTheOther(WidgetTester tester) async {
  await tester.pumpWidget(_filters());
  final mouse = await _mouse(tester);
  await _click(tester, mouse, tester.getCenter(_button(_kind)));
  await _click(tester, mouse, tester.getCenter(find.text('Note')));
  expect(_focused(), _kind);
  await _click(tester, mouse, tester.getCenter(_button(_owner)));
  expect(find.text('Me'), findsOneWidget, reason: 'the second list is open');
  return mouse;
}

void main() {
  group('after a pick in the first', () {
    testWidgets('the second holds the focus while open', (tester) async {
      await _pickThenOpenTheOther(tester);
      expect(_focused(), _owner);
    });

    testWidgets('the second keeps it once picked from', (tester) async {
      final mouse = await _pickThenOpenTheOther(tester);
      await _click(tester, mouse, tester.getCenter(find.text('Me')));
      expect(_focused(), _owner);
    });

    testWidgets('the second keeps it once Escape closes it', (tester) async {
      await _pickThenOpenTheOther(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(_focused(), _owner);
    });

    testWidgets('a click outside the second leaves the focus off the first', (
      tester,
    ) async {
      final mouse = await _pickThenOpenTheOther(tester);
      await _click(tester, mouse, const Offset(700, 500));
      expect(find.text('Me'), findsNothing);
      expect(_focused(), isNot(_kind));
    });
  });

  testWidgets('a select opened from another holds the focus while open', (
    tester,
  ) async {
    await _openOneThenTheOther(tester);
    expect(_focused(), _owner);
  });

  testWidgets('a select opened from another keeps the focus once picked from', (
    tester,
  ) async {
    final mouse = await _openOneThenTheOther(tester);
    await _click(tester, mouse, tester.getCenter(find.text('Me')));
    expect(_focused(), _owner);
  });

  testWidgets('a select opened from another keeps the focus once Escape '
      'closes it', (tester) async {
    await _openOneThenTheOther(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Me'), findsNothing);
    expect(_focused(), _owner);
  });
}
