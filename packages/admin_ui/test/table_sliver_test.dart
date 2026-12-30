import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'painted_ring.dart';

class const _Row(final int id, final String name, final String note);

const _long =
    'A note long enough to wrap onto several lines in its column, which '
    'makes its row taller than the others.';

List<_Row> _rows(int n, {int shift = 0}) => [
  for (var i = 0; i < n; i++)
    _Row(i + shift, 'Item ${i + shift}', (i + shift) % 3 == 0 ? _long : ''),
];

/// [rows] but the ones at [indexes].
List<_Row> _without(List<_Row> rows, Set<int> indexes) => [
  for (final (i, row) in rows.indexed)
    if (!indexes.contains(i)) row,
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
  bool fit = true,
  String? Function(_Row)? groupOf,
  List<MenuEntry> Function(_Row)? rowMenu,
  TableRowDetail? Function(_Row)? rowDetail,
  void Function(_Row)? onRowTap,
  Set<_Row>? selected,
  ValueChanged<Set<_Row>>? onSelectionChanged,
  CollectionPosition? initialPosition,
  ValueChanged<CollectionPosition>? onLeave,
  Object? scrollToTopOn,
  bool loading = false,
  Widget? error,
  bool scrollbar = false,
  double above = 120,
  double below = 80,
  ScrollCacheExtent? cache,
}) {
  Widget page = CustomScrollView(
    controller: _page,
    scrollCacheExtent: cache,
    slivers: [
      SliverToBoxAdapter(
        child: SizedBox(height: above, child: const Text('Summary')),
      ),
      SliverCollectionTable<_Row>(
        rows: rows,
        columns: columns ?? _columns(),
        rowKey: (r) => r.id,
        rowsFitContent: fit,
        rowHeight: 40,
        headerHeight: 40,
        groupOf: groupOf,
        rowMenu: rowMenu,
        rowDetail: rowDetail,
        onRowTap: onRowTap,
        selected: selected,
        onSelectionChanged: onSelectionChanged,
        initialPosition: initialPosition,
        onLeave: onLeave,
        scrollToTopOn: scrollToTopOn,
        loading: loading,
        error: error,
      ),
      SliverToBoxAdapter(
        child: SizedBox(height: below, child: const Text('Below')),
      ),
    ],
  );
  if (scrollbar) {
    page = RawScrollbar(
      controller: _page,
      thumbVisibility: true,
      interactive: true,
      child: page,
    );
  }
  return page;
}

Widget _app(Widget body, {TextDirection direction = TextDirection.ltr}) =>
    MaterialApp(
      theme: buildAppTheme(defaultTokens),
      home: Directionality(
        textDirection: direction,
        child: Scaffold(
          body: Column(
            children: [
              ElevatedButton(onPressed: () {}, child: const Text('Before')),
              Expanded(child: body),
            ],
          ),
        ),
      ),
    );

Future<void> _pump(
  WidgetTester tester,
  Widget body, {
  Size size = const Size(800, 600),
  TextDirection direction = TextDirection.ltr,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(_app(body, direction: direction));
  await tester.pump();
}

/// Where each row on screen is, by its name.
Map<String, double> _tops(WidgetTester tester) => {
  for (final e in find.textContaining('Item ').evaluate())
    (e.widget as Text).data!: tester.getTopLeft(find.byWidget(e.widget)).dy,
};

/// Where each row wholly under the header is, by its name.
Map<String, double> _inRoom(WidgetTester tester) {
  final top = _viewport(tester).top + 40;
  return {
    for (final MapEntry(:key, :value) in _tops(tester).entries)
      if (value >= top - 0.5) key: value,
  };
}

/// How far the rows on screen in both [before] and [after] moved up it.
double? _moved(Map<String, double> before, Map<String, double> after) {
  for (final name in before.keys) {
    if (after[name] case final top?) return before[name]! - top;
  }
  return null;
}

Rect _viewport(WidgetTester tester) =>
    tester.getRect(find.byType(CustomScrollView));

Finder get _ring => find.byWidgetPredicate((w) => w is FocusRing && w.focused);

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

/// Columns whose name edits in place, its draft committed nowhere.
List<TableColumn<_Row>> _editable({double noteMin = 200}) => [
  TableColumn<_Row>(
    id: 'name',
    label: 'Name',
    fixed: 160,
    cell: (r) => Text(r.name),
    editBuilder: (r, session) =>
        TableTextEditor(session: session, value: r.name, onCommit: (_) {}),
  ),
  TableColumn<_Row>(
    id: 'note',
    label: 'Note',
    minWidth: noteMin,
    cell: (r) => Text(r.note),
  ),
];

/// The text in the open editor, wherever it is.
String? _draft(WidgetTester tester) {
  final fields = find.byType(EditableText, skipOffstage: false);
  if (fields.evaluate().isEmpty) return null;
  return tester.widget<EditableText>(fields).controller.text;
}

/// The rows the hover wash lies on, by their tops.
Set<double> _washed(WidgetTester tester) => {
  for (final e in find.byType(ColoredBox).evaluate())
    if ((e.widget as ColoredBox).color == irisPalette.tableRowHover)
      tester.getRect(find.byWidget(e.widget)).top,
};

/// The table's node, which assistive technology reads the rows under.
SemanticsNode _tableNode(WidgetTester tester) {
  SemanticsNode? table;
  bool visit(SemanticsNode node) {
    if (node.role == SemanticsRole.table) {
      table = node;
      return false;
    }
    node.visitChildren(visit);
    return table == null;
  }

  tester
      .renderObject(find.byType(CustomScrollView))
      .owner!
      .semanticsOwner!
      .rootSemanticsNode!
      .visitChildren(visit);
  return table ?? (throw StateError('No table node'));
}

/// The id of the last row built above the screen, in the room the list
/// keeps on either side of it.
int _builtAbove(WidgetTester tester) {
  final top = _viewport(tester).top + 40;
  final above = find
      .textContaining('Item ', skipOffstage: false)
      .evaluate()
      .map((e) => (e.widget as Text).data!)
      .where(
        (name) =>
            tester.getRect(find.text(name, skipOffstage: false)).bottom < top,
      )
      .last;
  return int.parse(above.substring(5));
}

/// A cell that grows once it has been on screen a while, as content that
/// loads.
class const _Later(final String label) extends StatefulWidget {
  @override
  State<_Later> createState() => _LaterState();
}

class _LaterState extends State<_Later> {
  var _grown = false;

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 100), () {
      if (mounted) setState(() => _grown = true);
    });
  }

  @override
  Widget build(BuildContext context) =>
      SizedBox(height: _grown ? 200 : 20, child: Text(widget.label));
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

  for (final (what, shift) in [
    ('a row added above', -1),
    ('three rows added above, one tall', -3),
    ('two rows gone from above', 2),
  ]) {
    testWidgets('a refresh with $what keeps the rows in sight still', (
      tester,
    ) async {
      await _pump(tester, _sliverPage(_rows(400)));
      final header = tester.getTopLeft(find.text('Name')).dy;
      _page.jumpTo(3000);
      await tester.pump();
      final before = _tops(tester);
      await tester.pumpWidget(
        _app(_sliverPage(_rows(400 - shift, shift: shift))),
      );
      expect(_moved(before, _tops(tester)), closeTo(0, 0.5));
      await tester.pump();
      expect(_moved(before, _tops(tester)), closeTo(0, 0.5));
      // And the first row is where the heights put it, back at the top.
      _page.jumpTo(0);
      await tester.pump();
      expect(tester.getTopLeft(find.text('Name')).dy, header);
    });
  }

  testWidgets('a refresh near the top keeps the rows in sight still, whatever '
      'the rows it adds above turn out to measure', (tester) async {
    for (var offset = 200.0; offset <= 1000; offset += 40) {
      for (final added in [1, 2, 3, 5]) {
        await _pump(tester, _sliverPage(_rows(400)));
        _page.jumpTo(offset);
        await tester.pump();
        final before = _tops(tester);
        await tester.pumpWidget(
          _app(_sliverPage(_rows(400 + added, shift: -added))),
        );
        await tester.pump();
        expect(
          _moved(before, _tops(tester)),
          closeTo(0, 0.5),
          reason: '$added rows added at $offset',
        );
        await tester.pumpWidget(const SizedBox());
      }
    }
  });

  for (final (what, change) in <(String, List<_Row> Function(List<_Row>, int))>[
    (
      'goes to the first',
      (rows, top) => [
        rows[top],
        ..._without(rows, {top}),
      ],
    ),
    (
      'goes to the last',
      (rows, top) => [
        ..._without(rows, {top}),
        rows[top],
      ],
    ),
    (
      'goes up by one',
      (rows, top) => [
        ...rows.take(top - 1),
        rows[top],
        rows[top - 1],
        ...rows.skip(top + 1),
      ],
    ),
    (
      'goes to the first with the next two',
      (rows, top) => [
        rows[top + 2],
        rows[top],
        rows[top + 1],
        ..._without(rows, {top, top + 1, top + 2}),
      ],
    ),
    (
      'leaves as others come above',
      (rows, top) => [
        ..._rows(3, shift: -3),
        ..._without(rows, {top}),
      ],
    ),
  ]) {
    testWidgets('a refresh whose row at the top of the screen $what keeps the '
        'others still', (tester) async {
      final rows = _rows(400);
      await _pump(tester, _sliverPage(rows));
      _page.jumpTo(6000);
      await tester.pump();
      final before = _inRoom(tester);
      final top = int.parse(before.keys.first.substring(5)) - 1;
      final refreshed = change(rows, top);
      await tester.pumpWidget(_app(_sliverPage(refreshed)));
      await tester.pump();
      final after = _tops(tester);
      // The page did not follow it, and the last of the rows in sight, which
      // no row left or joined, are where they were.
      for (final name in before.keys.skip(4)) {
        expect(after[name], closeTo(before[name]!, 0.5), reason: name);
      }
      expect(after, hasLength(greaterThan(before.length - 2)));
    });
  }

  testWidgets('a refresh that turns the order around keeps the row at the top '
      'of the screen there', (tester) async {
    await _pump(tester, _sliverPage(_rows(400)));
    _page.jumpTo(6000);
    await tester.pump();
    final before = _tops(tester);
    await tester.pumpWidget(_app(_sliverPage(_rows(400).reversed.toList())));
    await tester.pump();
    expect(
      before.entries.where(
        (e) => ((_tops(tester)[e.key] ?? 0) - e.value).abs() < 0.5,
      ),
      isNotEmpty,
    );
  });

  testWidgets('at the top, a row added above pushes the others down', (
    tester,
  ) async {
    await _pump(tester, _sliverPage(_rows(40)));
    final first = tester.getTopLeft(find.text('Item 0')).dy;
    await tester.pumpWidget(_app(_sliverPage(_rows(41, shift: -1))));
    await tester.pump();
    expect(_page.offset, 0);
    // Item 0 holds a long note, its name centred in a taller row.
    expect(
      tester.getTopLeft(find.text('Item -1')).dy,
      closeTo(_viewport(tester).top + 120 + 40 + 10, 10),
    );
    expect(tester.getTopLeft(find.text('Item 0')).dy, greaterThan(first + 30));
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

  testWidgets('a drag moves the rows at its own pace over rows never '
      'measured, and they stay put as it lets go', (tester) async {
    await _pump(tester, _sliverPage(_rows(400)));
    final header = tester.getTopLeft(find.text('Name')).dy;
    final drag = _page.position.drag(DragStartDetails(), () {});
    Future<void> move(double by) async {
      final before = _tops(tester);
      drag.update(
        DragUpdateDetails(
          globalPosition: Offset.zero,
          delta: Offset(0, -by),
          primaryDelta: -by,
        ),
      );
      await tester.pump();
      if (_page.offset > 0) {
        expect(_moved(before, _tops(tester)), closeTo(by, 0.5));
      }
    }

    for (var i = 0; i < 60; i++) {
      await move(90);
    }
    for (var i = 0; i < 20; i++) {
      await move(-90);
    }
    final held = _tops(tester);
    drag.end(DragEndDetails(primaryVelocity: 0));
    await tester.pump();
    await tester.pump();
    expect(_moved(held, _tops(tester)), closeTo(0, 0.5));

    // Dragged back to the top, the rows come back where they started.
    final again = _page.position.drag(DragStartDetails(), () {});
    for (var i = 0; i < 200 && _page.offset > 0; i++) {
      final before = _tops(tester);
      again.update(
        DragUpdateDetails(
          globalPosition: Offset.zero,
          delta: const Offset(0, 90),
          primaryDelta: 90,
        ),
      );
      await tester.pump();
      if (_page.offset > 0) {
        expect(_moved(before, _tops(tester)), closeTo(-90, 0.5));
      }
    }
    expect(_page.offset, 0);
    expect(tester.getTopLeft(find.text('Name')).dy, header);
    again.end(DragEndDetails(primaryVelocity: 0));
    await tester.pump();
    expect(tester.getTopLeft(find.text('Name')).dy, header);
  });

  testWidgets('the scrollbar thumb drags the rows at the pointer\'s pace '
      'over rows never measured', (tester) async {
    await _pump(tester, _sliverPage(_rows(400), scrollbar: true));
    // The thumb fades in.
    await tester.pump(const Duration(milliseconds: 500));
    final viewport = _viewport(tester);
    final position = _page.position;
    double thumb() {
      final fraction =
          position.viewportDimension /
          (position.maxScrollExtent + position.viewportDimension);
      return (viewport.height * fraction).clamp(18.0, viewport.height);
    }

    double thumbTop() =>
        (viewport.height - thumb()) *
        position.pixels /
        position.maxScrollExtent;
    var y = viewport.top + 5;
    final gesture = await tester.startGesture(
      Offset(viewport.right - 3, y),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump();
    // Past the drag's slop, the thumb follows from where the pointer holds it.
    y += 10;
    await gesture.moveTo(Offset(viewport.right - 3, y));
    await tester.pump();
    final grip = y - viewport.top - thumbTop();
    final paces = <double>[];
    for (var i = 0; i < 150; i++) {
      final before = _tops(tester);
      final asked = 2 * position.maxScrollExtent / (viewport.height - thumb());
      y += 2;
      await gesture.moveTo(Offset(viewport.right - 3, y));
      await tester.pump();
      expect(y - viewport.top - thumbTop(), closeTo(grip, 0.5));
      if (_moved(before, _tops(tester)) case final seen?) {
        paces.add(seen / asked);
      }
    }
    await gesture.up();
    await tester.pump();
    paces.sort();
    expect(paces, hasLength(greaterThan(100)));
    expect(paces.first, greaterThan(0.95), reason: '$paces');
    expect(paces.last, lessThan(1.05), reason: '$paces');
    expect(paces[paces.length ~/ 2], closeTo(1, 0.02));
  });

  testWidgets('Ctrl+End shows the last row whole at the bottom, the arrows '
      'one more row at a time', (tester) async {
    await _pump(tester, _sliverPage(_rows(400)));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await _chord(
      tester,
      LogicalKeyboardKey.controlLeft,
      LogicalKeyboardKey.end,
    );
    // The last row ends at the bottom: what follows the table starts there.
    expect(
      tester.getTopLeft(find.text('Below', skipOffstage: false)).dy,
      closeTo(_viewport(tester).bottom, 0.5),
    );
    // From the top, the arrows bring each row in at the bottom, whole.
    await _chord(
      tester,
      LogicalKeyboardKey.controlLeft,
      LogicalKeyboardKey.home,
    );
    await _key(tester, LogicalKeyboardKey.arrowDown);
    double? bottom;
    for (var i = 0; i < 30; i++) {
      await _key(tester, LogicalKeyboardKey.arrowDown);
      final ring = tester.getRect(_ring);
      expect(ring.bottom, lessThanOrEqualTo(_viewport(tester).bottom + 0.5));
      if (bottom != null) expect(ring.bottom, closeTo(bottom, 0.5));
      if (ring.bottom > _viewport(tester).bottom - 20) bottom = ring.bottom;
    }
    expect(bottom, isNotNull);
    // And back up, each row comes in at the top, under the header.
    double? top;
    for (var i = 0; i < 30; i++) {
      await _key(tester, LogicalKeyboardKey.arrowUp);
      final ring = tester.getRect(_ring);
      expect(_shown(tester, _ring), isTrue);
      if (top != null && _page.offset > 120) {
        expect(ring.top, closeTo(top, 0.5));
      }
      if (ring.top < _viewport(tester).top + 60) top = ring.top;
    }
  });

  // The rows Ctrl+End lays out for the first time, in the room the page
  // caches past the screen, move the page by what they measured: by 13 with
  // 450, and by 199 with 550, before the last row is shown.
  for (final cache in const [0.0, 250.0, 450.0, 550.0, 1000.0]) {
    testWidgets('Ctrl+End shows the last row whole at the bottom with '
        '${cache.round()} cached past the screen', (tester) async {
      await _pump(
        tester,
        _sliverPage(_rows(400), cache: ScrollCacheExtent.pixels(cache)),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await _chord(
        tester,
        LogicalKeyboardKey.controlLeft,
        LogicalKeyboardKey.end,
      );
      expect(
        tester.getTopLeft(find.text('Below', skipOffstage: false)).dy,
        closeTo(_viewport(tester).bottom, 0.5),
      );
    });
  }

  testWidgets(
    'back from a row\'s page by a click, the row it opened is where '
    'it was, ringed, though rows came above it meanwhile',
    (tester) async {
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic;
      CollectionPosition? saved;
      var rows = _rows(400);
      var away = false;
      await _pump(
        tester,
        AdminScope(
          child: StatefulBuilder(
            builder: (context, setState) {
              if (away) {
                return Button(
                  'Back',
                  onPressed: () => setState(() {
                    rows = _rows(403, shift: -3);
                    away = false;
                  }),
                );
              }
              return _sliverPage(
                rows,
                initialPosition: saved,
                onLeave: (position) => saved = position,
                onRowTap: (_) => setState(() => away = true),
              );
            },
          ),
        ),
      );
      _page.jumpTo(3000);
      await tester.pump();
      final name =
          (find.textContaining('Item ').evaluate().elementAt(4).widget as Text)
              .data!;
      final before = tester.getTopLeft(find.text(name)).dy;
      await clickOn(tester, find.text(name));
      expect(saved?.opened, int.parse(name.split(' ').last));

      await clickOn(tester, find.text('Back'));
      expect(tester.getTopLeft(find.text(name)).dy, closeTo(before, 0.5));
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'CollectionTable');
      expect(
        tester
            .getRect(paintedRings(defaultTokens))
            .inflate(8)
            .contains(tester.getCenter(find.text(name))),
        isTrue,
      );
    },
    variant: const TargetPlatformVariant({
      TargetPlatform.macOS,
      TargetPlatform.windows,
    }),
  );

  testWidgets('back without a row opened, rows of one height are as far '
      'into the rows as they were', (tester) async {
    CollectionPosition? saved;
    var away = false;
    late StateSetter host;
    await _pump(
      tester,
      StatefulBuilder(
        builder: (context, setState) {
          host = setState;
          if (away) return const Text('elsewhere');
          return _sliverPage(
            _rows(400),
            fit: false,
            initialPosition: saved,
            onLeave: (position) => saved = position,
          );
        },
      ),
    );
    _page.jumpTo(3000);
    await tester.pump();
    final offset = _page.offset;
    host(() => away = true);
    await tester.pump();
    // Under the 120 of the page above the table, the header sticks.
    expect(saved?.offset, closeTo(offset - 120, 0.5));
    expect(saved?.opened, isNull);
    host(() => away = false);
    for (var i = 0; i < 3; i++) {
      await tester.pump();
    }
    expect(_page.offset, closeTo(offset, 0.5));
  });

  testWidgets('back from a row\'s page, the row is at the height it was on a '
      'page that had not scrolled to the rows', (tester) async {
    CollectionPosition? saved;
    var above = 400.0;
    var away = false;
    late StateSetter host;
    await _pump(
      tester,
      StatefulBuilder(
        builder: (context, setState) {
          host = setState;
          if (away) return const Text("a row's page");
          return _sliverPage(
            _rows(400),
            above: above,
            initialPosition: saved,
            onLeave: (position) => saved = position,
            onRowTap: (_) => setState(() => away = true),
          );
        },
      ),
    );
    final item = find.text('Item 0');
    // From the page's top, then part of the way, then with what is above the
    // rows grown meanwhile.
    for (final (offset, grown) in [(0.0, 0.0), (250.0, 0.0), (250.0, 60.0)]) {
      _page.jumpTo(offset);
      await tester.pump();
      final before = tester.getTopLeft(item).dy;
      await tester.tap(item);
      await tester.pump();
      expect(find.text("a row's page"), findsOneWidget);

      host(() {
        above += grown;
        away = false;
      });
      for (var i = 0; i < 4; i++) {
        await tester.pump();
      }
      expect(tester.getTopLeft(item).dy, closeTo(before, 0.5));
      expect(_page.offset, closeTo(offset + grown, 0.5));
      expect(
        tester.getRect(_ring).inflate(8).contains(tester.getCenter(item)),
        isTrue,
      );
    }
  });

  testWidgets('back without a row opened, a page that had not scrolled into '
      'the rows is where it was', (tester) async {
    CollectionPosition? saved;
    var above = 400.0;
    var away = false;
    late StateSetter host;
    await _pump(
      tester,
      StatefulBuilder(
        builder: (context, setState) {
          host = setState;
          if (away) return const Text('elsewhere');
          return _sliverPage(
            _rows(400),
            above: above,
            initialPosition: saved,
            onLeave: (position) => saved = position,
          );
        },
      ),
    );
    // Part of the way, then with the first row right under the header, then
    // at the page's top, which stays there though what is above has grown.
    for (final (offset, grown) in [(250.0, 0.0), (400.0, 0.0), (0.0, 60.0)]) {
      _page.jumpTo(offset);
      await tester.pump();
      host(() => away = true);
      await tester.pump();
      expect(saved?.offset, 0);
      expect(saved?.pageOffset, offset);

      host(() {
        above += grown;
        away = false;
      });
      for (var i = 0; i < 3; i++) {
        await tester.pump();
      }
      expect(_page.offset, offset);
    }
  });

  testWidgets('scrollToTopOn brings the table\'s top back under the page\'s '
      'top', (tester) async {
    Widget page(Object query) => _sliverPage(_rows(400), scrollToTopOn: query);
    await _pump(tester, page('a'));
    _page.jumpTo(5000);
    await tester.pump();
    await tester.pumpWidget(_app(page('b')));
    await tester.pump();
    expect(_page.offset, closeTo(120, 0.5));
    expect(
      tester.getTopLeft(find.text('Name')).dy,
      lessThan(_viewport(tester).top + 40),
    );
    expect(_shown(tester, find.text('Item 0')), isTrue);
    // A table whose top is in sight stays where it is.
    _page.jumpTo(60);
    await tester.pump();
    await tester.pumpWidget(_app(page('c')));
    await tester.pump();
    expect(_page.offset, 60);
  });

  testWidgets('rows of one height know the whole extent from the start', (
    tester,
  ) async {
    await _pump(tester, _sliverPage(_rows(400), fit: false));
    final first = tester.getRect(find.text('Item 0'));
    final second = tester.getRect(find.text('Item 1'));
    expect(second.top - first.top, 40, reason: 'long notes do not grow it');
    final end = _page.position.maxScrollExtent;
    expect(end, 120 + 40 + 400 * 40 + 80 - _viewport(tester).height);
    _page.jumpTo(end);
    await tester.pump();
    expect(_page.position.maxScrollExtent, end);
    expect(find.text('Item 399'), findsOneWidget);
  });

  testWidgets('a cell edits in place', (tester) async {
    final rows = _rows(40);
    final names = {for (final r in rows) r.id: r.name};
    late StateSetter host;
    await _pump(
      tester,
      StatefulBuilder(
        builder: (context, setState) {
          host = setState;
          return _sliverPage(
            rows,
            columns: [
              TableColumn<_Row>(
                id: 'name',
                label: 'Name',
                fixed: 160,
                cell: (r) => Text(names[r.id]!),
                editBuilder: (r, session) => TableTextEditor(
                  session: session,
                  value: names[r.id]!,
                  onCommit: (v) => host(() => names[r.id] = v),
                ),
              ),
              TableColumn<_Row>(
                id: 'note',
                label: 'Note',
                minWidth: 200,
                cell: (r) => Text(r.note),
              ),
            ],
          );
        },
      ),
    );
    await tester.tap(find.text('Item 2'));
    await tester.pump();
    await _key(tester, LogicalKeyboardKey.f2);
    expect(find.byType(TextField), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Renamed');
    await _key(tester, LogicalKeyboardKey.enter);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Renamed'), findsOneWidget);
    expect(find.text('Item 2'), findsNothing);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('a row is selected by its box, every row by the header\'s', (
    tester,
  ) async {
    final rows = _rows(400);
    var selected = <_Row>{};
    await _pump(
      tester,
      StatefulBuilder(
        builder: (context, setState) => _sliverPage(
          rows,
          selected: selected,
          onSelectionChanged: (s) => setState(() => selected = s),
        ),
      ),
    );
    await tester.tap(find.bySemanticsLabel('Select row 3'));
    await tester.pump();
    expect(selected.map((r) => r.id), [2]);
    await tester.tap(find.bySemanticsLabel('Select all on page'));
    await tester.pump();
    expect(selected, hasLength(400));
  });

  testWidgets('Shift+F10 and a long press open the row menu', (tester) async {
    final chosen = <int>[];
    await _pump(
      tester,
      _sliverPage(
        _rows(400),
        rowMenu: (r) => [
          MenuItem('Open ${r.name}', onSelect: () => chosen.add(r.id)),
        ],
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    // From the first row to one built only on the way down.
    for (var i = 0; i < 24; i++) {
      await _key(tester, LogicalKeyboardKey.arrowDown);
    }
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.f10);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    // Under the row it is for.
    expect(
      tester.getRect(find.text('Open Item 24')).top,
      greaterThan(tester.getRect(find.text('Item 24')).top),
    );
    await tester.tap(find.text('Open Item 24'));
    await tester.pumpAndSettle();
    expect(chosen, [24]);

    await tester.longPressAt(tester.getCenter(find.text('Item 22')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open Item 22'));
    await tester.pumpAndSettle();
    expect(chosen, [24, 22]);
  });

  testWidgets('right to left, the columns run from the right and scroll '
      'sideways the other way', (tester) async {
    await _pump(
      tester,
      _sliverPage(_rows(40), columns: _columns(noteMin: 700, pinName: true)),
      size: const Size(600, 600),
      direction: TextDirection.rtl,
    );
    final name = tester.getRect(find.text('Name'));
    final note = tester.getRect(find.text('Note'));
    expect(name.left, greaterThan(note.right), reason: 'Name first, right');
    final item = tester.getTopRight(find.text('Item 1')).dx;
    final pointer = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(
      pointer.hover(tester.getCenter(find.text('Item 1'))),
    );
    await tester.sendEventToBinding(pointer.scroll(const Offset(-120, 0)));
    await tester.pump();
    // The pinned name stays; the note moves away from it, rightwards.
    expect(tester.getTopRight(find.text('Item 1')).dx, item);
    expect(tester.getTopLeft(find.text('Note')).dx, note.left + 120);
  });

  testWidgets('a first load shows skeleton rows under the header', (
    tester,
  ) async {
    await _pump(tester, _sliverPage(const [], loading: true));
    expect(find.byType(Skeleton), findsNothing, reason: 'not before 150ms');
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Name'), findsOneWidget);
    expect(find.byType(TopProgressBar), findsOneWidget);
    expect(find.byType(Skeleton), findsWidgets);
    expect(
      tester.getRect(find.byType(Skeleton).first).top,
      greaterThan(tester.getRect(find.text('Name')).bottom),
    );
    expect(find.text('Below'), findsOneWidget);
  });

  testWidgets('a refetch veils the rows, not the header, and holds taps', (
    tester,
  ) async {
    final taps = <int>[];
    Widget page(bool loading) => _sliverPage(
      _rows(40),
      loading: loading,
      onRowTap: (r) => taps.add(r.id),
    );
    await _pump(tester, page(true));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('Item 1'), warnIfMissed: false);
    await tester.pump();
    expect(taps, isEmpty);
    await tester.pumpWidget(_app(page(false)));
    await tester.tap(find.text('Item 1'));
    await tester.pump();
    expect(taps, [1]);
  });

  testWidgets('no rows show the empty state, an error the error, under the '
      'header', (tester) async {
    await _pump(tester, _sliverPage(const []));
    expect(find.text('Nothing here yet'), findsOneWidget);
    expect(
      tester.getRect(find.text('Nothing here yet')).top,
      greaterThan(tester.getRect(find.text('Name')).bottom),
    );
    expect(find.text('Below'), findsOneWidget);
    await tester.pumpWidget(
      _app(_sliverPage(_rows(40), error: const Text("Couldn't load"))),
    );
    await tester.pump();
    expect(find.text("Couldn't load"), findsOneWidget);
    expect(find.text('Item 1'), findsNothing);
  });

  testWidgets('a table that scrolls sideways shades the edge it hides '
      'columns past', (tester) async {
    await _pump(
      tester,
      _sliverPage(_rows(40), columns: _columns(noteMin: 700, pinName: true)),
      size: const Size(600, 600),
    );
    final border = defaultTokens.palette.border;
    final viewport = tester.renderObject(find.byType(CustomScrollView));
    // A row's rule after its pinned column, 1px wide at its last pixel.
    bool rule(Symbol method, List<dynamic> arguments) =>
        method == #drawRect &&
        (arguments[0] as Rect).left == 159 &&
        (arguments[0] as Rect).width == 1 &&
        (arguments[1] as Paint).color.toARGB32() == border.toARGB32();
    // A shadow, drawn with a gradient, [from] its left edge.
    bool Function(Symbol, List<dynamic>) shadow(double from) =>
        (method, arguments) =>
            method == #drawRect &&
            (arguments[0] as Rect).left == from &&
            (arguments[0] as Rect).width == 8 &&
            (arguments[1] as Paint).shader != null;
    expect(viewport, isNot(paints..something(rule)));
    expect(viewport, isNot(paints..something(shadow(160))));
    expect(viewport, paints..something(shadow(592)));
    final pointer = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(
      pointer.hover(tester.getCenter(find.text('Item 1'))),
    );
    await tester.sendEventToBinding(pointer.scroll(const Offset(120, 0)));
    await tester.pump();
    expect(viewport, paints..something(rule));
    expect(viewport, paints..something(shadow(160)));
    // Scrolled to the end, no shadow there.
    await tester.sendEventToBinding(pointer.scroll(const Offset(2000, 0)));
    await tester.pump();
    expect(viewport, isNot(paints..something(shadow(592))));
  });

  testWidgets('a slow refresh keeps the header, and the columns where they '
      'were scrolled sideways', (tester) async {
    Widget page({bool loading = false, int shift = 0}) => _sliverPage(
      _rows(40 - shift, shift: shift),
      columns: _columns(noteMin: 700),
      loading: loading,
    );
    await _pump(tester, page(), size: const Size(600, 600));
    final pointer = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(
      pointer.hover(tester.getCenter(find.text('Item 1'))),
    );
    await tester.sendEventToBinding(pointer.scroll(const Offset(120, 0)));
    await tester.pump();
    final note = tester.getTopLeft(find.text('Note')).dx;
    final row = tester.getTopLeft(find.text(_long).first).dx;
    await tester.pumpWidget(_app(page(loading: true)));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(TopProgressBar), findsOneWidget);
    expect(tester.getTopLeft(find.text('Note')).dx, note);
    await tester.pumpWidget(_app(page(shift: 1)));
    await tester.pump();
    expect(find.byType(TopProgressBar), findsNothing);
    expect(tester.getTopLeft(find.text('Note')).dx, note);
    expect(tester.getTopLeft(find.text(_long).first).dx, row);
  });

  testWidgets('the keyboard brings back a row the page has scrolled past', (
    tester,
  ) async {
    await _pump(
      tester,
      _sliverPage(_rows(20), fit: false, above: 1500, below: 3000),
    );
    _page.jumpTo(1450);
    await tester.pump();
    await tester.tap(find.text('Item 3'));
    await tester.pump();
    await _key(tester, LogicalKeyboardKey.arrowDown);
    expect(_shown(tester, find.text('Item 4')), isTrue);
    _page.jumpTo(4000);
    await tester.pump();
    expect(find.text('Item 4'), findsNothing);
    await _key(tester, LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(_shown(tester, find.text('Item 5')), isTrue);
    expect(_ring, findsOneWidget);
  });

  testWidgets('the keyboard brings a row in whole from below the screen', (
    tester,
  ) async {
    await _pump(tester, _sliverPage(_rows(40), fit: false, above: 1000));
    _page.jumpTo(1000);
    await tester.pump();
    await tester.tap(find.text('Item 0'));
    await tester.pump();
    // The rows start well below the screen.
    _page.jumpTo(0);
    await tester.pump();
    expect(find.text('Item 0'), findsNothing);
    await _key(tester, LogicalKeyboardKey.arrowDown);
    await tester.pump();
    final item = tester.getRect(find.text('Item 1'));
    expect(_shown(tester, find.text('Item 1')), isTrue);
    // By as little as shows it: its row's bottom at the screen's.
    expect(item.bottom, closeTo(_viewport(tester).bottom - 10, 2));
  });

  testWidgets('a slow refresh that adds a row above keeps the rows in sight '
      'still', (tester) async {
    await _pump(tester, _sliverPage(_rows(400)));
    _page.jumpTo(3000);
    await tester.pump();
    final before = _tops(tester);
    await tester.pumpWidget(_app(_sliverPage(_rows(400), loading: true)));
    await tester.pump(const Duration(milliseconds: 200));
    expect(_moved(before, _tops(tester)), closeTo(0, 0.5));
    await tester.pumpWidget(_app(_sliverPage(_rows(401, shift: -1))));
    await tester.pump();
    expect(_moved(before, _tops(tester)), closeTo(0, 0.5));
  });

  testWidgets('an edit in place outlasts a slow refresh', (tester) async {
    Widget page({bool loading = false}) =>
        _sliverPage(_rows(40), columns: _editable(), loading: loading);
    await _pump(tester, page());
    await tester.tap(find.text('Item 2'));
    await tester.pump();
    await _key(tester, LogicalKeyboardKey.f2);
    await tester.enterText(find.byType(TextField), 'Draft');
    await tester.pumpWidget(_app(page(loading: true)));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpWidget(_app(page()));
    await tester.pump();
    expect(_draft(tester), 'Draft');
    expect(find.byType(TextField), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('an edit in place outlasts the page scrolling it away', (
    tester,
  ) async {
    await _pump(tester, _sliverPage(_rows(400), columns: _editable()));
    await tester.tap(find.text('Item 2'));
    await tester.pump();
    await _key(tester, LogicalKeyboardKey.f2);
    await tester.enterText(find.byType(TextField), 'Draft');
    await tester.pump();
    _page.jumpTo(6000);
    await tester.pump();
    await tester.pump();
    // The page stays where it went, by the heights there, rather than
    // scrolling back to the edit.
    expect(_page.offset, greaterThan(5000));
    expect(_draft(tester), 'Draft');
    _page.jumpTo(0);
    await tester.pump();
    expect(find.byType(TextField), findsOneWidget);
    expect(_draft(tester), 'Draft');
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('an edit in place outlasts the table growing narrower than its '
      'columns', (tester) async {
    await _pump(
      tester,
      _sliverPage(_rows(40), columns: _editable(noteMin: 400)),
    );
    await tester.tap(find.text('Item 2'));
    await tester.pump();
    await _key(tester, LogicalKeyboardKey.f2);
    await tester.enterText(find.byType(TextField), 'Draft');
    await tester.pump();
    tester.view.physicalSize = const Size(500, 600);
    await tester.pump();
    await tester.pump();
    expect(_draft(tester), 'Draft');
    expect(find.byType(TextField), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('assistive technology scrolls the columns sideways and brings '
      'a cell scrolled away back in', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(
      tester,
      _sliverPage(_rows(40), columns: _columns(noteMin: 700)),
      size: const Size(600, 600),
    );
    void perform(SemanticsNode node, SemanticsAction action) =>
        node.owner!.performAction(node.id, action);
    bool offers(SemanticsAction action) =>
        _tableNode(tester).getSemanticsData().hasAction(action);

    expect(offers(SemanticsAction.scrollLeft), isTrue);
    expect(offers(SemanticsAction.scrollRight), isFalse);
    final note = tester.getTopLeft(find.text('Note')).dx;
    perform(_tableNode(tester), SemanticsAction.scrollLeft);
    await tester.pump();
    expect(tester.getTopLeft(find.text('Note')).dx, lessThan(note));
    perform(_tableNode(tester), SemanticsAction.scrollLeft);
    await tester.pump();
    expect(offers(SemanticsAction.scrollLeft), isFalse);
    expect(offers(SemanticsAction.scrollRight), isTrue);
    // The names have gone past the left edge.
    expect(tester.getRect(find.text('Item 1')).right, lessThan(0));
    perform(
      tester.getSemantics(find.text('Item 1')),
      SemanticsAction.showOnScreen,
    );
    await tester.pump();
    expect(tester.getRect(find.text('Item 1')).left, greaterThanOrEqualTo(0));
    semantics.dispose();
  });

  testWidgets('the hover wash stays on the row under the pointer across a '
      'refresh', (tester) async {
    await _pump(tester, _sliverPage(_rows(400)));
    _page.jumpTo(3000);
    await tester.pump();
    final name = _tops(tester).keys.elementAt(4);
    final at = tester.getCenter(find.text(name));
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: at);
    addTearDown(gesture.removePointer);
    await tester.pump();
    final washed = _washed(tester);
    expect(washed, hasLength(1));
    await tester.pumpWidget(_app(_sliverPage(_rows(401, shift: -1))));
    await tester.pump();
    await tester.pump();
    expect(tester.getCenter(find.text(name)), at);
    expect(_washed(tester), washed);
  });

  testWidgets('a row above the screen that grows keeps the rows in sight '
      'still', (tester) async {
    var rows = _rows(400);
    await _pump(tester, _sliverPage(rows));
    _page.jumpTo(3000);
    await tester.pump();
    final id = _builtAbove(tester);
    final before = _inRoom(tester);
    rows = [
      for (final r in rows)
        r.id == id ? _Row(r.id, r.name, '$_long $_long $_long') : r,
    ];
    await tester.pumpWidget(_app(_sliverPage(rows)));
    await tester.pump();
    expect(_moved(before, _inRoom(tester)), closeTo(0, 0.5));
  });

  testWidgets('a row above the screen whose content grows later keeps the '
      'rows in sight still', (tester) async {
    int? later;
    Widget page() => _sliverPage(
      _rows(400),
      columns: [
        TableColumn<_Row>(
          id: 'name',
          label: 'Name',
          fixed: 160,
          cell: (r) => r.id == later ? _Later(r.name) : Text(r.name),
        ),
      ],
    );
    await _pump(tester, page());
    _page.jumpTo(3000);
    await tester.pump();
    later = _builtAbove(tester);
    await tester.pumpWidget(_app(page()));
    await tester.pump();
    final before = _inRoom(tester);
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pump();
    expect(_moved(before, _inRoom(tester)), closeTo(0, 0.5));
  });

  testWidgets('a sideways scroll past the end of the columns goes on to '
      'what lies under the table', (tester) async {
    var passed = 0;
    await _pump(
      tester,
      Listener(
        onPointerSignal: (event) => GestureBinding
            .instance
            .pointerSignalResolver
            .register(event, (_) => passed++),
        child: _sliverPage(_rows(40), columns: _columns(noteMin: 700)),
      ),
      size: const Size(600, 600),
    );
    final pointer = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(
      pointer.hover(tester.getCenter(find.text('Item 1'))),
    );
    await tester.sendEventToBinding(pointer.scroll(const Offset(120, 0)));
    await tester.pump();
    expect(passed, 0, reason: 'the columns took it');
    await tester.sendEventToBinding(pointer.scroll(const Offset(2000, 0)));
    await tester.pump();
    await tester.sendEventToBinding(pointer.scroll(const Offset(120, 0)));
    await tester.pump();
    expect(passed, 1, reason: 'at their end, the columns let it go');
  });

  testWidgets('a sideways drag on a row a refresh takes away ends', (
    tester,
  ) async {
    Widget page(int shift) => _sliverPage(
      _rows(40 - shift, shift: shift),
      columns: _columns(noteMin: 700),
    );
    await _pump(tester, page(0), size: const Size(600, 600));
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Item 1')),
    );
    await gesture.moveBy(const Offset(-40, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(-40, 0));
    await tester.pump();
    final columns = Scrollable.of(tester.element(find.text('Note'))).position;
    expect(columns.isScrollingNotifier.value, isTrue);
    await tester.pumpWidget(_app(page(2)));
    await tester.pump();
    expect(find.text('Item 1'), findsNothing);
    expect(columns.isScrollingNotifier.value, isFalse);
    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('a refresh that drops the row at the top of the screen builds '
      'only the rows near it', (tester) async {
    final built = <String>{};
    Widget page(List<_Row> rows) => _sliverPage(
      rows,
      columns: [
        TableColumn<_Row>(
          id: 'name',
          label: 'Name',
          fixed: 160,
          cell: (r) {
            built.add(r.name);
            return Text(r.name);
          },
        ),
      ],
    );
    final rows = _rows(400);
    await _pump(tester, page(rows));
    _page.jumpTo(8000);
    await tester.pump();
    final inSight = _inRoom(tester).keys.toList();
    final anchor = int.parse(inSight.first.substring(5));
    final moved = int.parse(inSight[3].substring(5));
    built.clear();
    await tester.pumpWidget(
      _app(
        page([
          rows[moved],
          for (final r in rows)
            if (r.id != anchor && r.id != moved) r,
        ]),
      ),
    );
    await tester.pump();
    // Only rows it keeps, on screen and in the page's cache on either side,
    // and the row moved to the top, built where it stood: none on the way
    // from the top, however far the page caches.
    final kept = {
      for (final e
          in find.textContaining('Item ', skipOffstage: false).evaluate())
        (e.widget as Text).data!,
    };
    expect(kept, isNotEmpty);
    expect(built.difference(kept)..remove(rows[moved].name), isEmpty);
  });

  testWidgets('the keyboard shows a row taller than the screen from its top', (
    tester,
  ) async {
    await _pump(
      tester,
      _sliverPage(
        _rows(40),
        columns: [
          TableColumn<_Row>(
            id: 'name',
            label: 'Name',
            fixed: 160,
            cell: (r) => r.id == 10
                ? SizedBox(height: 900, child: Text(r.name))
                : Text(r.name),
          ),
        ],
      ),
    );
    await tester.tap(find.text('Item 2'));
    await tester.pump();
    final room = _viewport(tester).top + 40;
    for (var i = 0; i < 8; i++) {
      await _key(tester, LogicalKeyboardKey.arrowDown);
    }
    // Its top under the header, its cell's padding above its name.
    final top = tester.getRect(find.text('Item 10')).top;
    expect(top, inInclusiveRange(room, room + 12));
    await _key(tester, LogicalKeyboardKey.arrowDown);
    await _key(tester, LogicalKeyboardKey.arrowUp);
    expect(tester.getRect(find.text('Item 10')).top, top);
  });
}
