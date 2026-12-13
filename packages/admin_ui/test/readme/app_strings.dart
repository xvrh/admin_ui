// The samples under "An app's own strings" in README.md, verbatim below the
// imports. docs_barrels_readme_test.dart fails when they differ, and
// l10n_app_strings_test.dart runs them.

import 'package:admin_ui/admin_ui.dart';
import 'package:admin_ui/l10n/es.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// The languages the app ships the kit in.
const languages = AdminLanguages([adminEn, adminEs]);

/// The shop's own strings: a member per string, a class per language.
abstract class const ShopMessages(super.localeName) extends AdminMessages {
  /// Listed beside the kit's delegates.
  static const LocalizationsDelegate<ShopMessages> delegate =
      _ShopMessagesDelegate();

  /// The strings in the language [context] is shown in.
  static ShopMessages of(BuildContext context) =>
      Localizations.of<ShopMessages>(context, ShopMessages) ??
      const ShopMessagesEn();

  /// The strings for [locale], with no context.
  static ShopMessages lookup(Locale locale) => switch (locale.languageCode) {
    'es' => const ShopMessagesEs(),
    _ => const ShopMessagesEn(),
  };

  String get ordersTitle;

  String shippedTo(String customer);

  String ordersSelected(int count);

  String get skuTaken;
}

class ShopMessagesEn extends ShopMessages {
  const ShopMessagesEn() : super('en');

  @override
  String get ordersTitle => 'Orders';

  @override
  String shippedTo(String customer) => 'Shipped to $customer';

  @override
  String ordersSelected(int count) => plural(
    count,
    zero: 'No order selected',
    one: '1 order selected',
    other: '${number(count)} orders selected',
  );

  @override
  String get skuTaken => 'Another product has this SKU';
}

class ShopMessagesEs extends ShopMessages {
  const ShopMessagesEs() : super('es');

  @override
  String get ordersTitle => 'Pedidos';

  @override
  String shippedTo(String customer) => 'Enviado a $customer';

  @override
  String ordersSelected(int count) => plural(
    count,
    zero: 'Ningún pedido seleccionado',
    one: '1 pedido seleccionado',
    other: '${number(count)} pedidos seleccionados',
  );

  @override
  String get skuTaken => 'Otro producto tiene este SKU';
}

class const _ShopMessagesDelegate()
    extends LocalizationsDelegate<ShopMessages> {
  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<ShopMessages> load(Locale locale) =>
      SynchronousFuture(ShopMessages.lookup(locale));

  @override
  bool shouldReload(_ShopMessagesDelegate old) => false;
}

class const ShopApp({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => MaterialApp(
    theme: buildAppTheme(defaultTokens),
    localizationsDelegates: [...languages.delegates, ShopMessages.delegate],
    supportedLocales: languages.locales,
    home: const OrdersPage(),
  );
}

class const OrdersPage({super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final messages = ShopMessages.of(context);
    return Scaffold(
      body: Column(
        children: [
          Text(messages.ordersTitle),
          Text(messages.ordersSelected(3)),
        ],
      ),
    );
  }
}

/// The rules of a product's SKU, worded in the shop's own strings.
Iterable<ValidationRule> skuRules(
  Cell<String> sku,
  Future<bool> Function(String sku) isFree,
) => [
  FieldRules<String>(
    sku,
    validators: [Validators.required()],
    asyncValidators: [
      (sku, l10n) async =>
          await isFree(sku) ? null : ShopMessages.lookup(l10n.locale).skuTaken,
    ],
  ),
];
