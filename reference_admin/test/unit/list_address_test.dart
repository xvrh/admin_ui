import 'package:admin_ui/collection.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reference_admin/src/api/shop_api.dart';
import 'package:reference_admin/src/app.dart';
import 'package:reference_admin/src/fake/fake_shop_api.dart';
import 'package:reference_admin/src/keys/orders_keys.dart';
import 'package:reference_admin/src/routing/routes.dart';
import 'package:reference_admin/src/services.dart';

// What a list shows is in its page's address, from the browser's side: the
// address it is opened with, each one the app writes, and back.

/// The app as a browser holds it: the entries of its history.
class _Browser(final WidgetTester tester, final AppServices services) {
  final entries = <String>[];

  String get address => entries.last;

  /// Opens the app at [url], as a link or a reload does.
  static Future<_Browser> open(WidgetTester tester, String url) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final dispatcher = tester.binding.platformDispatcher
      ..defaultRouteNameTestValue = url;
    addTearDown(dispatcher.clearDefaultRouteNameTestValue);
    final services = AppServices.fake(
      latency: Latency.none,
      signInAs: Role.owner,
    );
    final browser = _Browser(tester, services)..entries.add(url);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.navigation,
      (call) async {
        if (call.method != 'routeInformationUpdated') return null;
        final arguments = call.arguments as Map;
        if (arguments['replace'] == true) browser.entries.removeLast();
        browser.entries.add(arguments['uri'] as String);
        return null;
      },
    );
    await tester.pumpWidget(ReferenceAdminApp(services: services));
    await browser.settle();
    // A test's first frame is drawn before the router has read the address,
    // which a browser's is not.
    browser.entries.removeRange(0, browser.entries.length - 1);
    return browser;
  }

  Future<void> settle() async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> back() async {
    entries.removeLast();
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      SystemChannels.navigation.name,
      SystemChannels.navigation.codec.encodeMethodCall(
        MethodCall('pushRouteInformation', {'location': address}),
      ),
      (_) {},
    );
    await settle();
  }

  CollectionController<T> list<T>() =>
      tester.widget<Collection<T>>(find.byType(Collection<T>)).controller;

  Future<void> close() async {
    await tester.pumpWidget(const SizedBox());
    services.dispose();
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.navigation,
      null,
    );
  }
}

void main() {
  testWidgets('a filtered list is one entry, and back finds it again', (
    tester,
  ) async {
    final browser = await _Browser.open(tester, '/orders');
    expect(browser.entries, ['/orders']);

    browser.list<Order>()
      ..setFilters([
        const OptionsFilter(OrderFields.status, {'paid', 'packed'}),
      ])
      ..sortBy(OrderFields.total, false);
    await browser.settle();
    const filtered =
        '/orders?saved=orders-all&status.in=paid~packed&sort=-total';
    expect(browser.entries, [filtered]);

    final numbers = [for (final o in browser.list<Order>().items) o.number];
    await tester.tap(find.byKey(OrdersKeys.row(numbers.first)));
    await browser.settle();
    expect(browser.entries, [filtered, '/orders/${numbers.first}']);
    expect(find.byType(Collection<Order>), findsNothing);

    await browser.back();
    expect(browser.entries, [filtered]);
    expect([for (final o in browser.list<Order>().items) o.number], numbers);
    await browser.close();
  });

  testWidgets('a link opens the list it was copied from', (tester) async {
    final browser = await _Browser.open(
      tester,
      '/orders?view=list&saved=orders-to-ship&q=a&page=2&size=10',
    );
    final list = browser.list<Order>();
    expect(list.searchController.text, 'a');
    expect(list.query.pageIndex, 1);
    expect(list.query.pageSize, 10);
    expect(list.query.filters.single, isA<BoolFilter>());
    expect(browser.services.fake!.calls.countOf(Endpoint.listOrders), 1);
    await browser.close();
  });

  testWidgets('a field the shop does not have opens the list without it', (
    tester,
  ) async {
    final browser = await _Browser.open(
      tester,
      '/orders?colour.in=red&sort=weight',
    );
    expect(browser.list<Order>().error, isNull);
    expect(browser.list<Order>().items, isNotEmpty);
    await browser.close();
  });

  testWidgets('the board keeps the list, and the sidebar starts it afresh', (
    tester,
  ) async {
    final browser = await _Browser.open(tester, '/orders?status.in=paid');
    await browser.services.router.go(
      Orders(
        view: OrdersView.board,
        list: (browser.services.router.route as Orders).list,
      ),
    );
    await browser.settle();
    expect(browser.address, '/orders?view=board&status.in=paid');
    await browser.back();
    expect(browser.list<Order>().query.filters, hasLength(1));

    await browser.services.router.go(const Orders());
    await browser.settle();
    expect(browser.address, '/orders');
    expect(browser.list<Order>().query.filters, isEmpty);
    await browser.close();
  });

  testWidgets("back closes a customer's sheet, over the same search", (
    tester,
  ) async {
    final browser = await _Browser.open(tester, '/customers?q=an');
    final customers = browser.list<Customer>().items;
    await tester.tap(find.byKey(OrdersKeys.customerRow(customers.first.id)));
    await browser.settle();
    expect(find.byKey(OrdersKeys.customerSheet), findsOneWidget);
    expect(browser.entries, [
      '/customers?q=an',
      '/customers?selected=${customers.first.id}&q=an',
    ]);

    await browser.back();
    expect(find.byKey(OrdersKeys.customerSheet), findsNothing);
    expect(browser.address, '/customers?q=an');
    expect(browser.list<Customer>().query.search, 'an');

    // Closed by hand, the address goes back to the list as well.
    await tester.tap(find.byKey(OrdersKeys.customerRow(customers[1].id)));
    await browser.settle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await browser.settle();
    expect(find.byKey(OrdersKeys.customerSheet), findsNothing);
    expect(browser.address, '/customers?q=an');
    await browser.close();
  });

  testWidgets('a list that changes under another page leaves its address', (
    tester,
  ) async {
    final browser = await _Browser.open(tester, '/orders');
    browser.list<Order>().clearSort();
    // In the same breath, before the change was written.
    await browser.services.router.go(const OrderDetail(1042));
    await browser.settle();
    expect(browser.services.router.route, const OrderDetail(1042));
    expect(browser.address, '/orders/1042');
    await browser.close();
  });
}
