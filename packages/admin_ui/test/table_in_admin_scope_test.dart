import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The table under the text selection an [AdminScope] gives its page, which
/// the other table tests pump without.

class _Item(final int id, var String name, final String kind);

class const _Table({
  final ValueChanged<_Item>? onRowTap,
  final bool sliver = false,
}) extends StatefulWidget {
  @override
  State<_Table> createState() => _TableState();
}

class _TableState extends State<_Table> {
  final _items = [
    _Item(1, 'Wool coat', 'Outerwear'),
    _Item(2, 'Trail boots', 'Shoes'),
    _Item(3, 'Leather watch', 'Accessories'),
  ];

  @override
  Widget build(BuildContext context) {
    final columns = [
      TableColumn<_Item>(
        label: 'Name',
        flex: 1,
        cell: (r) => Text(r.name),
        editBuilder: (r, session) => TableTextEditor(
          session: session,
          value: r.name,
          onCommit: (v) => setState(() => r.name = v),
        ),
      ),
      TableColumn<_Item>(label: 'Kind', flex: 1, cell: (r) => Text(r.kind)),
    ];
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        const Text('Three products'),
        Expanded(
          child: widget.sliver
              ? CustomScrollView(
                  slivers: [
                    SliverCollectionTable<_Item>(
                      rows: _items,
                      rowKey: (r) => r.id,
                      onRowTap: widget.onRowTap,
                      editTrigger: TableEditTrigger.doubleTap,
                      columns: columns,
                    ),
                  ],
                )
              : CollectionTable<_Item>(
                  rows: _items,
                  rowKey: (r) => r.id,
                  onRowTap: widget.onRowTap,
                  editTrigger: TableEditTrigger.doubleTap,
                  columns: columns,
                ),
        ),
      ],
    );
  }
}

Future<void> _pump(WidgetTester tester, _Table table) async {
  tester.view.physicalSize = const Size(1000, 600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(defaultTokens),
      home: AdminScope(child: Material(child: table)),
    ),
  );
  await tester.pumpAndSettle();
}

/// Presses the left button at [at] for [hold], then waits a double click out.
Future<void> _click(
  WidgetTester tester,
  Offset at, {
  Duration hold = Duration.zero,
  PointerDeviceKind kind = PointerDeviceKind.mouse,
}) async {
  final pointer = await tester.startGesture(at, kind: kind);
  await tester.pump(hold);
  await pointer.up();
  await tester.pump(kDoubleTapTimeout);
  await tester.pumpAndSettle();
}

Future<void> _drag(WidgetTester tester, Offset from, Offset to) async {
  final mouse = await tester.startGesture(from, kind: PointerDeviceKind.mouse);
  for (var step = 1; step <= 20; step++) {
    await mouse.moveTo(Offset.lerp(from, to, step / 20)!);
    await tester.pump(const Duration(milliseconds: 16));
  }
  await mouse.up();
  await tester.pumpAndSettle();
}

/// Drags over the whole of [text].
Future<void> _select(WidgetTester tester, String text) {
  final box = tester.getRect(find.text(text));
  return _drag(
    tester,
    box.centerLeft + const Offset(1, 0),
    box.centerRight + const Offset(20, 0),
  );
}

Future<void> _key(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

String? get _focused => FocusManager.instance.primaryFocus?.debugLabel;

/// What is in the open editor, or null with none open.
String? _edited(WidgetTester tester) {
  final editor = find.byType(EditableText);
  return editor.evaluate().isEmpty
      ? null
      : tester.widget<EditableText>(editor).controller.text;
}

/// What is selected of each text on screen that shows a selection.
List<String> _selected(WidgetTester tester) => [
  for (final paragraph in tester.renderObjectList<RenderParagraph>(
    find.byType(RichText),
  ))
    for (final selection in paragraph.selections)
      if (!selection.isCollapsed)
        selection.textInside(paragraph.text.toPlainText()),
];

/// Presses the platform's copy keys, and answers what reached the clipboard.
Future<String?> _copy(WidgetTester tester) async {
  String? copied;
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'Clipboard.setData') {
      copied = (call.arguments as Map)['text'] as String?;
    }
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
  await tester.pump();
  return copied;
}

final _mac = TargetPlatformVariant.only(TargetPlatform.macOS);

void main() {
  for (final (name, table) in [
    ('CollectionTable', const _Table()),
    ('SliverCollectionTable', const _Table(sliver: true)),
    ('a table whose rows open', _Table(onRowTap: (_) {})),
  ]) {
    group(name, () {
      // A press held past [kPressTimeout] is one the page's text selection
      // hears of before it is released.
      for (final (how, hold) in [
        ('a click', Duration.zero),
        ('a slow click', kPressTimeout * 2),
      ]) {
        for (final (where, beside) in [
          ('on a cell\'s text', Offset.zero),
          ('beside it', const Offset(200, 0)),
        ]) {
          for (final key in [LogicalKeyboardKey.f2, LogicalKeyboardKey.enter]) {
            testWidgets('$how $where, then ${key.keyLabel}, edits the cell', (
              tester,
            ) async {
              await _pump(tester, table);
              await _click(
                tester,
                tester.getCenter(find.text('Trail boots')) + beside,
                hold: hold,
              );
              expect(_focused, 'CollectionTable');
              await _key(tester, key);
              expect(_edited(tester), 'Trail boots');
            }, variant: _mac);
          }
        }

        testWidgets('$how, then an arrow, moves to the next cell', (
          tester,
        ) async {
          await _pump(tester, table);
          await _click(
            tester,
            tester.getCenter(find.text('Trail boots')),
            hold: hold,
          );
          await _key(tester, LogicalKeyboardKey.arrowDown);
          await _key(tester, LogicalKeyboardKey.f2);
          expect(_edited(tester), 'Leather watch');
        }, variant: _mac);
      }

      testWidgets('a finger\'s tap, then F2, edits the cell', (tester) async {
        await _pump(tester, table);
        await _click(
          tester,
          tester.getCenter(find.text('Trail boots')),
          kind: PointerDeviceKind.touch,
        );
        await _key(tester, LogicalKeyboardKey.f2);
        expect(_edited(tester), 'Trail boots');
      }, variant: _mac);
    });
  }

  testWidgets('a click on a cell that does not edit takes the arrows', (
    tester,
  ) async {
    await _pump(tester, const _Table());
    await _click(tester, tester.getCenter(find.text('Shoes')));
    await _key(tester, LogicalKeyboardKey.arrowUp);
    await _key(tester, LogicalKeyboardKey.arrowLeft);
    await _key(tester, LogicalKeyboardKey.f2);
    expect(_edited(tester), 'Wool coat');
  }, variant: _mac);

  testWidgets('a drag over a cell\'s text selects it, to copy, and leaves the '
      'arrows to the table', (tester) async {
    await _pump(tester, const _Table());
    await _select(tester, 'Accessories');
    expect(_selected(tester), ['Accessories']);
    expect(await _copy(tester), 'Accessories');

    await _key(tester, LogicalKeyboardKey.arrowLeft);
    expect(await _copy(tester), 'Accessories');
    await _key(tester, LogicalKeyboardKey.f2);
    expect(_edited(tester), 'Leather watch');
  }, variant: _mac);

  testWidgets('Shift and an arrow grow what a drag selected in a cell, and '
      'move to the next cell with nothing selected', (tester) async {
    Future<void> shiftAnd(LogicalKeyboardKey key) async {
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await _key(tester, key);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    }

    await _pump(tester, const _Table());
    final text = tester.getRect(find.text('Accessories'));
    await _drag(tester, text.centerLeft + const Offset(1, 0), text.center);
    final before = _selected(tester).single;
    expect(before, isNot('Accessories'));
    await shiftAnd(LogicalKeyboardKey.arrowRight);
    expect(_selected(tester).single, hasLength(before.length + 1));
    expect(_selected(tester).single, startsWith(before));

    await _click(tester, tester.getCenter(find.text('Trail boots')));
    expect(_selected(tester), isEmpty);
    await shiftAnd(LogicalKeyboardKey.arrowUp);
    await _key(tester, LogicalKeyboardKey.f2);
    expect(_edited(tester), 'Wool coat');
  }, variant: _mac);

  testWidgets('a click on the page beside the table takes the keyboard from '
      'it', (tester) async {
    await _pump(tester, const _Table());
    await _click(tester, tester.getCenter(find.text('Trail boots')));
    expect(_focused, 'CollectionTable');
    await _click(tester, tester.getCenter(find.text('Three products')));
    expect(_focused, 'TextSelectionArea');
    await _key(tester, LogicalKeyboardKey.f2);
    expect(_edited(tester), isNull);
  }, variant: _mac);

  testWidgets('a drag over the page\'s text after a click in the table '
      'selects it, to copy', (tester) async {
    await _pump(tester, const _Table());
    await _click(tester, tester.getCenter(find.text('Trail boots')));
    await _select(tester, 'Three products');
    expect(_selected(tester), ['Three products']);
    expect(await _copy(tester), 'Three products');
  }, variant: _mac);
}
