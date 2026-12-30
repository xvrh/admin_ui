import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'painted_ring.dart';

// A list that gives its place to a row's page and gets it back stands where
// it stood, with the focus on the row it opened. The mouse opens the rows and
// presses Back: the ring on the row is there although a click brought the user
// back.

const _desktops = TargetPlatformVariant({
  TargetPlatform.macOS,
  TargetPlatform.windows,
});

class _Row(final int id, final String name);

final _columns = [TableColumn<_Row>(label: 'Name', cell: (r) => Text(r.name))];

/// The rows the fetcher serves, which a test may change while the list is
/// away.
List<_Row> _source = [];

CollectionController<_Row> _controller() {
  _source = [for (var i = 0; i < 40; i++) _Row(i, 'row $i')];
  return CollectionController<_Row>(
    rowKey: (r) => r.id,
    searchDebounce: Duration.zero,
    initialQuery: const CollectionQuery(pageSize: 50),
    fetcher: (q) async {
      final rows = [..._source];
      if (q.sortKey != null && !q.ascending) rows.setAll(0, rows.reversed);
      return CollectionPage(items: rows, total: rows.length);
    },
  );
}

/// A list page that a row's page takes the place of, as a router swaps them.
class const _Host(
  final CollectionController<_Row> controller, {
  super.key,
  final CollectionViewMode viewMode = CollectionViewMode.table,

  /// Whether opening a row leaves for its page.
  final bool leaves = true,
  final Widget? above,
  final bool ringOnReturn = true,
}) extends StatefulWidget {
  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  bool away = false;

  void leave() => setState(() => away = true);
  void back() => setState(() => away = false);

  @override
  Widget build(BuildContext context) {
    if (away) {
      return Column(
        children: [
          const Text('a row\'s page'),
          Button('Back', onPressed: back),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ?widget.above,
        Expanded(
          child: Collection<_Row>(
            controller: widget.controller,
            columns: _columns,
            viewMode: widget.viewMode,
            ringOnReturn: widget.ringOnReturn,
            cardBuilder: (context, row) =>
                SizedBox(height: 120, child: Text('card ${row.name}')),
            onRowTap: (_) {
              if (widget.leaves) leave();
            },
          ),
        ),
      ],
    );
  }
}

final _host = GlobalKey<_HostState>();

Future<void> _pump(WidgetTester tester, Widget host) async {
  tester.view
    ..physicalSize = const Size(800, 600)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(irisTheme.tokens),
      home: Scaffold(body: host),
    ),
  );
  await tester.pumpAndSettle();
}

/// The rows' vertical scroll, in a table or a card view.
ScrollPosition _rows(WidgetTester tester) => tester
    .stateList<ScrollableState>(
      find.byWidgetPredicate(
        (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
      ),
    )
    .single
    .position;

Future<void> _scrollTo(WidgetTester tester, double offset) async {
  _rows(tester).jumpTo(offset);
  await tester.pumpAndSettle();
}

Future<void> _goAndComeBack(WidgetTester tester) async {
  if (!_host.currentState!.away) _host.currentState!.leave();
  await tester.pumpAndSettle();
  expect(find.text('a row\'s page'), findsOneWidget);
  await clickOn(tester, find.text('Back'));
}

/// Pushes a row's page over the list, which stays under it.
void _pushPage(BuildContext context) => Navigator.of(context).push<void>(
  MaterialPageRoute(
    builder: (context) => Scaffold(
      body: Center(
        child: Button('Back', onPressed: () => Navigator.of(context).pop()),
      ),
    ),
  ),
);

double _top(WidgetTester tester, String text) =>
    tester.getTopLeft(find.text(text)).dy;

bool get _gridFocused =>
    FocusManager.instance.primaryFocus?.debugLabel == 'CollectionTable';

Finder get _ring => paintedRings(irisTheme.tokens);

bool _ringOn(WidgetTester tester, String text) => tester
    .getRect(_ring)
    .inflate(8)
    .contains(tester.getCenter(find.text(text)));

void main() {
  testWidgets('a table back from a row\'s page shows that row where it was, '
      'ringed', (tester) async {
    final rows = _controller();
    addTearDown(rows.dispose);
    await _pump(tester, _Host(rows, key: _host));
    await _scrollTo(tester, 600);
    final before = _top(tester, 'row 20');

    await clickOn(tester, find.text('row 20'));
    await _goAndComeBack(tester);

    expect(_rows(tester).pixels, 600);
    expect(_top(tester, 'row 20'), before);
    expect(_gridFocused, isTrue);
    expect(_ringOn(tester, 'row 20'), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(_ringOn(tester, 'row 21'), isTrue);
  }, variant: _desktops);

  testWidgets('the ring of the row come back to stays through a click beside, '
      'and goes with the focus', (tester) async {
    final rows = _controller();
    addTearDown(rows.dispose);
    await _pump(
      tester,
      _Host(rows, key: _host, above: const Text('Every row')),
    );
    await clickOn(tester, find.text('row 5'));
    await _goAndComeBack(tester);
    expect(_ringOn(tester, 'row 5'), isTrue);

    await clickOn(tester, find.text('Every row'));
    expect(_gridFocused, isTrue);
    expect(_ringOn(tester, 'row 5'), isTrue);

    final grid = FocusManager.instance.primaryFocus!..unfocus();
    await tester.pumpAndSettle();
    grid.requestFocus();
    await tester.pumpAndSettle();
    expect(_gridFocused, isTrue);
    expect(_ring, findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(_ringOn(tester, 'row 6'), isTrue);
  }, variant: _desktops);

  for (final ringOnReturn in [true, false]) {
    testWidgets(
      'a table that a row\'s page was pushed over has the ring on '
      'that row after${ringOnReturn ? '' : ', but not without ringOnReturn'}',
      (tester) async {
        final rows = [for (var i = 0; i < 10; i++) _Row(i, 'row $i')];
        await _pump(
          tester,
          Builder(
            builder: (context) => CollectionTable<_Row>(
              rows: rows,
              rowKey: (r) => r.id,
              columns: _columns,
              ringOnReturn: ringOnReturn,
              onRowTap: (_) => _pushPage(context),
            ),
          ),
        );
        await clickOn(tester, find.text('row 5'));
        await clickOn(tester, find.text('Back'));

        expect(_gridFocused, isTrue);
        ringOnReturn
            ? expect(_ringOn(tester, 'row 5'), isTrue)
            : expect(_ring, findsNothing);
      },
      variant: _desktops,
    );
  }

  /// Four cards to tick, whose tap calls [onCardTap], under what [above] puts
  /// there.
  Widget cards({
    required void Function(BuildContext) onCardTap,
    Widget Function(BuildContext)? above,
    Widget Function(_Row row)? trailing,
  }) => Builder(
    builder: (context) => Column(
      children: [
        ?above?.call(context),
        const Text('Every row'),
        Expanded(
          child: CollectionCards<_Row>(
            rows: [for (var i = 0; i < 4; i++) _Row(i, 'row $i')],
            rowKey: (r) => r.id,
            cardBuilder: (context, row) => SizedBox(
              height: 60,
              child: Row(children: [Text(row.name), ?trailing?.call(row)]),
            ),
            selected: const {},
            onSelectionChanged: (_) {},
            onCardTap: (_) => onCardTap(context),
          ),
        ),
      ],
    ),
  );

  testWidgets('cards to tick that a card\'s page was pushed over have the ring '
      'on that card after, until the focus moves', (tester) async {
    await _pump(tester, cards(onCardTap: _pushPage));
    await clickOn(tester, find.text('row 1'));
    expect(_ring, findsNothing);
    await clickOn(tester, find.text('Back'));
    expect(_ringOn(tester, 'row 1'), isTrue);
    await clickOn(tester, find.text('Every row'));
    expect(_ringOn(tester, 'row 1'), isTrue);
    await clickOn(tester, find.text('row 2'));
    expect(_ring, findsNothing);
  }, variant: _desktops);

  testWidgets('a control in a card that had the focus as the page opened has '
      'no ring after, nor has the card', (tester) async {
    await _pump(
      tester,
      cards(
        onCardTap: _pushPage,
        trailing: (row) => MenuButton(
          icon: Icons.more_horiz,
          entries: [MenuItem('Copy', onSelect: () {})],
        ),
      ),
    );
    await clickOn(tester, find.byType(MenuButton).at(1));
    await clickOn(tester, find.text('Every row'));
    await clickOn(tester, find.text('row 1'));
    await clickOn(tester, find.text('Back'));
    expect(_ring, findsNothing);
    Focus.of(tester.element(find.text('row 1'))).requestFocus();
    await tester.pumpAndSettle();
    expect(_ring, findsNothing);
  }, variant: _desktops);

  testWidgets('a card has no ring at a click on it, once Back gave the focus '
      'to something else', (tester) async {
    final search = FocusNode();
    addTearDown(search.dispose);
    await _pump(
      tester,
      cards(
        above: (_) => InputField(value: '', focusNode: search),
        onCardTap: _pushPage,
      ),
    );
    await clickOn(tester, find.text('row 1'));
    search.requestFocus();
    await tester.pumpAndSettle();
    Navigator.of(tester.element(find.text('Back'))).pop();
    await tester.pumpAndSettle();
    expect(search.hasFocus, isTrue);

    await clickOn(tester, find.text('row 1'));
    await tester.pumpAndSettle();
    expect(_ring, findsNothing);
  }, variant: _desktops);

  Widget ask(BuildContext context) => Button(
    'Ask',
    onPressed: () =>
        showConfirmDialog(context, title: 'Go on?', message: 'As before.'),
  );
  for (final (what, list) in [
    ('card', cards(above: ask, onCardTap: (_) {})),
    (
      'row',
      Builder(
        builder: (context) => Column(
          children: [
            ask(context),
            const Text('Every row'),
            Expanded(
              child: CollectionTable<_Row>(
                rows: [for (var i = 0; i < 4; i++) _Row(i, 'row $i')],
                rowKey: (r) => r.id,
                columns: _columns,
                onRowTap: (_) {},
              ),
            ),
          ],
        ),
      ),
    ),
  ]) {
    testWidgets('a $what whose tap opened no page has no ring as something '
        'else gives the focus back', (tester) async {
      await _pump(tester, list);
      await clickOn(tester, find.text('row 1'));
      final focus = FocusManager.instance.primaryFocus!;
      void expectNoRing() {
        expect(FocusManager.instance.primaryFocus, focus);
        expect(_ring, findsNothing);
      }

      // Another window.
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
        await tester.pumpAndSettle();
      }
      expectNoRing();

      // A dialog that a click opened.
      await clickOn(tester, find.text('Ask'));
      await clickOn(tester, find.text('Cancel'));
      expectNoRing();

      // The app, once a key has moved the focus on.
      await clickOn(tester, find.text('row 1'));
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(focus.hasPrimaryFocus, isFalse);
      await clickOn(tester, find.text('Every row'));
      focus.requestFocus();
      await tester.pumpAndSettle();
      expectNoRing();
    }, variant: _desktops);
  }

  testWidgets('without ringOnReturn, a row a click opened comes back focused '
      'but not ringed', (tester) async {
    final rows = _controller();
    addTearDown(rows.dispose);
    await _pump(tester, _Host(rows, key: _host, ringOnReturn: false));
    await _scrollTo(tester, 600);

    await clickOn(tester, find.text('row 20'));
    await _goAndComeBack(tester);

    expect(_gridFocused, isTrue);
    expect(_ring, findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    expect(_ringOn(tester, 'row 21'), isTrue);
  }, variant: _desktops);

  testWidgets('rows that came above it while away do not move it', (
    tester,
  ) async {
    final rows = _controller();
    addTearDown(rows.dispose);
    await _pump(tester, _Host(rows, key: _host));
    await _scrollTo(tester, 600);
    final before = _top(tester, 'row 20');
    await clickOn(tester, find.text('row 20'));

    _source.insertAll(0, [for (var i = 0; i < 3; i++) _Row(100 + i, 'new $i')]);
    await rows.refresh(background: true);
    await _goAndComeBack(tester);

    expect(_top(tester, 'row 20'), before);
  }, variant: _desktops);

  testWidgets('without ringOnReturn, a row the keyboard opened still comes '
      'back with its ring', (tester) async {
    final rows = _controller();
    addTearDown(rows.dispose);
    await _pump(tester, _Host(rows, key: _host, ringOnReturn: false));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    expect(_gridFocused, isTrue);
    // Focus lands on the first row.
    for (var i = 0; i < 5; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    }
    await tester.pump();
    expect(_ringOn(tester, 'row 5'), isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await _goAndComeBack(tester);

    expect(_gridFocused, isTrue);
    expect(_ringOn(tester, 'row 5'), isTrue);
  }, variant: _desktops);

  testWidgets('a list left with its opened row out of sight comes back '
      'scrolled as it was, its focus left alone', (tester) async {
    final rows = _controller();
    addTearDown(rows.dispose);
    await _pump(tester, _Host(rows, key: _host, leaves: false));
    await clickOn(tester, find.text('row 2'));
    await _scrollTo(tester, 1000);
    FocusManager.instance.primaryFocus?.unfocus();

    await _goAndComeBack(tester);

    expect(_rows(tester).pixels, 1000);
    expect(_gridFocused, isFalse);
  }, variant: _desktops);

  testWidgets('focus another control holds stays there', (tester) async {
    final rows = _controller();
    addTearDown(rows.dispose);
    await _pump(
      tester,
      _Host(rows, key: _host, above: const TextField(autofocus: true)),
    );
    await _scrollTo(tester, 600);
    await clickOn(tester, find.text('row 20'));
    await _goAndComeBack(tester);

    expect(_rows(tester).pixels, 600);
    expect(_gridFocused, isFalse);
    expect(
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<TextField>(),
      isNotNull,
    );
  }, variant: _desktops);

  testWidgets('a click on a selectable page leaves the focus to the row', (
    tester,
  ) async {
    final rows = _controller();
    addTearDown(rows.dispose);
    await _pump(tester, SelectionArea(child: _Host(rows, key: _host)));
    await _scrollTo(tester, 600);
    await clickOn(tester, find.text('row 20'));

    // A click on the page gives the SelectionArea around it the focus,
    // which is the focus given back when the page goes.
    await clickOn(tester, find.text('a row\'s page'));
    expect(
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<SelectableRegion>(),
      isNotNull,
    );
    await clickOn(tester, find.text('Back'));

    expect(_gridFocused, isTrue);
    expect(_ringOn(tester, 'row 20'), isTrue);
  }, variant: _desktops);

  testWidgets('a query changed while away starts the list at the top', (
    tester,
  ) async {
    final rows = _controller();
    addTearDown(rows.dispose);
    await _pump(tester, _Host(rows, key: _host));
    await _scrollTo(tester, 600);
    await clickOn(tester, find.text('row 20'));

    rows.sortBy('name', false);
    await _goAndComeBack(tester);

    expect(rows.position, isNull);
    expect(_rows(tester).pixels, 0);
    expect(_gridFocused, isFalse);
  }, variant: _desktops);

  testWidgets('rows that land after the table is built are scrolled to', (
    tester,
  ) async {
    const position = CollectionPosition(offset: 400);
    Widget table({required bool loaded}) => CollectionTable<_Row>(
      rows: loaded ? [for (var i = 0; i < 40; i++) _Row(i, 'row $i')] : [],
      loading: !loaded,
      rowKey: (r) => r.id,
      columns: _columns,
      initialPosition: position,
    );
    await _pump(tester, table(loaded: false));
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(irisTheme.tokens),
        home: Scaffold(body: table(loaded: true)),
      ),
    );
    await tester.pumpAndSettle();

    expect(_rows(tester).pixels, 400);
  }, variant: _desktops);

  testWidgets('a card view back from a card\'s page is scrolled as it was, '
      'the card focused', (tester) async {
    final rows = _controller();
    addTearDown(rows.dispose);
    await _pump(
      tester,
      _Host(rows, key: _host, viewMode: CollectionViewMode.cards),
    );
    await _scrollTo(tester, 500);

    await clickOn(tester, find.text('card row 12'));
    await _goAndComeBack(tester);

    expect(_rows(tester).pixels, 500);
    expect(
      Focus.of(tester.element(find.text('card row 12'))).hasPrimaryFocus,
      isTrue,
    );
    expect(_ringOn(tester, 'card row 12'), isTrue);
  }, variant: _desktops);
}
