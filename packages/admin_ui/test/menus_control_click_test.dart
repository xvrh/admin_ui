import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// Control and a click is a Mac's other right-click, where Flutter reports a
// plain click with the key held.

const _desktop = TargetPlatformVariant({.macOS, .windows});

final _clicked = <String>[];
final _menu = find.byType(PopoverMenuSurface);

Future<void> _pump(WidgetTester tester, Widget child) async {
  _clicked.clear();
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(defaultTokens),
      home: AdminScope(child: Scaffold(body: child)),
    ),
  );
  await tester.pumpAndSettle();
}

/// Clicks at [at] with Control held, for [held].
Future<void> _controlClick(
  WidgetTester tester,
  Offset at, {
  Duration held = Duration.zero,
}) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  final mouse = await tester.startGesture(at, kind: PointerDeviceKind.mouse);
  await tester.pump(held);
  await mouse.up();
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pumpAndSettle();
}

List<MenuEntry> _entries(String name) => [
  MenuItem('Copy $name', onSelect: () {}),
];

/// Rows that a click opens, with a menu but for the last.
Widget _table({bool sliver = false}) {
  final columns = [
    const TableColumn<String>(label: 'Name', cell: Text.new),
    TableColumn<String>(
      label: 'Note',
      cell: (name) => InputField(value: 'note on $name'),
    ),
  ];
  List<MenuEntry> menu(String name) =>
      name == 'Moss' ? const [] : _entries(name);
  return sliver
      ? CustomScrollView(
          slivers: [
            SliverCollectionTable<String>(
              rows: const ['Ivy', 'Moss'],
              rowKey: (name) => name,
              onRowTap: _clicked.add,
              rowMenu: menu,
              columns: columns,
            ),
          ],
        )
      : CollectionTable<String>(
          rows: const ['Ivy', 'Moss'],
          rowKey: (name) => name,
          onRowTap: _clicked.add,
          rowMenu: menu,
          columns: columns,
        );
}

void main() {
  for (final (name, build) in <(String, Widget Function())>[
    ('a row', _table),
    ('a row of a table in a page', () => _table(sliver: true)),
    (
      'a region',
      () => ContextMenuRegion(
        entries: (_) => _entries('Ivy'),
        child: Button('Ivy', onPressed: () => _clicked.add('Ivy')),
      ),
    ),
    (
      'a tab',
      () => Tabs(
        tabs: [
          const TabItem('Fern'),
          TabItem('Ivy', menu: _entries('Ivy')),
        ],
        selected: 0,
        onChanged: (_) => _clicked.add('Ivy'),
      ),
    ),
  ]) {
    testWidgets('Control and a click on $name opens its menu on a Mac, and '
        'is a click elsewhere', (tester) async {
      final mac = defaultTargetPlatform == TargetPlatform.macOS;
      for (final held in const [Duration.zero, Duration(milliseconds: 300)]) {
        await _pump(tester, build());
        await _controlClick(
          tester,
          tester.getCenter(find.text('Ivy')),
          held: held,
        );
        expect(_menu, mac ? findsOneWidget : findsNothing);
        expect(_clicked, mac ? isEmpty : ['Ivy']);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        _clicked.clear();
        await tester.tap(find.text('Ivy'), kind: PointerDeviceKind.mouse);
        await tester.pumpAndSettle();
        expect(_menu, findsNothing);
        expect(_clicked, ['Ivy'], reason: 'a plain click is still a click');
      }
    }, variant: _desktop);
  }

  testWidgets('Control and a click is left to a field in a row, and to a row '
      'with no menu', (tester) async {
    await _pump(tester, _table());
    await _controlClick(tester, tester.getCenter(find.text('note on Ivy')));
    expect(_menu, findsNothing);
    expect(
      tester.state<EditableTextState>(find.byType(EditableText).first),
      isA<EditableTextState>().having(
        (field) => field.widget.focusNode.hasFocus,
        'has the keyboard',
        isTrue,
      ),
    );
    expect(_clicked, isEmpty);

    await _controlClick(tester, tester.getCenter(find.text('Moss')));
    expect(_menu, findsNothing);
    expect(_clicked, ['Moss']);
  }, variant: _desktop);
}
