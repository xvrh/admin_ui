// The app's prices are the kit's money: euros, kept in cents, written the
// way the page's language writes an amount.

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reference_admin/src/l10n/money.dart';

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
}
