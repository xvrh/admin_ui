import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The keyboard on a control in a table's cell, as the rows change: it stays
/// with the record, and never presses the button of another.

class _Order(final int id, {final String status = 'new'});

class const _Orders({
  final bool sliver = false,
  final bool keyed = true,

  /// Columns after the name's; a button that approves its row by default.
  final List<TableColumn<_Order>> Function(_OrdersState state)? columns,
  final List<int> ids = const [1, 2, 3],
}) extends StatefulWidget {
  @override
  State<_Orders> createState() => _OrdersState();
}

class _OrdersState extends State<_Orders> {
  late var rows = [for (final id in widget.ids) _Order(id)];
  final approved = <int>[];

  /// What an approved order does to the rows.
  void Function(_Order order)? onApprove;

  bool loading = false;
  bool actions = true;

  void change(VoidCallback change) => setState(change);

  void approve(_Order order) => setState(() {
    approved.add(order.id);
    onApprove?.call(order);
  });

  void leave(_Order order) => rows = [
    for (final row in rows)
      if (row.id != order.id) row,
  ];

  @override
  Widget build(BuildContext context) {
    final columns = [
      TableColumn<_Order>(
        label: 'Order',
        flex: 1,
        cell: (r) => Text('Order ${r.id}'),
      ),
      if (actions)
        ...widget.columns?.call(this) ??
            [
              TableColumn<_Order>(
                id: 'approve',
                label: '',
                flex: 1,
                cell: (r) =>
                    Button('Approve ${r.id}', onPressed: () => approve(r)),
              ),
            ],
      TableColumn<_Order>(
        id: 'reject',
        label: '',
        flex: 1,
        cell: (r) => Button('Reject ${r.id}', onPressed: () => approve(r)),
      ),
    ];
    final rowKey = widget.keyed ? (_Order r) => r.id : null;
    return widget.sliver
        ? CustomScrollView(
            slivers: [
              SliverCollectionTable<_Order>(
                rows: rows,
                rowKey: rowKey,
                loading: loading,
                columns: columns,
              ),
            ],
          )
        : CollectionTable<_Order>(
            rows: rows,
            rowKey: rowKey,
            loading: loading,
            columns: columns,
          );
  }
}

Future<_OrdersState> _pump(WidgetTester tester, _Orders orders) async {
  tester.view.physicalSize = const Size(1000, 400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(defaultTokens),
      home: AdminScope(child: Material(child: orders)),
    ),
  );
  await tester.pumpAndSettle();
  return tester.state(find.byType(_Orders));
}

Future<void> _press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

/// Goes to the button of data row [row] (1 the first) with the keyboard.
Future<void> _enter(WidgetTester tester, int row, {int column = 1}) async {
  await _press(tester, LogicalKeyboardKey.tab);
  for (var i = 1; i < row; i++) {
    await _press(tester, LogicalKeyboardKey.arrowDown);
  }
  for (var i = 0; i < column; i++) {
    await _press(tester, LogicalKeyboardKey.arrowRight);
  }
  await _press(tester, LogicalKeyboardKey.enter);
}

/// The label of the button that has the keyboard.
String? _focusedButton() => FocusManager.instance.primaryFocus?.context
    ?.findAncestorWidgetOfExactType<Button>()
    ?.label;

bool _onTable() =>
    FocusManager.instance.primaryFocus?.debugLabel == 'CollectionTable';

/// The ring on the table's focused cell.
final _ring = find.byWidgetPredicate((w) => '${w.runtimeType}' == '_CellRing');

/// A button that gives way to a text once pressed.
class const _Once() extends StatefulWidget {
  @override
  State<_Once> createState() => _OnceState();
}

class _OnceState extends State<_Once> {
  var _done = false;

  @override
  Widget build(BuildContext context) => _done
      ? const Text('Approved')
      : Button('Approve', onPressed: () => setState(() => _done = true));
}

void main() {
  for (final sliver in [false, true]) {
    group(sliver ? 'SliverCollectionTable' : 'CollectionTable', () {
      testWidgets('a record that leaves takes its button with it', (
        tester,
      ) async {
        final orders = await _pump(tester, _Orders(sliver: sliver));
        orders.onApprove = orders.leave;
        await _enter(tester, 1);
        expect(_focusedButton(), 'Approve 1');
        await _press(tester, LogicalKeyboardKey.enter);
        expect(orders.approved, [1]);

        // On the row that took its place, one step short of its button.
        expect(_onTable(), isTrue);
        await _press(tester, LogicalKeyboardKey.enter);
        expect(orders.approved, [1]);
        expect(_focusedButton(), 'Approve 2');
        await _press(tester, LogicalKeyboardKey.enter);
        expect(orders.approved, [1, 2]);
      });

      testWidgets('the last record leaves the keyboard on the one before', (
        tester,
      ) async {
        final orders = await _pump(tester, _Orders(sliver: sliver));
        orders.onApprove = orders.leave;
        await _enter(tester, 3);
        await _press(tester, LogicalKeyboardKey.enter);
        expect(orders.approved, [3]);
        expect(_onTable(), isTrue);
        await _press(tester, LogicalKeyboardKey.enter);
        expect(orders.approved, [3]);
        expect(_focusedButton(), 'Approve 2');
      });

      testWidgets('the only record leaves the keyboard on the table', (
        tester,
      ) async {
        final orders = await _pump(
          tester,
          _Orders(sliver: sliver, ids: const [1]),
        );
        orders.onApprove = orders.leave;
        await _enter(tester, 1);
        await _press(tester, LogicalKeyboardKey.enter);
        await _press(tester, LogicalKeyboardKey.enter);
        expect(orders.approved, [1]);
        expect(_onTable(), isTrue);
        orders.change(() => orders.rows = [_Order(4)]);
        await tester.pumpAndSettle();
        await _press(tester, LogicalKeyboardKey.enter);
        expect(_focusedButton(), 'Approve 4');
      });

      testWidgets('a record that moves keeps the keyboard on its button', (
        tester,
      ) async {
        final orders = await _pump(tester, _Orders(sliver: sliver));
        await _enter(tester, 1);
        orders.change(() => orders.rows = [_Order(0), ...orders.rows]);
        await tester.pumpAndSettle();
        expect(_focusedButton(), 'Approve 1');
        await _press(tester, LogicalKeyboardKey.enter);
        expect(orders.approved, [1]);

        // Moved to the end by its own approval, as under a sort.
        orders.onApprove = (order) {
          orders.leave(order);
          orders.rows = [...orders.rows, _Order(order.id, status: 'approved')];
        };
        await _press(tester, LogicalKeyboardKey.enter);
        await _press(tester, LogicalKeyboardKey.enter);
        expect(orders.approved, [1, 1, 1]);

        // The table's focused cell went with it.
        await _press(tester, LogicalKeyboardKey.escape);
        await _press(tester, LogicalKeyboardKey.arrowUp);
        await _press(tester, LogicalKeyboardKey.enter);
        expect(_focusedButton(), 'Approve 3');
      });

      testWidgets('a column that goes takes its button with it', (
        tester,
      ) async {
        final orders = await _pump(tester, _Orders(sliver: sliver));
        orders.onApprove = (_) => orders.actions = false;
        await _enter(tester, 1);
        await _press(tester, LogicalKeyboardKey.enter);
        expect(orders.approved, [1]);
        // Not the button of the column that took its place.
        expect(_focusedButton(), isNull);
        expect(_onTable(), isTrue);
      });

      testWidgets('without a rowKey, the rows are told by their objects', (
        tester,
      ) async {
        final orders = await _pump(
          tester,
          _Orders(sliver: sliver, keyed: false),
        );
        orders.onApprove = orders.leave;
        await _enter(tester, 1);
        orders.change(() => orders.rows = [_Order(0), ...orders.rows]);
        await tester.pumpAndSettle();
        expect(_focusedButton(), 'Approve 1');
        await _press(tester, LogicalKeyboardKey.enter);
        await _press(tester, LogicalKeyboardKey.enter);
        expect(orders.approved, [1]);

        // New objects might be any record.
        expect(_focusedButton(), 'Approve 2');
        orders.change(() => orders.rows = [_Order(2), _Order(3)]);
        await tester.pumpAndSettle();
        expect(_focusedButton(), isNull);
        expect(_onTable(), isTrue);
      });

      testWidgets('a dialog its button opens has the keyboard', (tester) async {
        final orders = await _pump(tester, _Orders(sliver: sliver));
        orders.onApprove = (order) {
          orders.leave(order);
          showDialog<void>(
            context: orders.context,
            builder: (context) => AlertDialog(
              content: const Text('Approved'),
              actions: [
                Button(
                  'Close',
                  autofocus: true,
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          );
        };
        await _enter(tester, 1);
        await _press(tester, LogicalKeyboardKey.enter);
        expect(_focusedButton(), 'Close');
        await _press(tester, LogicalKeyboardKey.enter);
        expect(find.text('Approved'), findsNothing);
        expect(orders.approved, [1]);
        expect(_onTable(), isTrue);
      });

      testWidgets('scrolled away from, it is not scrolled back to', (
        tester,
      ) async {
        final orders = await _pump(
          tester,
          _Orders(sliver: sliver, ids: [for (var i = 1; i <= 60; i++) i]),
        );
        await _enter(tester, 1);
        expect(_focusedButton(), 'Approve 1');
        final position = tester
            .stateList<ScrollableState>(find.bySubtype<Scrollable>())
            .map((s) => s.position)
            .firstWhere((p) => p.axis == Axis.vertical);
        position.jumpTo(1200);
        await tester.pumpAndSettle();
        orders.change(() => orders.leave(orders.rows.first));
        await tester.pumpAndSettle();
        expect(position.pixels, moreOrLessEquals(1200, epsilon: 60));
        expect(_onTable(), isTrue);
        await _press(tester, LogicalKeyboardKey.enter);
        expect(orders.approved, isEmpty);

        // Back at the top, each row has its own button.
        position.jumpTo(0);
        await tester.pumpAndSettle();
        expect(find.text('Approve 1').hitTestable(), findsNothing);
        expect(
          tester.getCenter(find.text('Approve 2')).dy,
          moreOrLessEquals(tester.getCenter(find.text('Order 2')).dy),
        );
      });

      testWidgets('a field typed in keeps the keyboard as its row moves', (
        tester,
      ) async {
        final written = <int, String>{};
        final orders = await _pump(
          tester,
          _Orders(
            sliver: sliver,
            columns: (state) => [
              TableColumn(
                id: 'note',
                label: 'Note',
                flex: 1,
                cell: (r) => InputField(
                  key: ValueKey(r.id),
                  onChanged: (text) => state.change(() => written[r.id] = text),
                ),
              ),
            ],
          ),
        );
        await _enter(tester, 1);
        tester.testTextInput.enterText('a');
        await tester.pumpAndSettle();
        orders.change(() => orders.rows = [_Order(0), ...orders.rows]);
        await tester.pumpAndSettle();
        tester.testTextInput.enterText('ab');
        await tester.pumpAndSettle();
        expect(written, {1: 'ab'});
      });

      testWidgets('a refetch of new objects leaves a field alone', (
        tester,
      ) async {
        final written = <String>[];
        await _pump(
          tester,
          _Orders(
            sliver: sliver,
            keyed: false,
            columns: (state) => [
              TableColumn(
                id: 'note',
                label: 'Note',
                flex: 1,
                cell: (r) => InputField(
                  onChanged: (text) => state.change(() {
                    written.add(text);
                    state.rows = [for (final row in state.rows) _Order(row.id)];
                  }),
                ),
              ),
            ],
          ),
        );
        await _enter(tester, 1);
        for (final text in ['a', 'ab', 'abc']) {
          tester.testTextInput.enterText(text);
          await tester.pumpAndSettle();
        }
        expect(written, ['a', 'ab', 'abc']);
      }, skip: sliver); // A sliver's rows are kept by their objects.
    });
  }

  testWidgets('a control that goes leaves the ring on its cell', (
    tester,
  ) async {
    final done = <int>{};
    await _pump(
      tester,
      _Orders(
        columns: (state) => [
          TableColumn(
            id: 'approve',
            label: '',
            flex: 1,
            cell: (r) => done.contains(r.id)
                ? const Text('Approved')
                : Button(
                    'Approve ${r.id}',
                    onPressed: () => state.change(() => done.add(r.id)),
                  ),
          ),
        ],
      ),
    );
    await _enter(tester, 2);
    await _press(tester, LogicalKeyboardKey.enter);
    expect(_onTable(), isTrue);
    expect(_ring, findsOneWidget);
    await _press(tester, LogicalKeyboardKey.arrowDown);
    await _press(tester, LogicalKeyboardKey.enter);
    expect(_focusedButton(), 'Approve 3');
  });

  testWidgets('a control that goes on its own leaves the ring too', (
    tester,
  ) async {
    final orders = await _pump(
      tester,
      _Orders(
        columns: (state) => [
          TableColumn(
            id: 'approve',
            label: '',
            flex: 1,
            cell: (r) => const _Once(),
          ),
        ],
      ),
    );
    await _enter(tester, 2);
    // The table is built again meanwhile, and finds the keyboard in place.
    orders.change(() {});
    await tester.pumpAndSettle();
    expect(_focusedButton(), 'Approve');
    await _press(tester, LogicalKeyboardKey.enter);
    expect(_onTable(), isTrue);
    expect(_ring, findsOneWidget);
  });

  testWidgets('a page scrolled away from it stays where it is', (tester) async {
    late StateSetter set;
    var rows = [for (var i = 1; i <= 5; i++) i];
    tester.view.physicalSize = const Size(800, 400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(defaultTokens),
        home: Material(
          child: StatefulBuilder(
            builder: (context, setState) {
              set = setState;
              return ListView(
                children: [
                  CollectionTable<int>(
                    rows: rows,
                    rowKey: (r) => r,
                    shrinkWrap: true,
                    columns: [
                      TableColumn(
                        label: 'Approve',
                        cell: (r) => Button('Approve $r', onPressed: () {}),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2000),
                ],
              );
            },
          ),
        ),
      ),
    );
    await _enter(tester, 1, column: 0);
    expect(_focusedButton(), 'Approve 1');
    final page = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    // The table is still built, just above what shows.
    page.jumpTo(rows.length * 60 + 60);
    await tester.pumpAndSettle();
    final at = page.pixels;
    set(() => rows = rows.sublist(1));
    await tester.pumpAndSettle();
    expect(page.pixels, at);
    expect(_onTable(), isTrue);
  });

  testWidgets('a press ends on the record it began on', (tester) async {
    final orders = await _pump(tester, const _Orders());
    final press = await tester.startGesture(
      tester.getCenter(find.text('Approve 1')),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump(const Duration(milliseconds: 20));
    orders.change(() => orders.rows = [_Order(0), ...orders.rows]);
    await tester.pump();
    await press.up();
    await tester.pumpAndSettle();
    expect(orders.approved, isEmpty);
  });

  testWidgets('a click on a row ends on the row it began on', (tester) async {
    final opened = <int>[];
    var rows = [1, 2, 3];
    late StateSetter set;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(defaultTokens),
        home: Material(
          child: StatefulBuilder(
            builder: (context, setState) {
              set = setState;
              return CollectionTable<int>(
                rows: rows,
                rowKey: (r) => r,
                onRowTap: opened.add,
                columns: [
                  TableColumn(label: 'Order', cell: (r) => Text('Order $r')),
                ],
              );
            },
          ),
        ),
      ),
    );
    final press = await tester.startGesture(
      tester.getCenter(find.text('Order 1')),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump(const Duration(milliseconds: 20));
    set(() => rows = [0, 1, 2, 3]);
    await tester.pump();
    await press.up();
    await tester.pumpAndSettle();
    expect(opened, isEmpty);
  });

  testWidgets('rows that share a key keep the keyboard on their button', (
    tester,
  ) async {
    final orders = await _pump(tester, const _Orders(ids: [1, 1, 2]));
    await _enter(tester, 1);
    final button = FocusManager.instance.primaryFocus;
    orders.change(() {});
    await tester.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus, button);
    expect(_focusedButton(), 'Approve 1');
  });

  testWidgets('a detail that closes or leaves gives its row the keyboard', (
    tester,
  ) async {
    var rows = [1, 2, 3];
    final open = {1, 2, 3};
    late StateSetter set;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(defaultTokens),
        home: Material(
          child: StatefulBuilder(
            builder: (context, setState) {
              set = setState;
              return CollectionTable<int>(
                rows: rows,
                rowKey: (r) => r,
                shrinkWrap: true,
                rowDetail: (r) => open.contains(r)
                    ? TableRowDetail(
                        builder: (_, _) => Button('Ship $r', onPressed: () {}),
                      )
                    : null,
                columns: [
                  TableColumn(
                    label: 'Order',
                    cell: (r) => Button('Open $r', onPressed: () {}),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
    Focus.of(tester.element(find.text('Ship 1'))).requestFocus();
    await tester.pumpAndSettle();
    set(() => rows = [0, 1, 2, 3]);
    await tester.pumpAndSettle();
    expect(_focusedButton(), 'Ship 1');

    set(() => open.remove(1));
    await tester.pumpAndSettle();
    expect(_onTable(), isTrue);
    await _press(tester, LogicalKeyboardKey.enter);
    expect(_focusedButton(), 'Open 1');

    Focus.of(tester.element(find.text('Ship 3'))).requestFocus();
    await tester.pumpAndSettle();
    set(() => rows = [0, 1, 2]);
    await tester.pumpAndSettle();
    expect(_onTable(), isTrue);
    await _press(tester, LogicalKeyboardKey.enter);
    expect(_focusedButton(), 'Ship 2');
  });

  for (final sliver in [false, true]) {
    testWidgets('an open menu never comes to act on another column'
        '${sliver ? ', in a sliver' : ''}', (tester) async {
      final picked = <String>[];
      TableColumn<_Order> menu(String id) => TableColumn(
        id: id,
        label: '',
        flex: 1,
        cell: (r) => Menu(
          entries: [
            MenuItem('Pick', onSelect: () => picked.add('$id ${r.id}')),
          ],
          builder: (context, menu) => Button(id, onPressed: menu.toggle),
        ),
      );
      var first = true;
      final orders = await _pump(
        tester,
        _Orders(
          sliver: sliver,
          columns: (state) => [if (first) menu('archive'), menu('delete')],
        ),
      );
      await _enter(tester, 1);
      await _press(tester, LogicalKeyboardKey.enter);
      expect(find.text('Pick'), findsOneWidget);
      orders.change(() => first = false);
      await tester.pumpAndSettle();
      if (find.text('Pick').evaluate().isNotEmpty) {
        await tester.tap(find.text('Pick'));
        await tester.pumpAndSettle();
      }
      expect(picked, isEmpty);
    });
  }

  testWidgets('an open menu never comes to act on another record', (
    tester,
  ) async {
    final deleted = <int>[];
    final orders = await _pump(
      tester,
      _Orders(
        columns: (state) => [
          TableColumn(
            id: 'menu',
            label: '',
            flex: 1,
            cell: (r) => Menu(
              entries: [MenuItem('Delete', onSelect: () => deleted.add(r.id))],
              builder: (context, menu) =>
                  Button('More ${r.id}', onPressed: menu.toggle),
            ),
          ),
        ],
      ),
    );
    await _enter(tester, 1);
    await _press(tester, LogicalKeyboardKey.enter);
    expect(find.text('Delete'), findsOneWidget);
    orders.change(() => orders.rows = [_Order(0), ...orders.rows]);
    await tester.pumpAndSettle();
    if (find.text('Delete').evaluate().isNotEmpty) {
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
    }
    expect(deleted, anyOf(isEmpty, [1]));
  });
}
