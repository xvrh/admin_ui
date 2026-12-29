import 'package:admin_ui/admin_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutterware/router_outlet.dart';
import 'package:material_ui/material_ui.dart';

import 'readme/list_address.dart' as recipe;

void main() {
  testWidgets("admin_ui README's list in its address, on router_outlet", (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final reads = <CollectionQuery>[];
    Future<CollectionPage<recipe.Order>> fetch(CollectionQuery query) async {
      reads.add(query);
      return const CollectionPage(
        items: [recipe.Order(number: 42, total: 10)],
        total: 1,
      );
    }

    late BuildContext app;
    await tester.pumpWidget(
      RouterOutlet.root(
        child: MaterialApp(
          theme: buildAppTheme(irisTheme.tokens),
          builder: (context, child) => ToastScope(child: child!),
          home: AdminScope(
            child: Builder(
              builder: (context) {
                app = context;
                return RouterOutlet({
                  'home': (_) => const SizedBox(),
                  'orders': (_) => recipe.OrdersOutlet(fetcher: fetch),
                }, onNotFound: (_) => 'home');
              },
            ),
          ),
        ),
      ),
    );
    String address() => '${app.router.path.full}';
    CollectionController<recipe.Order> list() => tester
        .widget<Collection<recipe.Order>>(find.byType(Collection<recipe.Order>))
        .controller;

    // A link with a character of its own meaning in an address.
    app.go('/orders?q=a%3Fb%26c&sort=total');
    await tester.pumpAndSettle();
    expect(reads, hasLength(1));
    expect(reads.single.search, 'a?b&c');
    expect(reads.single.sortKey, 'total');

    await tester.tap(find.text('Total'));
    await tester.pumpAndSettle();
    expect(address(), '/orders?q=a%3Fb%26c&sort=-total');
    expect(reads, hasLength(2));

    list().setQuery(const CollectionQuery(sortKey: 'number', ascending: false));
    await tester.pumpAndSettle();
    expect(address(), '/orders');

    // Back, to an address this page wrote and one it did not.
    app.go('/orders?sort=-total');
    await tester.pumpAndSettle();
    expect(list().query.sortKey, 'total');
    expect(list().query.ascending, isFalse);

    app.go('/orders/42');
    await tester.pumpAndSettle();
    expect(find.widgetWithText(PageHeader, 'Order 42'), findsOneWidget);
    expect(address(), '/orders/42');
  });
}
