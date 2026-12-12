// The app's prices are the kit's money: euros, kept in cents, written the
// way the page's language writes an amount. A shipping rate is in the
// shop's own currency.

import 'package:admin_ui/admin_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reference_admin/src/api/shop_api.dart';
import 'package:reference_admin/src/l10n/kit_overrides.dart';
import 'package:reference_admin/src/l10n/money.dart';
import 'package:reference_admin/src/l10n/ref_strings.dart';
import 'package:reference_admin/src/screens/setup/setup_screen.dart';

void main() {
  testWidgets("a price is euros, from cents, in the reader's pattern", (
    tester,
  ) async {
    const cases = {'en': '€84.50', 'fr': '84,50 €', 'ar': '‏84.50 €'};
    for (final MapEntry(key: language, value: expected) in cases.entries) {
      late String shown;
      await tester.pumpWidget(
        Localizations(
          locale: Locale(language),
          delegates: const [DefaultWidgetsLocalizations.delegate],
          child: Builder(
            builder: (context) {
              shown = formatMoney(context, 8450);
              return const SizedBox();
            },
          ),
        ),
      );
      expect(shown, expected, reason: language);
    }
  });

  testWidgets("the review writes a zone's rate in the shop's currency, in "
      "the reader's pattern", (tester) async {
    final shop = ShopSettings.blank.copyWith(
      name: 'Potting Shed',
      currency: 'GBP',
      shippingZones: const [
        ShippingZone(name: 'Home', countries: ['GB'], rateCents: 490),
      ],
    );
    const cases = {'en': '£4.90', 'fr': '4,90\u00A0£'};
    for (final MapEntry(key: language, value: expected) in cases.entries) {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(irisTheme.tokens),
          locale: Locale(language),
          supportedLocales: pottingShedKitLanguages.locales,
          localizationsDelegates: [
            RefStrings.delegate,
            ...pottingShedKitLanguages.delegates,
          ],
          home: Scaffold(
            body: SingleChildScrollView(child: ShopReview(shop: shop)),
          ),
        ),
      );
      await tester.pump();
      expect(find.textContaining(expected), findsOneWidget, reason: language);
    }
  });
}
