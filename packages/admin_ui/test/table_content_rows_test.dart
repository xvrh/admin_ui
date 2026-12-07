import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// A shrink-wrapped table whose rows are as tall as their content.

class _Entry {
  final int id;
  final String name;

  /// The height of the entry's block cell.
  final double block;
  final String note;
  const _Entry(this.id, this.name, {this.block = 0, this.note = ''});
}

/// The default theme's `cellPaddingY`.
const _padY = 8.0;

/// A 40px header over rows of at least 40px: a name, a block of the
/// entry's height and a note, in columns 200, 100 and the rest wide.
CollectionTable<_Entry> _table(
  List<_Entry> rows, {
  bool fits = true,
  AlignmentGeometry nameAlign = AlignmentDirectional.centerStart,
  List<TableColumn<_Entry>> more = const [],
}) => CollectionTable<_Entry>(
  rows: rows,
  rowKey: (e) => e.id,
  shrinkWrap: true,
  rowsFitContent: fits,
  rowHeight: 40,
  headerHeight: 40,
  onRowTap: (_) {},
  columns: [
    TableColumn(
      id: 'name',
      label: 'Name',
      fixed: 200,
      align: nameAlign,
      cell: (e) => Text(e.name),
    ),
    TableColumn(
      id: 'block',
      label: 'Block',
      fixed: 100,
      cell: (e) =>
          SizedBox(key: ValueKey('block ${e.id}'), width: 10, height: e.block),
    ),
    TableColumn(
      id: 'note',
      label: 'Note',
      minWidth: 200,
      cell: (e) => Text(e.note),
    ),
    ...more,
  ],
);

/// [child] under a 50px text, in a page that scrolls.
Widget _page(Widget child) => SingleChildScrollView(
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 50, child: Text('Above')),
      child,
      const Text('Below'),
    ],
  ),
);

Future<void> _pump(
  WidgetTester tester,
  Widget body, {
  double width = 800,
  TextDirection direction = TextDirection.ltr,
}) async {
  tester.view
    ..physicalSize = Size(width, 600)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(defaultTokens),
      home: Directionality(
        textDirection: direction,
        child: Scaffold(body: body),
      ),
    ),
  );
}

double _tableHeight(WidgetTester tester) =>
    tester.getSize(find.byType(CollectionTable<_Entry>)).height;

Finder _block(int id) => find.byKey(ValueKey('block $id'));

void main() {
  testWidgets('each row is as tall as its tallest cell, with cellPaddingY '
      'above and below, and never shorter than the standard row', (
    tester,
  ) async {
    await _pump(
      tester,
      _page(
        _table(const [
          _Entry(0, 'Short'),
          _Entry(1, 'Tall', block: 60),
          _Entry(2, 'Third', block: 30),
        ]),
      ),
    );
    expect(tester.takeException(), isNull);
    // 40 + 40 + (60 + 16) + (30 + 16)
    expect(_tableHeight(tester), 202);
    expect(tester.getTopLeft(find.text('Below')).dy, 50 + 202);

    // A row of the standard height centres its cells, as without it.
    expect(tester.getTopLeft(find.text('Short')).dy, 50 + 40 + (40 - 20) / 2);
    // A grown row is its tallest cell with cellPaddingY above and below…
    expect(tester.getTopLeft(_block(1)).dy, 50 + 80 + _padY);
    expect(tester.getTopLeft(_block(2)).dy, 50 + 156 + _padY);
    // …and centres its other cells, as their columns align them.
    expect(tester.getCenter(find.text('Tall')).dy, 50 + 80 + 76 / 2);
    expect(tester.getCenter(find.text('Third')).dy, 50 + 156 + 46 / 2);
  });

  testWidgets('text wraps, and its row grows with its lines', (tester) async {
    final note = List.filled(60, 'word').join(' ');
    await _pump(tester, _page(_table([_Entry(0, 'Wraps', note: note)])));
    final text = tester.getSize(find.text(note));
    expect(text.height, greaterThan(2 * 20), reason: 'three lines or more');
    expect(text.width, lessThanOrEqualTo(800 - 300 - 2 * 12));
    expect(_tableHeight(tester), 40 + text.height + 2 * _padY);

    // Under a page that clamps its text to one line, too.
    await _pump(
      tester,
      DefaultTextStyle(
        style: const TextStyle(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        child: _page(_table([_Entry(0, 'Wraps', note: note)])),
      ),
    );
    expect(tester.getSize(find.text(note)), text);
  });

  testWidgets('rows that fit look as they would without it', (tester) async {
    const rows = [_Entry(0, 'One'), _Entry(1, 'Two', block: 20)];
    await _pump(tester, _page(_table(rows, fits: false)));
    final height = _tableHeight(tester);
    final one = tester.getRect(find.text('One'));
    final two = tester.getRect(_block(1));

    await _pump(tester, _page(_table(rows)));
    expect(_tableHeight(tester), height);
    expect(tester.getRect(find.text('One')), one);
    expect(tester.getRect(_block(1)), two);
  });

  testWidgets('a row takes its new height in the frame its content changes', (
    tester,
  ) async {
    await _pump(tester, _page(_table(const [_Entry(0, 'A', block: 60)])));
    expect(_tableHeight(tester), 40 + 76);

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(defaultTokens),
        home: Scaffold(body: _page(_table(const [_Entry(0, 'A', block: 100)]))),
      ),
    );
    expect(_tableHeight(tester), 40 + 116, reason: 'one frame, no more');
    expect(tester.getTopLeft(find.text('Below')).dy, 50 + 156);
  });

  testWidgets('a cell that changes its own height resizes its row by the '
      'next frame', (tester) async {
    final block = ValueNotifier(20.0);
    addTearDown(block.dispose);
    await _pump(
      tester,
      _page(
        _table(
          const [_Entry(0, 'A')],
          more: [
            TableColumn(
              id: 'live',
              label: 'Live',
              fixed: 80,
              cell: (_) => ValueListenableBuilder(
                valueListenable: block,
                builder: (context, height, _) =>
                    SizedBox(width: 10, height: height),
              ),
            ),
          ],
        ),
      ),
    );
    expect(_tableHeight(tester), 40 + 40);
    block.value = 80;
    await tester.pump();
    await tester.pump();
    expect(_tableHeight(tester), 40 + 80 + 2 * _padY);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a cell scrolled out of sight sideways, past the columns the '
      'grid builds ahead, still sizes its row', (tester) async {
    await _pump(
      tester,
      _page(
        _table(
          const [_Entry(0, 'A')],
          more: [
            TableColumn(
              id: 'gap',
              label: 'Gap',
              fixed: 300,
              cell: (_) => const SizedBox.shrink(),
            ),
            TableColumn(
              id: 'far',
              label: 'Far',
              fixed: 200,
              cell: (_) =>
                  const SizedBox(key: ValueKey('far'), width: 10, height: 90),
            ),
          ],
        ),
      ),
      width: 500,
    );
    // 200 + 100 + 200 + 300 + 200 columns in 500: the last starts at 800,
    // further than the 250 pixels a grid builds past its edge.
    expect(tester.getTopLeft(find.text('Far', skipOffstage: false)).dx, 812);
    expect(_tableHeight(tester), 40 + 90 + 2 * _padY);

    await tester.drag(find.text('Note'), const Offset(-200, 0));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Far', skipOffstage: false)).dx,
      lessThan(812),
    );
    expect(_tableHeight(tester), 40 + 90 + 2 * _padY);
  });

  testWidgets('a row taking a new height builds no other cell anew', (
    tester,
  ) async {
    final block = ValueNotifier(20.0);
    addTearDown(block.dispose);
    var builds = 0;
    await _pump(
      tester,
      _page(
        _table(
          const [_Entry(0, 'A'), _Entry(1, 'B')],
          more: [
            TableColumn(
              id: 'count',
              label: 'Count',
              fixed: 80,
              cell: (e) {
                builds++;
                return Text('${e.id}');
              },
            ),
            TableColumn(
              id: 'live',
              label: 'Live',
              fixed: 80,
              cell: (e) => e.id == 0
                  ? ValueListenableBuilder(
                      valueListenable: block,
                      builder: (context, height, _) =>
                          SizedBox(width: 10, height: height),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
    builds = 0;
    for (final height in [60.0, 100.0, 10.0]) {
      block.value = height;
      await tester.pump();
      await tester.pump();
    }
    expect(_tableHeight(tester), 40 + 40 + 40);
    expect(builds, 0);
  });

  testWidgets('fixed and flex columns share the width, and narrower than '
      'their minimums the table scrolls sideways', (tester) async {
    Widget table() => _page(
      CollectionTable<_Entry>(
        rows: const [_Entry(0, 'A')],
        rowKey: (e) => e.id,
        shrinkWrap: true,
        rowsFitContent: true,
        columns: [
          TableColumn(
            id: 'a',
            label: 'First',
            fixed: 100,
            cell: (e) => Text(e.name),
          ),
          TableColumn(
            id: 'b',
            label: 'Second',
            flex: 3,
            minWidth: 300,
            cell: (e) => const Text('b'),
          ),
          TableColumn(
            id: 'c',
            label: 'Third',
            flex: 2,
            minWidth: 200,
            cell: (e) => const Text('c'),
          ),
        ],
      ),
    );
    double left(String label) =>
        tester.getTopLeft(find.text(label, skipOffstage: false)).dx;

    await _pump(tester, table());
    // 700 shared 3:2.
    expect(left('Second') - left('First'), 100);
    expect(left('Third') - left('Second'), 420);

    await _pump(tester, table(), width: 500);
    // 400 left: each flex column is held at its minimum.
    expect(left('Second') - left('First'), 100);
    expect(left('Third') - left('Second'), 300);
    final third = left('Third');
    await tester.drag(find.text('Second'), const Offset(-80, 0));
    await tester.pumpAndSettle();
    expect(left('Third'), third - 80, reason: 'it scrolls sideways');
    expect(
      tester.getTopLeft(find.text('c')).dx,
      left('Third'),
      reason: 'the cells scroll with their header',
    );
  });

  testWidgets('right to left, a grown row aligns its cells on the right', (
    tester,
  ) async {
    await _pump(
      tester,
      _page(_table(const [_Entry(0, 'Alder', block: 60)])),
      direction: TextDirection.rtl,
    );
    final name = tester.getRect(find.text('Alder'));
    expect(name.center.dy, 50 + 40 + 76 / 2);
    expect(name.right, 800 - 12);
  });

  testWidgets('a column aligned to its top or its bottom sets its cells '
      'there, cellPaddingY from its rules, in a grown row as in a standard '
      'one', (tester) async {
    for (final direction in TextDirection.values) {
      double side(Rect r) =>
          direction == TextDirection.ltr ? r.left : 800 - r.right;
      for (final (entry, height) in const [
        (_Entry(0, 'Alder'), 40.0),
        (_Entry(0, 'Alder', block: 60), 76.0),
      ]) {
        final why = '$direction, a row $height tall';
        await _pump(
          tester,
          _page(_table([entry], nameAlign: AlignmentDirectional.topStart)),
          direction: direction,
        );
        var name = tester.getRect(find.text('Alder'));
        expect(name.top, 50 + 40 + _padY, reason: why);
        expect(side(name), 12, reason: why);

        await _pump(
          tester,
          _page(_table([entry], nameAlign: AlignmentDirectional.bottomStart)),
          direction: direction,
        );
        name = tester.getRect(find.text('Alder'));
        expect(name.bottom, 50 + 40 + height - _padY, reason: why);
        expect(side(name), 12, reason: why);
      }
    }

    // The header keeps the label on its middle.
    expect(tester.getCenter(find.text('Name')).dy, 50 + 40 / 2);
  });

  testWidgets('a numeric column sets its cells at its end, centred in a '
      'grown row', (tester) async {
    await _pump(
      tester,
      _page(
        _table(
          const [_Entry(7, 'Alder', block: 60)],
          more: [
            TableColumn(
              id: 'count',
              label: 'Count',
              fixed: 100,
              numeric: true,
              cell: (e) => Text('${e.id}'),
            ),
          ],
        ),
      ),
    );
    final count = tester.getRect(find.text('7'));
    expect(count.center.dy, 50 + 40 + 76 / 2);
    expect(count.right, 800 - 12);
  });

  testWidgets('the keyboard moves through rows of every height', (
    tester,
  ) async {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    await _pump(
      tester,
      _page(
        _table(const [
          _Entry(0, 'Zero'),
          _Entry(1, 'One', block: 120),
          _Entry(2, 'Two'),
        ]),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    final ring = find.byWidgetPredicate((w) => w is FocusRing && w.focused);
    Rect at() => tester.getRect(ring);
    expect(at().center.dy, closeTo(50 + 40 + 20, 1));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    // The tall row's cell is ringed whole.
    expect(at().top, closeTo(50 + 80, 4));
    expect(at().bottom, closeTo(50 + 80 + 136, 4));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(at().center.dy, closeTo(50 + 216 + 20, 1));
  });

  test('only a shrink-wrapped table fits its rows to their content', () {
    expect(
      () => CollectionTable<_Entry>(
        rows: const [],
        columns: const [],
        rowsFitContent: true,
      ),
      throwsAssertionError,
    );
  });
}
