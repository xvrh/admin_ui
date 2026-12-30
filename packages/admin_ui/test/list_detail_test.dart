import 'dart:async';

import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'painted_ring.dart';

const _desktops = TargetPlatformVariant({
  TargetPlatform.macOS,
  TargetPlatform.windows,
});

Future<void> _window(
  WidgetTester tester,
  Size size, {
  bool ringOnReturn = true,
  bool search = false,
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(_Page(ringOnReturn: ringOnReturn, search: search));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the list narrows beside the detail, and a row stays where it '
      'was clicked', (tester) async {
    await _window(tester, const Size(1200, 600));
    expect(find.text('Amount 4'), findsOneWidget);
    final before = tester.getTopLeft(find.text('Order 4')).dy;

    await tester.tap(find.text('Order 4'));
    await tester.pumpAndSettle();
    expect(find.text('Detail of 4'), findsOneWidget);
    expect(find.text('Amount 4'), findsNothing);
    expect(tester.getTopLeft(find.text('Order 4')).dy, before);
    expect(tester.getTopLeft(find.text('Detail of 4')).dx, 300);

    await tester.tap(find.text('Order 6'));
    await tester.pumpAndSettle();
    expect(find.text('Detail of 6'), findsOneWidget);
    expect(find.text('Detail of 4'), findsNothing);

    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Amount 4'), findsOneWidget);
    expect(tester.getTopLeft(find.text('Order 4')).dy, before);
  });

  testWidgets('the list keeps its scroll as the detail comes and goes', (
    tester,
  ) async {
    await _window(tester, const Size(1200, 600));
    await tester.drag(find.text('Order 8'), const Offset(0, -600));
    await tester.pumpAndSettle();
    final row = find.text('Order 20');
    final before = tester.getTopLeft(row).dy;

    await tester.tap(row);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(row).dy, before);
    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(row).dy, before);
  });

  testWidgets('too narrow for both, the detail covers the list, which waits '
      'behind it', (tester) async {
    await _window(tester, const Size(700, 600));
    await tester.tap(find.text('Order 4'));
    await tester.pumpAndSettle();
    expect(find.text('Detail of 4'), findsOneWidget);
    expect(find.text('Order 4'), findsNothing);
    expect(find.text('Order 4', skipOffstage: false), findsOneWidget);

    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Amount 4'), findsOneWidget);
  });

  testWidgets('the focus returns to the row opened, on its name, as the '
      'detail closes', (tester) async {
    await _window(tester, const Size(1200, 600));
    await tester.tap(find.text('Order 4'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TextField).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('Detail of 5'), findsOneWidget);
  });

  for (final (what, size) in [
    ('covered it', const Size(700, 600)),
    ('was beside it', const Size(1200, 600)),
  ]) {
    testWidgets(
      'back from a detail that $what, the focus is on the row opened, '
      'not in the box searched in before',
      (tester) async {
        await _window(tester, size, search: true);
        final field = find.byType(EditableText);
        await tester.tap(field);
        await tester.pump();
        await tester.tap(find.text('Order 4'));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(TextField).last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Back'));
        await tester.pumpAndSettle();

        expect(tester.widget<EditableText>(field).focusNode.hasFocus, isFalse);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(find.text('Detail of 5'), findsOneWidget);
      },
    );
  }

  testWidgets('the keyboard goes from row to row beside the detail', (
    tester,
  ) async {
    await _window(tester, const Size(1200, 600));
    await tester.tap(find.text('Order 4'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('Detail of 5'), findsOneWidget);
  });

  testWidgets('the keyboard stays on its row as others come in before it, and '
      'goes to the row opened by another way', (tester) async {
    await _window(tester, const Size(1200, 600));
    await tester.tap(find.text('Order 4'));
    await tester.pumpAndSettle();

    final page = tester.state<_PageState>(find.byType(_Page));
    page.insertFirst(100);
    await tester.pumpAndSettle();
    expect(find.text('Order 100'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('Detail of 5'), findsOneWidget);

    page.open(100);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('Detail of 1'), findsOneWidget);
  });

  for (final (what, size) in [
    ('covered it', const Size(700, 600)),
    ('was beside it', const Size(1200, 600)),
  ]) {
    testWidgets(
      'back by a click from a detail that $what, the row a click opened has '
      'the ring, but not without ringOnReturn',
      (tester) async {
        final ring = paintedRings(defaultTokens);
        for (final ringOnReturn in [true, false]) {
          await _window(tester, size, ringOnReturn: ringOnReturn);
          await clickOn(tester, find.text('Order 4'));
          expect(ring, findsNothing);
          await clickOn(tester, find.byType(TextField));
          await clickOn(tester, find.text('Back'));
          expect(ring, ringOnReturn ? findsOneWidget : findsNothing);
          if (ringOnReturn) {
            expect(
              tester
                  .getRect(ring)
                  .contains(tester.getCenter(find.text('Order 4'))),
              isTrue,
            );
          }

          // The keyboard left from the row, and so finds its ring there.
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await tester.pumpAndSettle();
          expect(find.text('Detail of 5'), findsOneWidget);
          await clickOn(tester, find.text('Back'));
          expect(ring, findsOneWidget);
        }
      },
      variant: _desktops,
    );
  }

  testWidgets('an open row has no ring as a dialog that a click closed gives '
      'the list the focus back', (tester) async {
    final ring = paintedRings(defaultTokens);
    await _window(tester, const Size(1200, 600));
    await clickOn(tester, find.text('Order 4'));
    final list = FocusManager.instance.primaryFocus;
    await clickOn(tester, find.text('Detail of 4'));
    unawaited(
      showConfirmDialog(
        tester.element(find.text('Detail of 4')),
        title: 'Go on?',
        message: 'As before.',
      ),
    );
    await tester.pumpAndSettle();
    await clickOn(tester, find.text('Cancel'));
    expect(FocusManager.instance.primaryFocus, list);
    expect(ring, findsNothing);

    // Back from the row, it has one.
    await clickOn(tester, find.text('Back'));
    expect(ring, findsOneWidget);
  }, variant: _desktops);

  testWidgets('the open row is filled and announced as selected', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _window(tester, const Size(1200, 600));
    await tester.tap(find.text('Order 4'));
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.text('Order 4')),
      isSemantics(isSelected: true),
    );
    expect(
      tester.getSemantics(find.text('Order 5')),
      isNot(isSemantics(isSelected: true)),
    );
    handle.dispose();
  });
}

class const _Page({
  final bool ringOnReturn = true,

  /// Whether a search box stands over the list.
  final bool search = false,
}) extends StatefulWidget {
  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  late final _orders = CollectionController<int>(
    fetcher: (q) async => CollectionPage(items: [..._ids], total: _ids.length),
    rowKey: (id) => id,
    initialQuery: const CollectionQuery(pageSize: 30),
  );
  final _ids = [for (var i = 1; i <= 30; i++) i];
  int? _open;

  void insertFirst(int id) {
    _ids.insert(0, id);
    _orders.refresh();
  }

  void open(int id) => setState(() => _open = id);

  @override
  void dispose() {
    _orders.dispose();
    super.dispose();
  }

  static final _name = TableColumn<int>(
    id: 'name',
    label: 'Order',
    cell: (id) => Text('Order $id'),
  );

  @override
  Widget build(BuildContext context) => MaterialApp(
    theme: buildAppTheme(defaultTokens),
    home: Scaffold(
      body: ListDetail(
        list: (context, beside) => Column(
          children: [
            if (widget.search) const TextField(),
            Expanded(
              child: Collection<int>(
                controller: _orders,
                columns: [
                  if (!beside)
                    TableColumn(
                      label: 'ID',
                      fixed: 80,
                      cell: (id) => Text('#$id'),
                    ),
                  _name,
                  if (!beside)
                    TableColumn(
                      label: 'Amount',
                      cell: (id) => Text('Amount $id'),
                    ),
                ],
                selectable: !beside,
                openRow: _open,
                ringOnReturn: widget.ringOnReturn,
                onRowTap: (id) => setState(() => _open = id),
              ),
            ),
          ],
        ),
        detail: switch (_open) {
          final id? => Column(
            key: ValueKey(id),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Detail of $id'),
              const TextField(),
              Button('Back', onPressed: () => setState(() => _open = null)),
            ],
          ),
          null => null,
        },
      ),
    ),
  );
}
