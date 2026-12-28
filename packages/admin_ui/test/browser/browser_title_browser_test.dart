@TestOn('browser')
library;

import 'dart:ui_web' as ui_web;

import 'package:admin_ui/admin_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

// The page that shows names the browser's tab, before the app's name. The
// name is given with a timer of the browser's own, after each pump. Run with
// `fvm flutter test --platform chrome test/browser`.

String get _tab => web.document.title;

/// Pumps [home] in an app named [app], and lets the browser's timers run.
Future<void> _pump(
  WidgetTester tester,
  Widget home, {
  String? app = 'My admin',
  Color? color,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      title: app,
      color: color,
      theme: buildAppTheme(irisTheme.tokens),
      home: Material(child: home),
    ),
  );
  await _settle(tester);
}

Future<void> _settle(WidgetTester tester) async {
  // Not `pumpAndSettle`: a loading title shimmers for ever.
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 20)),
  );
}

Widget _page(String? title, {String? browserTitle, bool loading = false}) =>
    PageScaffold(
      title: title,
      browserTitle: browserTitle,
      titleLoading: loading,
      body: const SizedBox(),
    );

void main() {
  setUpAll(() {
    // Flutter's test environment, but for its deaf ear to platform messages:
    // the app's name reaches the tab by one.
    ui_web.TestEnvironment.setUp(
      const ui_web.TestEnvironment(
        forceTestFonts: true,
        disableFontFallbacks: true,
        keepSemanticsDisabledOnUpdate: true,
        defaultToTestUrlStrategy: true,
      ),
    );
  });
  setUp(() => web.document.title = 'Before');

  testWidgets("a page's title names the tab, before the app's", (tester) async {
    await _pump(tester, _page('Orders'));
    expect(_tab, 'Orders · My admin');
    await _pump(tester, _page('Order 1042'));
    expect(_tab, 'Order 1042 · My admin');
  });

  testWidgets('a page can have another name there', (tester) async {
    await _pump(tester, _page('Good morning', browserTitle: 'Dashboard'));
    expect(_tab, 'Dashboard · My admin');
    await _pump(tester, _page('Good morning', browserTitle: ''));
    expect(_tab, 'My admin');
    await _pump(tester, _page(null, browserTitle: 'Order 1042'));
    expect(_tab, 'Order 1042 · My admin');
  });

  testWidgets("a page with no name yet leaves the app's", (tester) async {
    await _pump(tester, _page('Placeholder', loading: true));
    expect(_tab, 'My admin');
    await _pump(
      tester,
      _page('Placeholder', loading: true, browserTitle: 'Order 1042'),
    );
    expect(_tab, 'Order 1042 · My admin');
    await _pump(tester, _page(null));
    expect(_tab, 'My admin');
  });

  testWidgets("the app's name is not said twice", (tester) async {
    await _pump(tester, _page('My admin'));
    expect(_tab, 'My admin');
  });

  testWidgets('spaces do not make a name of ours look like another', (
    tester,
  ) async {
    await _pump(tester, _page('Order  1042 '), app: 'My  admin');
    expect(_tab, 'Order 1042 · My admin');
    await _pump(tester, _page('Order  1043 '), app: 'My  admin');
    expect(_tab, 'Order 1043 · My admin');
  });

  testWidgets("the app's name is left once no page has one", (tester) async {
    await _pump(tester, _page('Orders'));
    await _pump(tester, const Text('Signed out'));
    expect(_tab, 'My admin');
  });

  testWidgets('a route over the page, a pop-up too, names the tab while it is '
      'open', (tester) async {
    await _pump(tester, _page('Customers'));
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(
      DialogRoute<void>(
        context: navigator.context,
        builder: (_) => const Dialog(child: Text('A question')),
      ),
    );
    await _settle(tester);
    expect(_tab, 'Customers · My admin');
    navigator.pop();
    navigator.push(
      DialogRoute<void>(
        context: navigator.context,
        builder: (_) => const Dialog(
          child: BrowserTitle(title: 'Bea Castel', child: Text('A customer')),
        ),
      ),
    );
    await _settle(tester);
    expect(_tab, 'Bea Castel · My admin');
    navigator.pop();
    await _settle(tester);
    expect(_tab, 'Customers · My admin');
  });

  testWidgets('a page still loading over another does not take its name', (
    tester,
  ) async {
    await _pump(tester, _page('Orders'));
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => Material(child: _page('Order', loading: true)),
      ),
    );
    await _settle(tester);
    expect(_tab, 'My admin');
    navigator.pop();
    await _settle(tester);
    expect(_tab, 'Orders · My admin');
  });

  testWidgets('a record beside its list names the tab', (tester) async {
    Widget pages(Widget detail) => Row(
      children: [
        Expanded(child: _page('Orders')),
        Expanded(child: detail),
      ],
    );
    await _pump(tester, pages(const SizedBox()));
    expect(_tab, 'Orders · My admin');
    await _pump(tester, pages(_page('Order 1042')));
    expect(_tab, 'Order 1042 · My admin');
    await _pump(tester, pages(_page('Order 1042', loading: true)));
    expect(_tab, 'Orders · My admin');
  });

  testWidgets('of pages kept alive, the one in sight names the tab', (
    tester,
  ) async {
    Widget pages(int index) => IndexedStack(
      index: index,
      children: [_page('Orders'), _page('Customers')],
    );
    await _pump(tester, pages(0));
    expect(_tab, 'Orders · My admin');
    await _pump(tester, pages(1));
    expect(_tab, 'Customers · My admin');
    await _pump(tester, pages(0));
    expect(_tab, 'Orders · My admin');
  });

  testWidgets("the app's own name can change", (tester) async {
    final page = _page('Orders');
    await _pump(tester, page);
    await _pump(tester, page, app: 'The shop');
    expect(_tab, 'Orders · The shop');
    // Flutter gives the tab the app's name again.
    await _pump(tester, page, app: 'The shop', color: Colors.red);
    expect(_tab, 'Orders · The shop');
  });

  testWidgets('an app with no name leaves the tab to its HTML page', (
    tester,
  ) async {
    await _pump(tester, _page('Orders'), app: null);
    expect(_tab, 'Before');
  });

  testWidgets("an app that names its tab itself keeps its names", (
    tester,
  ) async {
    await _pump(
      tester,
      Title(title: 'All orders', color: Colors.blue, child: _page('Orders')),
    );
    expect(_tab, 'All orders');
    await _pump(tester, _page('Customers'));
    web.document.title = 'All customers';
    await _settle(tester);
    expect(_tab, 'All customers');
    await _pump(tester, _page('Products'));
    expect(_tab, 'All customers');
  });
}
