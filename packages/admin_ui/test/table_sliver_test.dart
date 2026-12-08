import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// SPIKE: a CollectionTable that is a sliver, in a page's CustomScrollView.

class _Row {
  final int id;
  final String name;
  final String note;
  const _Row(this.id, this.name, this.note);
}

const _long =
    'A note long enough to wrap onto several lines in its column, which '
    'makes its row taller than the others.';

List<_Row> _rows(int n, {int shift = 0}) => [
  for (var i = 0; i < n; i++)
    _Row(i + shift, 'Item ${i + shift}', (i + shift) % 3 == 0 ? _long : ''),
];

List<TableColumn<_Row>> _columns({
  double noteMin = 200,
  bool pinName = false,
}) => [
  TableColumn<_Row>(
    id: 'name',
    label: 'Name',
    fixed: 160,
    pinned: pinName,
    cell: (r) => Text(r.name),
  ),
  TableColumn<_Row>(
    id: 'note',
    label: 'Note',
    minWidth: noteMin,
    cell: (r) => Text(r.note),
  ),
];

final _page = ScrollController();

Widget _sliverPage(
  List<_Row> rows, {
  List<TableColumn<_Row>>? columns,
  String? Function(_Row)? groupOf,
  List<MenuEntry> Function(_Row)? rowMenu,
  TableRowDetail? Function(_Row)? rowDetail,
}) => CustomScrollView(
  controller: _page,
  slivers: [
    const SliverToBoxAdapter(
      child: SizedBox(height: 120, child: Text('Summary')),
    ),
    CollectionTable<_Row>(
      sliver: true,
      rows: rows,
      columns: columns ?? _columns(),
      rowKey: (r) => r.id,
      rowsFitContent: true,
      rowHeight: 40,
      headerHeight: 40,
      groupOf: groupOf,
      rowMenu: rowMenu,
      rowDetail: rowDetail,
    ),
    const SliverToBoxAdapter(child: SizedBox(height: 80, child: Text('Below'))),
  ],
);

Future<void> _pump(
  WidgetTester tester,
  Widget body, {
  Size size = const Size(800, 600),
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(defaultTokens),
      home: Scaffold(
        body: Column(
          children: [
            ElevatedButton(onPressed: () {}, child: const Text('Before')),
            Expanded(child: body),
          ],
        ),
      ),
    ),
  );
  await tester.pump();
}

Future<void> _key(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pump();
  await tester.pump();
}

Future<void> _chord(
  WidgetTester tester,
  LogicalKeyboardKey modifier,
  LogicalKeyboardKey key,
) async {
  await tester.sendKeyDownEvent(modifier);
  await tester.sendKeyEvent(key);
  await tester.sendKeyUpEvent(modifier);
  // A row not built yet is scrolled to by estimate, then shown exactly.
  for (var i = 0; i < 4; i++) {
    await tester.pump();
  }
}

/// Whether [finder] lies wholly on screen, under the header that sticks
/// over the rows.
bool _shown(WidgetTester tester, Finder finder, {double header = 40}) {
  final rect = tester.getRect(finder);
  final viewport = tester.getRect(find.byType(CustomScrollView));
  return rect.top >= viewport.top + header - 0.5 &&
      rect.bottom <= viewport.bottom + 0.5;
}

void main() {
  setUp(() {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
  });
  tearDown(() {
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic;
  });

  testWidgets('builds only the rows near the screen', (tester) async {
    await _pump(tester, _sliverPage(_rows(400)));
    expect(find.text('Item 0'), findsOneWidget);
    expect(find.text('Item 399', skipOffstage: false), findsNothing);
    final built = find
        .textContaining('Item ', skipOffstage: false)
        .evaluate()
        .length;
    expect(built, lessThan(40), reason: '$built rows built');
  });

  testWidgets('a row is as tall as its tallest cell', (tester) async {
    await _pump(tester, _sliverPage(_rows(40)));
    final long = tester.getRect(find.text(_long).first);
    final short = tester.getSize(find.text('Item 1')).height;
    expect(long.height, greaterThan(2 * short));
    // Rows sit one under the other, the taller one pushing the next down.
    expect(tester.getTopLeft(find.text('Item 1')).dy, greaterThan(long.bottom));
  });

  testWidgets('the header sticks while the rows pass under it', (tester) async {
    await _pump(tester, _sliverPage(_rows(400)));
    final viewportTop = tester.getTopLeft(find.byType(CustomScrollView)).dy;
    expect(tester.getTopLeft(find.text('Name')).dy, greaterThan(viewportTop));
    _page.jumpTo(2000);
    await tester.pump();
    final header = tester.getRect(find.text('Name'));
    expect(header.top, lessThan(viewportTop + 40));
    expect(header.top, greaterThanOrEqualTo(viewportTop));
  });

  testWidgets('groups head their rows', (tester) async {
    await _pump(
      tester,
      _sliverPage(_rows(60), groupOf: (r) => 'Day ${r.id ~/ 10}'),
    );
    final day = tester.getRect(find.text('Day 0'));
    final first = tester.getRect(find.text('Item 0'));
    expect(day.bottom, lessThanOrEqualTo(first.top));
    _page.jumpTo(400);
    await tester.pump();
    expect(
      tester.getRect(find.text('Day 1')).bottom,
      lessThanOrEqualTo(tester.getRect(find.text('Item 10')).top),
    );
    expect(
      tester.getRect(find.text('Day 1')).top,
      greaterThanOrEqualTo(tester.getRect(find.text('Item 9')).bottom),
    );
  });

  testWidgets('a jump to the end builds no row on the way there', (
    tester,
  ) async {
    await _pump(tester, _sliverPage(_rows(400)));
    _page.jumpTo(_page.position.maxScrollExtent);
    await tester.pump();
    // The estimate may move the end once the last rows are measured.
    _page.jumpTo(_page.position.maxScrollExtent);
    await tester.pump();
    expect(find.text('Item 399'), findsOneWidget);
    expect(find.text('Below'), findsOneWidget);
    expect(find.text('Item 200', skipOffstage: false), findsNothing);
    // And back to the top, where the first row is where it started.
    _page.jumpTo(0);
    await tester.pump();
    expect(find.text('Summary'), findsOneWidget);
    final viewportTop = tester.getTopLeft(find.byType(CustomScrollView)).dy;
    expect(tester.getTopLeft(find.text('Summary')).dy, viewportTop);
    expect(
      tester.getTopLeft(find.text('Name')).dy,
      closeTo(viewportTop + 120 + 12, 12),
    );
  });

  testWidgets('scrolling up from an estimated place keeps the rows still', (
    tester,
  ) async {
    await _pump(tester, _sliverPage(_rows(400)));
    _page.jumpTo(_page.position.maxScrollExtent / 2);
    await tester.pump();
    // Walk back up a screen at a time; a row on screen before a step is
    // where the step put it, whatever corrections the list made.
    for (var step = 0; step < 200 && _page.offset > 0; step++) {
      final anchor = find.textContaining('Item ').evaluate().last;
      final text = (anchor.widget as Text).data!;
      final before = tester.getTopLeft(find.text(text)).dy;
      final from = _page.offset;
      _page.jumpTo((from - 150).clamp(0, double.infinity));
      await tester.pump();
      final moved = from - _page.offset;
      if (find.text(text).evaluate().isEmpty) continue;
      final after = tester.getTopLeft(find.text(text)).dy;
      if (_page.offset > 0) {
        expect(
          after - before,
          closeTo(moved, 0.5),
          reason: 'step $step, $text',
        );
      }
    }
    expect(_page.offset, 0);
    expect(find.text('Item 0'), findsOneWidget);
  });

  testWidgets('Ctrl+End and Ctrl+Home reveal rows never built', (tester) async {
    await _pump(tester, _sliverPage(_rows(400)));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'CollectionTable');
    await _chord(
      tester,
      LogicalKeyboardKey.controlLeft,
      LogicalKeyboardKey.end,
    );
    expect(find.text('Item 399'), findsOneWidget);
    expect(_shown(tester, find.text('Item 399')), isTrue);
    await _chord(
      tester,
      LogicalKeyboardKey.controlLeft,
      LogicalKeyboardKey.home,
    );
    expect(find.text('Name'), findsOneWidget);
    await _key(tester, LogicalKeyboardKey.arrowDown);
    expect(_shown(tester, find.text('Item 0')), isTrue);
  });

  testWidgets('arrows and PageDown keep the focused row in sight', (
    tester,
  ) async {
    await _pump(tester, _sliverPage(_rows(400)));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    for (var i = 0; i < 30; i++) {
      await _key(tester, LogicalKeyboardKey.arrowDown);
    }
    expect(_shown(tester, find.text('Item 29')), isTrue);
    await _key(tester, LogicalKeyboardKey.pageDown);
    await _key(tester, LogicalKeyboardKey.pageDown);
    final ring = find.byWidgetPredicate((w) => w is FocusRing && w.focused);
    expect(ring, findsOneWidget);
    expect(_shown(tester, ring), isTrue);
    for (var i = 0; i < 40; i++) {
      await _key(tester, LogicalKeyboardKey.arrowUp);
    }
    expect(_shown(tester, ring), isTrue);
  });

  testWidgets('a refresh that moves the rows keeps their place', (
    tester,
  ) async {
    await _pump(tester, _sliverPage(_rows(400)));
    _page.jumpTo(3000);
    await tester.pump();
    final anchor =
        (find.textContaining('Item ').evaluate().elementAt(5).widget as Text)
            .data!;
    final before = tester.getTopLeft(find.text(anchor)).dy;
    // A row more at the top: every record one row down.
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(defaultTokens),
        home: Scaffold(
          body: Column(
            children: [
              ElevatedButton(onPressed: () {}, child: const Text('Before')),
              Expanded(child: _sliverPage(_rows(401, shift: -1))),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    final after = tester.getTopLeft(find.text(anchor)).dy;
    // The list keeps its offset, so the records move down by the new row
    // at most.
    expect(after - before, inInclusiveRange(-0.5, 41));
  });

  testWidgets('hover washes the row under the pointer', (tester) async {
    await _pump(tester, _sliverPage(_rows(40)));
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: tester.getCenter(find.text('Item 2')));
    addTearDown(gesture.removePointer);
    await tester.pump();
    final washes = tester
        .widgetList<ColoredBox>(find.byType(ColoredBox))
        .where((b) => b.color == irisPalette.tableRowHover);
    expect(washes, hasLength(2), reason: 'one row washed, in two cells');
  });

  testWidgets('a right-click opens the row menu', (tester) async {
    _Row? chosen;
    await _pump(
      tester,
      _sliverPage(
        _rows(40),
        rowMenu: (r) => [
          MenuItem('Open ${r.name}', onSelect: () => chosen = r),
        ],
      ),
    );
    await tester.tapAt(
      tester.getCenter(find.text('Item 3')),
      buttons: kSecondaryButton,
    );
    await tester.pumpAndSettle();
    expect(find.text('Open Item 3'), findsOneWidget);
    await tester.tap(find.text('Open Item 3'));
    await tester.pumpAndSettle();
    expect(chosen?.id, 3);
  });

  testWidgets('assistive technology reads a table of rows of cells', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pump(
      tester,
      _sliverPage(
        _rows(40),
        rowMenu: (r) => [MenuItem('Open', onSelect: () {})],
      ),
    );
    SemanticsNode? up(SemanticsNode? node, SemanticsRole role) {
      for (var n = node?.parent; n != null; n = n.parent) {
        if (n.role == role) return n;
        if (n.role != SemanticsRole.none) return null;
      }
      return null;
    }

    final cell = tester.getSemantics(find.text('Item 2'));
    final cellNode = cell.role == SemanticsRole.cell
        ? cell
        : up(cell, SemanticsRole.cell);
    expect(cellNode, isNotNull);
    final row = up(cellNode, SemanticsRole.row);
    expect(row, isNotNull);
    final table = up(row, SemanticsRole.table);
    expect(table, isNotNull);
    final header = tester.getSemantics(find.text('Name'));
    final headerCell = header.role == SemanticsRole.columnHeader
        ? header
        : up(header, SemanticsRole.columnHeader);
    expect(headerCell, isNotNull);
    expect(up(up(headerCell, SemanticsRole.row), SemanticsRole.table), table);
    semantics.dispose();
  });

  testWidgets('columns past the width scroll sideways, rows with the header', (
    tester,
  ) async {
    await _pump(
      tester,
      _sliverPage(_rows(40), columns: _columns(noteMin: 700)),
      size: const Size(600, 600),
    );
    final headerX = tester.getTopLeft(find.text('Note')).dx;
    final rowX = tester.getTopLeft(find.text(_long).first).dx;
    // A trackpad's or a wheel's sideways scroll on a row.
    final at = tester.getCenter(find.text('Item 1'));
    final pointer = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(pointer.hover(at));
    await tester.sendEventToBinding(pointer.scroll(const Offset(120, 0)));
    await tester.pump();
    expect(tester.getTopLeft(find.text('Note')).dx, headerX - 120);
    expect(tester.getTopLeft(find.text(_long).first).dx, rowX - 120);
    // No column is pinned: the name scrolls away too.
    expect(tester.getTopLeft(find.text('Name')).dx, lessThan(0));
  });

  testWidgets('a pinned column stays while the others scroll sideways', (
    tester,
  ) async {
    await _pump(
      tester,
      _sliverPage(_rows(40), columns: _columns(noteMin: 700, pinName: true)),
      size: const Size(600, 600),
    );
    final nameX = tester.getTopLeft(find.text('Name')).dx;
    final itemX = tester.getTopLeft(find.text('Item 1')).dx;
    final noteX = tester.getTopLeft(find.text('Note')).dx;
    final pointer = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(
      pointer.hover(tester.getCenter(find.text('Item 1'))),
    );
    await tester.sendEventToBinding(pointer.scroll(const Offset(120, 0)));
    await tester.pump();
    expect(tester.getTopLeft(find.text('Name')).dx, nameX);
    expect(tester.getTopLeft(find.text('Item 1')).dx, itemX);
    expect(tester.getTopLeft(find.text('Note')).dx, noteX - 120);
    // The scrolled cells pass under the pinned one: a tap on the name hits
    // the name.
    final name = tester.renderObject(find.text('Item 1'));
    expect(
      tester
          .hitTestOnBinding(tester.getCenter(find.text('Item 1')))
          .path
          .any((entry) => entry.target == name),
      isTrue,
    );
  });

  testWidgets("a row's detail opens under it, as tall as its content", (
    tester,
  ) async {
    await _pump(
      tester,
      _sliverPage(
        _rows(400),
        rowDetail: (r) => r.id != 2
            ? null
            : TableRowDetail(
                builder: (context, columns) => columns.span(
                  'note',
                  child: const SizedBox(height: 90, child: Text('Detail 2')),
                ),
              ),
      ),
    );
    final detail = tester.getRect(find.text('Detail 2'));
    expect(detail.top, greaterThan(tester.getRect(find.text('Item 2')).bottom));
    expect(
      tester.getRect(find.text('Item 3')).top,
      greaterThanOrEqualTo(detail.top + 90),
    );
    // Lined up under its column.
    expect(detail.left, tester.getTopLeft(find.text('Note')).dx);
  });
}
