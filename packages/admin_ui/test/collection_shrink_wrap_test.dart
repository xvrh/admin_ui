import 'package:admin_ui/admin_ui.dart';
import 'package:admin_ui/src/common/ui/focus_ring.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// A table, a grid of cards or a collection that takes its rows' height,
// for a page that scrolls.

class _Row {
  final int id;
  final String name;
  const _Row(this.id, this.name);
}

List<_Row> _rows(int n) => [for (var i = 0; i < n; i++) _Row(i, 'Item $i')];

final _columns = [
  TableColumn<_Row>(id: 'name', label: 'Name', cell: (r) => Text(r.name)),
];

/// A 40px header over 40px rows.
CollectionTable<_Row> _table(
  List<_Row> rows, {
  bool shrinkWrap = true,
  bool loading = false,
  Widget? error,
}) => CollectionTable<_Row>(
  rows: rows,
  columns: _columns,
  rowKey: (r) => r.id,
  rowHeight: 40,
  headerHeight: 40,
  loading: loading,
  error: error,
  shrinkWrap: shrinkWrap,
);

/// [child] between two texts, in a page that scrolls, in an 800 × 600
/// window.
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

/// [child] given at most [height], from the top.
Widget _room(double height, Widget child) => Align(
  alignment: Alignment.topLeft,
  child: ConstrainedBox(
    constraints: BoxConstraints(maxWidth: 800, maxHeight: height),
    child: child,
  ),
);

Future<void> _pump(WidgetTester tester, Widget body) async {
  tester.view
    ..physicalSize = const Size(800, 600)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(defaultTokens),
      home: Scaffold(body: body),
    ),
  );
  await tester.pump();
}

double _heightOf(WidgetTester tester, Finder finder) =>
    tester.getSize(finder).height;

Finder get _tableFinder => find.byType(CollectionTable<_Row>);

/// The vertical scroll position of the table's own rows.
ScrollPosition _rowsScroll(WidgetTester tester) => tester
    .stateList<ScrollableState>(
      find.descendant(
        of: _tableFinder,
        matching: find.byWidgetPredicate((w) => w is Scrollable),
      ),
    )
    .firstWhere((s) => s.position.axis == Axis.vertical)
    .position;

/// The page's own scroll position.
ScrollPosition _pageScroll(WidgetTester tester) => tester
    .state<ScrollableState>(
      find
          .ancestor(of: find.text('Above'), matching: find.byType(Scrollable))
          .first,
    )
    .position;

/// The focused cell's ring.
Rect _ring(WidgetTester tester) =>
    tester.getRect(find.byWidgetPredicate((w) => w is FocusRing && w.focused));

void main() {
  group('CollectionTable', () {
    testWidgets('in a page that scrolls, it is its header and its rows tall', (
      tester,
    ) async {
      await _pump(tester, _page(_table(_rows(3))));
      expect(tester.takeException(), isNull);
      expect(_heightOf(tester, _tableFinder), 40 + 3 * 40);
      expect(tester.getTopLeft(find.text('Name')).dy, lessThan(50 + 40));
      expect(tester.getTopLeft(find.text('Below')).dy, 50 + 40 + 3 * 40);
    });

    testWidgets('not shrink-wrapped, it fills the height it is given', (
      tester,
    ) async {
      await _pump(tester, _room(400, _table(_rows(3), shrinkWrap: false)));
      expect(_heightOf(tester, _tableFinder), 400);
    });

    testWidgets('given more room than its rows, it is no taller than they', (
      tester,
    ) async {
      await _pump(tester, _room(400, _table(_rows(3))));
      expect(_heightOf(tester, _tableFinder), 40 + 3 * 40);
    });

    testWidgets('given less room than its rows, it scrolls them under its '
        'header', (tester) async {
      await _pump(tester, _room(400, _table(_rows(30))));
      expect(_heightOf(tester, _tableFinder), 400);
      expect(_rowsScroll(tester).maxScrollExtent, 40 + 30 * 40 - 400);
      final header = tester.getTopLeft(find.text('Name'));
      await tester.drag(find.text('Item 3'), const Offset(0, -200));
      await tester.pump();
      expect(_rowsScroll(tester).pixels, greaterThan(0));
      expect(tester.getTopLeft(find.text('Name')), header);
    });

    testWidgets('empty, it is its header over the empty body', (tester) async {
      await _pump(tester, _page(_table(const [])));
      expect(tester.takeException(), isNull);
      final table = tester.getRect(_tableFinder);
      final empty = tester.getRect(find.byType(EmptyState));
      expect(empty.top, greaterThanOrEqualTo(table.top + 40));
      expect(empty.bottom, lessThanOrEqualTo(table.bottom));
      expect(table.height, lessThan(600), reason: 'not the window');
      expect(tester.getTopLeft(find.text('Below')).dy, table.bottom);
    });

    testWidgets('failed, it is its header over the error', (tester) async {
      await _pump(
        tester,
        _page(
          _table(
            _rows(3),
            error: const SizedBox(height: 120, child: Text('Failed')),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(_heightOf(tester, _tableFinder), 40 + 120);
      expect(find.text('Item 0'), findsNothing);
    });

    testWidgets('a first load shows three skeleton rows', (tester) async {
      await _pump(tester, _page(_table(const [], loading: true)));
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.takeException(), isNull);
      expect(_heightOf(tester, _tableFinder), 40 + 3 * 40);
    });

    group('the keyboard', () {
      setUp(() {
        FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.alwaysTraditional;
      });
      tearDown(() {
        FocusManager.instance.highlightStrategy =
            FocusHighlightStrategy.automatic;
      });

      Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
        await tester.sendKeyEvent(key);
        await tester.pump();
      }

      testWidgets('scrolls the page to the focused row', (tester) async {
        await _pump(tester, _page(_table(_rows(30))));
        await tester.tap(find.text('Item 0'));
        await tester.pump();
        for (var i = 0; i < 20; i++) {
          await press(tester, LogicalKeyboardKey.arrowDown);
        }
        expect(_pageScroll(tester).pixels, greaterThan(0));
        final ring = _ring(tester);
        expect(ring.contains(tester.getCenter(find.text('Item 20'))), isTrue);
        expect(ring.top, greaterThanOrEqualTo(0));
        expect(ring.bottom, lessThanOrEqualTo(600));

        await press(tester, LogicalKeyboardKey.arrowUp);
        for (var i = 0; i < 20; i++) {
          await press(tester, LogicalKeyboardKey.arrowUp);
        }
        expect(
          _ring(tester).contains(tester.getCenter(find.text('Name'))),
          isTrue,
        );
        expect(_ring(tester).top, greaterThanOrEqualTo(0), reason: 'header');
      });

      testWidgets("PageDown moves by the rows the page's screen holds", (
        tester,
      ) async {
        await _pump(tester, _page(_table(_rows(30))));
        await tester.tap(find.text('Item 0'));
        await tester.pump();
        await press(tester, LogicalKeyboardKey.pageDown);
        // (600 - 40) / 40 rows: the window, not the 1240px table.
        final ring = _ring(tester);
        expect(ring.contains(tester.getCenter(find.text('Item 14'))), isTrue);
        expect(ring.bottom, lessThanOrEqualTo(600));
      });
    });
  });

  group('CollectionCards', () {
    Widget cards(List<_Row> rows) => CollectionCards<_Row>(
      rows: rows,
      cardBuilder: (_, r) => Text(r.name),
      minTileWidth: 300,
      tileHeight: 100,
      shrinkWrap: true,
    );

    testWidgets('in a page that scrolls, the grid is as tall as its cards', (
      tester,
    ) async {
      await _pump(tester, _page(cards(_rows(4))));
      expect(tester.takeException(), isNull);
      // Two rows of two: padding, card, spacing, card, padding.
      expect(_heightOf(tester, find.byType(CollectionCards<_Row>)), 248);
      expect(tester.getTopLeft(find.text('Below')).dy, 50 + 248);
    });

    testWidgets('empty, it is as tall as the empty state', (tester) async {
      await _pump(tester, _page(cards(const [])));
      expect(tester.takeException(), isNull);
      expect(
        _heightOf(tester, find.byType(CollectionCards<_Row>)),
        _heightOf(tester, find.byType(EmptyState)),
      );
    });
  });

  group('Collection', () {
    late CollectionController<_Row> c;

    setUp(
      () => c = CollectionController<_Row>(
        rowKey: (r) => r.id,
        searchDebounce: Duration.zero,
        initialQuery: const CollectionQuery(pageSize: 10),
        fetcher: (q) async => CollectionPage(items: _rows(10), total: 25),
      ),
    );
    tearDown(() => c.dispose());

    Collection<_Row> collection({
      CollectionViewMode viewMode = CollectionViewMode.table,
    }) => Collection<_Row>(
      controller: c,
      columns: _columns,
      rowHeight: 40,
      headerHeight: 40,
      viewMode: viewMode,
      cardBuilder: (_, r) => Text(r.name),
      tileHeight: 100,
      shrinkWrap: true,
    );

    testWidgets('in a page that scrolls, the pager follows the last row', (
      tester,
    ) async {
      await _pump(tester, _page(collection()));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final table = tester.getRect(_tableFinder);
      final pager = tester.getRect(find.byType(Pager));
      expect(table.height, 40 + 10 * 40);
      expect(pager.top, table.bottom);
      expect(tester.getTopLeft(find.text('Below')).dy, pager.bottom);
    });

    testWidgets('given less room, its rows scroll over the pager', (
      tester,
    ) async {
      await _pump(tester, _room(300, collection()));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final pager = tester.getRect(find.byType(Pager));
      expect(pager.bottom, 300);
      expect(tester.getRect(_tableFinder).bottom, pager.top);
      expect(_rowsScroll(tester).maxScrollExtent, greaterThan(0));
    });

    testWidgets('in cards too', (tester) async {
      await _pump(
        tester,
        _page(collection(viewMode: CollectionViewMode.cards)),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final grid = tester.getRect(find.byType(CollectionCards<_Row>));
      expect(tester.getRect(find.byType(Pager)).top, grid.bottom);
      expect(find.text('Item 9'), findsOne);
    });
  });
}
