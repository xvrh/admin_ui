import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// What opens a page takes its address beside the callback, and is announced
// as a link to it. What a browser does with one is in
// `test/browser/links_browser_test.dart`.

final _uri = Uri.parse('/orders/2');

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    theme: buildAppTheme(irisTheme.tokens),
    home: Scaffold(body: SizedBox(width: 700, height: 500, child: child)),
  ),
);

/// The addresses of the links on the page, in reading order.
List<String> _links(WidgetTester tester) => [
  for (final node in find.semantics.byFlag(SemanticsFlag.isLink).evaluate())
    '${node.getSemanticsData().linkUrl}',
];

void main() {
  final columns = [
    TableColumn<int>(label: 'Name', flex: 1, cell: (r) => Text('Order $r')),
    TableColumn<int>(label: 'Total', flex: 1, cell: (r) => Text('$r euros')),
  ];
  Uri? rowUri(int row) => row == 1 ? null : Uri.parse('/orders/$row');

  final widgets = <String, Widget Function(void Function() open)>{
    'a Tappable': (open) => Tappable(
      onTap: open,
      uri: _uri,
      child: const SizedBox(height: 40, child: Text('Order 2')),
    ),
    'a TextLink': (open) => TextLink('Order 2', onPressed: open, uri: _uri),
    'a ListRow': (open) => ListRow('Order 2', onTap: open, uri: _uri),
    'a StatCard': (open) =>
        StatCard(label: 'Order 2', value: '3', onTap: open, uri: _uri),
    'a tile of an AttentionGrid': (open) => AttentionGrid(
      title: 'To do',
      items: [
        AttentionItem(
          label: 'Order 2',
          count: 3,
          icon: Icons.undo,
          onTap: open,
          uri: _uri,
        ),
      ],
    ),
    'a crumb': (open) => Breadcrumbs([
      Crumb('Order 2', onTap: open, uri: _uri),
      const Crumb('Refund'),
    ]),
    'a sidebar entry': (open) => Sidebar(
      entries: [NavItem('Order 2', icon: Icons.undo, onTap: open, uri: _uri)],
    ),
    'a row of a CollectionTable': (open) => CollectionTable<int>(
      rows: const [1, 2],
      columns: columns,
      onRowTap: (_) => open(),
      rowUri: rowUri,
    ),
    'a row of a SliverCollectionTable': (open) => CustomScrollView(
      slivers: [
        SliverCollectionTable<int>(
          rows: const [1, 2],
          columns: columns,
          onRowTap: (_) => open(),
          rowUri: rowUri,
        ),
      ],
    ),
    'a card of a CollectionCards': (open) => CollectionCards<int>(
      rows: const [1, 2],
      cardBuilder: (_, r) => Text('Order $r'),
      onCardTap: (_) => open(),
      cardUri: rowUri,
    ),
    'a card of a KanbanBoard': (open) => KanbanBoard<int>(
      columns: const [
        KanbanColumn(id: 'new', title: 'New', items: [1, 2]),
      ],
      itemKey: (r) => r,
      cardBuilder: (_, r) => Text('Order $r'),
      onCardTap: (_) => open(),
      cardUri: rowUri,
    ),
    'a card a KanbanBoard moves': (open) => KanbanBoard<int>(
      columns: const [
        KanbanColumn(id: 'new', title: 'New', items: [1, 2]),
        KanbanColumn(id: 'sent', title: 'Sent', items: []),
      ],
      itemKey: (r) => r,
      cardBuilder: (_, r) => Text('Order $r'),
      onCardTap: (_) => open(),
      onMove: (_, _, _) {},
      cardUri: rowUri,
    ),
  };
  for (final MapEntry(key: name, value: build) in widgets.entries) {
    testWidgets('$name is announced as one link, and its tap opens', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      var opened = 0;
      await _pump(tester, build(() => opened++));
      await tester.pumpAndSettle();

      expect(_links(tester), ['$_uri']);
      final link = find.semantics.byFlag(SemanticsFlag.isLink);
      expect(link.evaluate().single.label, contains('Order 2'));

      tester.semantics.tap(link);
      await tester.pumpAndSettle();
      expect(opened, 1);
      await tester.tap(find.text('Order 2'));
      await tester.pumpAndSettle();
      expect(opened, 2);
      semantics.dispose();
    });
  }

  testWidgets('either view of a Collection has its rows as links', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final controller = CollectionController<int>(
      fetcher: (_) async => const CollectionPage(items: [1, 2, 3], total: 3),
      rowKey: (r) => r,
    );
    addTearDown(controller.dispose);
    for (final mode in CollectionViewMode.values) {
      await _pump(
        tester,
        Collection<int>(
          controller: controller,
          columns: columns,
          viewMode: mode,
          cardBuilder: (_, r) => Text('Order $r'),
          onRowTap: (_) {},
          rowUri: rowUri,
          canOpen: (r) => r != 3,
        ),
      );
      await tester.pumpAndSettle();
      expect(_links(tester), ['/orders/2'], reason: '$mode');
    }
    semantics.dispose();
  });

  testWidgets('an address alone makes no link', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(
      tester,
      Column(
        children: [
          StatCard(label: 'Orders', value: '3', uri: _uri),
          Expanded(
            child: CollectionTable<int>(
              rows: const [1, 2],
              columns: columns,
              rowUri: rowUri,
            ),
          ),
        ],
      ),
    );
    expect(_links(tester), isEmpty);
    semantics.dispose();
  });

  testWidgets('off the web a key held changes nothing', (tester) async {
    var opened = 0;
    await _pump(
      tester,
      Tappable(
        onTap: () => opened++,
        uri: _uri,
        child: const SizedBox(height: 40, child: Text('Order 2')),
      ),
    );
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.tap(find.text('Order 2'), kind: PointerDeviceKind.mouse);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(opened, 1);
  });
}
