// An app's own strings beside the kit's: a class per language behind a
// delegate of the app's, listed after the kit's. The classes under test are
// the README's sample, `readme/app_strings.dart`.

import 'package:admin_ui/admin_ui.dart';
import 'package:admin_ui/l10n/de.dart';
import 'package:admin_ui/l10n/es.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'readme/app_strings.dart';

/// The sample's page in [locale], in an app that lists [languages] and, when
/// [listed], the app's delegate after the kit's.
Widget _app(
  Locale locale, {
  AdminLanguages languages = languages,
  bool listed = true,
}) => MaterialApp(
  theme: buildAppTheme(defaultTokens),
  locale: locale,
  localizationsDelegates: [
    ...languages.delegates,
    if (listed) ShopMessages.delegate,
  ],
  supportedLocales: languages.locales,
  home: const _Page(),
);

/// The sample's page, and one of the kit's strings under it.
class _Page extends StatelessWidget {
  const _Page();

  @override
  Widget build(BuildContext context) => Column(
    children: [
      const Expanded(child: OrdersPage()),
      Text(context.adminL10n.unsavedChanges),
    ],
  );
}

void main() {
  group("an app's own strings", () {
    testWidgets('are in the language the app is shown in, as the kit\'s are', (
      tester,
    ) async {
      await tester.pumpWidget(_app(const Locale('es')));

      expect(find.text('Pedidos'), findsOneWidget);
      expect(find.text('3 pedidos seleccionados'), findsOneWidget);
      expect(
        find.text(const AdminLocalizationsEs().unsavedChanges),
        findsOneWidget,
      );
      expect(find.text('Orders'), findsNothing);
    });

    testWidgets('are there on the first frame', (tester) async {
      // One frame, with nothing pumped after it.
      await tester.pumpWidget(_app(const Locale('en')));

      expect(find.text('Orders'), findsOneWidget);
      expect(find.text('3 orders selected'), findsOneWidget);
    });

    testWidgets('follow the app into another language', (tester) async {
      await tester.pumpWidget(_app(const Locale('en')));
      expect(find.text('Orders'), findsOneWidget);

      await tester.pumpWidget(_app(const Locale('es')));
      await tester.pump();

      expect(find.text('Pedidos'), findsOneWidget);
      expect(find.text('Orders'), findsNothing);
    });

    testWidgets('are English in a language the app has no class for, with '
        'nothing reported', (tester) async {
      const withGerman = AdminLanguages([adminEn, adminEs, adminDe]);

      await tester.pumpWidget(_app(const Locale('de'), languages: withGerman));

      expect(find.text('Orders'), findsOneWidget);
      expect(
        find.text(const AdminLocalizationsDe().unsavedChanges),
        findsOneWidget,
      );
      // A delegate that does not support the app's locale is reported.
      expect(tester.takeException(), isNull);
    });

    testWidgets('are English where the delegate is not listed', (tester) async {
      await tester.pumpWidget(_app(const Locale('es'), listed: false));

      expect(tester.takeException(), isNull);
      expect(find.text('Orders'), findsOneWidget);
      expect(find.text('3 orders selected'), findsOneWidget);
    });

    testWidgets('the sample app lists the delegate after the kit\'s', (
      tester,
    ) async {
      tester.platformDispatcher.localesTestValue = const [Locale('es', 'ES')];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);

      await tester.pumpWidget(const ShopApp());

      expect(find.text('Pedidos'), findsOneWidget);
      final context = tester.element(find.byType(OrdersPage));
      expect(context.adminL10n.localeName, 'es');
    });

    test('lookup takes a locale with a country, and needs no context', () {
      expect(
        ShopMessages.lookup(const Locale('es', 'MX')),
        isA<ShopMessagesEs>(),
      );
      expect(ShopMessages.lookup(const Locale('es')), isA<ShopMessagesEs>());
      expect(
        ShopMessages.lookup(const Locale('en', 'GB')),
        isA<ShopMessagesEn>(),
      );
      expect(ShopMessages.lookup(const Locale('fr')), isA<ShopMessagesEn>());
    });

    test('each class says which language it is written in', () {
      expect(const ShopMessagesEn().localeName, 'en');
      expect(const ShopMessagesEs().localeName, 'es');
    });

    test(
      'a count picks its form, and is printed in the language\'s digits',
      () {
        const en = ShopMessagesEn();
        expect(en.ordersSelected(0), 'No order selected');
        expect(en.ordersSelected(1), '1 order selected');
        expect(en.ordersSelected(2), '2 orders selected');
        expect(en.ordersSelected(12345), '12,345 orders selected');

        const es = ShopMessagesEs();
        expect(es.ordersSelected(0), 'Ningún pedido seleccionado');
        expect(es.ordersSelected(1), '1 pedido seleccionado');
        expect(es.ordersSelected(2), '2 pedidos seleccionados');
        expect(es.ordersSelected(12345), '12.345 pedidos seleccionados');
      },
    );

    test('a string places the value it is given', () {
      expect(const ShopMessagesEn().shippedTo('Ada'), 'Shipped to Ada');
      expect(const ShopMessagesEs().shippedTo('Ada'), 'Enviado a Ada');
    });
  });

  group("a validator's message in the app's own strings", () {
    late ValueFormController<String> form;

    setUp(() {
      form = ValueFormController<String>(
        read: (scope) => scope.text('sku').value,
        write: (scope, value) => scope.text('sku').set(value),
        rules: (scope) =>
            skuRules(scope.text('sku'), (sku) async => sku != 'PS-1001'),
      );
      addTearDown(form.dispose);
    });

    Widget app(Locale locale) => MaterialApp(
      theme: buildAppTheme(defaultTokens),
      locale: locale,
      localizationsDelegates: [...languages.delegates, ShopMessages.delegate],
      supportedLocales: languages.locales,
      home: Scaffold(
        body: ValueForm(controller: form, child: const SizedBox()),
      ),
    );

    Future<void> enter(WidgetTester tester, String sku) async {
      form.scope.text('sku').set(sku);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
    }

    testWidgets('is in the language the form is shown in', (tester) async {
      await tester.pumpWidget(app(const Locale('es')));
      await enter(tester, 'PS-1001');
      expect(form.errors, {'sku': 'Otro producto tiene este SKU'});

      await enter(tester, 'PS-2002');
      expect(form.errors, isEmpty);
    });

    testWidgets('follows the app into another language', (tester) async {
      await tester.pumpWidget(app(const Locale('es')));
      await enter(tester, 'PS-1001');
      expect(form.errors, {'sku': 'Otro producto tiene este SKU'});

      await tester.pumpWidget(app(const Locale('en')));
      await tester.pump();
      expect(form.errors, {'sku': 'Another product has this SKU'});
    });

    testWidgets('sits beside the kit\'s own, in the same language', (
      tester,
    ) async {
      await tester.pumpWidget(app(const Locale('es')));
      await enter(tester, 'PS-1001');
      await enter(tester, '');
      expect(form.errors, {
        'sku': const AdminLocalizationsEs().fields.valueRequired,
      });
    });

    test('the strings say the locale an app looks its own up by', () {
      expect(
        ShopMessages.lookup(const AdminLocalizationsEs().locale),
        isA<ShopMessagesEs>(),
      );
      expect(
        ShopMessages.lookup(const AdminLocalizationsEn().locale),
        isA<ShopMessagesEn>(),
      );
    });
  });
}
