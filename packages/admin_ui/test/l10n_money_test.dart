// Money in the app's locale: `AdminFormats.money` and `moneyMinor`. The
// widget under test at the end is the README's sample, `readme/money.dart`.

import 'package:admin_ui/admin_ui.dart';
import 'package:admin_ui/l10n/fr.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'readme/money.dart';

/// A no-break space, which most patterns put between amount and sign.
const _nb = ' ';

/// The narrow no-break space French groups thousands with.
const _nnb = ' ';

/// The right-to-left mark Arabic's pattern opens with.
const _rlm = '‏';

void main() {
  AdminFormats formats(String locale) => AdminFormats(locale);

  group('money', () {
    test("is written in the locale's pattern, in each of the kit's "
        'languages', () {
      final cases = <String, (String, String)>{
        'en': ('€84.50', '-€1,234.50'),
        'fr': ('84,50$_nb€', '-1${_nnb}234,50$_nb€'),
        'de': ('84,50$_nb€', '-1.234,50$_nb€'),
        'es': ('84,50$_nb€', '-1.234,50$_nb€'),
        'it': ('84,50$_nb€', '-1.234,50$_nb€'),
        'pt': ('€${_nb}84,50', '-€${_nb}1.234,50'),
        'nl': ('€${_nb}84,50', '€$_nb-1.234,50'),
        'pl': ('84,50$_nb€', '-1${_nb}234,50$_nb€'),
        'tr': ('€84,50', '-€1.234,50'),
        'ja': ('€84.50', '-€1,234.50'),
        'ko': ('€84.50', '-€1,234.50'),
        'zh': ('€84.50', '-€1,234.50'),
        'ar': ('${_rlm}84.50$_nb€', '$_rlm-1,234.50$_nb€'),
      };
      for (final MapEntry(key: locale, value: (amount, owed))
          in cases.entries) {
        expect(formats(locale).money(84.5, 'EUR'), amount, reason: locale);
        expect(formats(locale).money(-1234.5, 'EUR'), owed, reason: locale);
      }
    });

    test('is written in a locale the kit has no strings for', () {
      expect(formats('sv').money(1234.5, 'EUR'), '1${_nb}234,50$_nb€');
      expect(formats('de_CH').money(1234.5, 'EUR'), "€${_nb}1'234.50");
    });

    test("has the currency's decimals, whatever the amount's", () {
      final en = formats('en');
      expect(en.money(84, 'EUR'), '€84.00');
      expect(en.money(84.567, 'EUR'), '€84.57');
      expect(en.money(1200, 'JPY'), '¥1,200');
      expect(en.money(1200.4, 'JPY'), '¥1,200');
      expect(en.money(1.5, 'KWD', symbol: 'KWD'), 'KWD1.500');
      expect(formats('fr').money(1200, 'JPY'), '1${_nnb}200$_nb¥');
    });

    test("is signed with the currency's short sign, or its code where it "
        'has none', () {
      final en = formats('en');
      expect(en.money(5, 'GBP'), '£5.00');
      expect(en.money(5, 'USD'), r'$5.00');
      expect(en.money(5, 'CAD'), r'$5.00', reason: 'the dollars share one');
      expect(en.money(5, 'CHF'), 'CHF5.00');
      expect(en.money(5, 'XYZ'), 'XYZ5.00', reason: 'a code intl has not');
    });

    test('is signed with the symbol it is given', () {
      expect(formats('en').money(5, 'CAD', symbol: r'CA$'), r'CA$5.00');
      expect(formats('en').money(5, 'EUR', symbol: 'EUR'), 'EUR5.00');
      expect(formats('fr').money(5, 'CAD', symbol: r'$CA'), '5,00$_nb\$CA');
    });

    test('reads a code in either case', () {
      expect(formats('en').money(5, 'eur'), '€5.00');
      expect(formats('en').money(1200, 'jpy'), '¥1,200');
      expect(formats('en').moneyMinor(1200, 'jpy'), '¥1,200');
    });

    test('keeps one currency apart from the next, and one sign', () {
      // The formats are kept: the second call of each must not answer with
      // the first's.
      final en = formats('en');
      expect(en.money(5, 'EUR'), '€5.00');
      expect(en.money(5, 'JPY'), '¥5');
      expect(en.money(5, 'EUR', symbol: '¤'), '¤5.00');
      expect(en.money(5, 'JPY', symbol: '¤'), '¤5');
      expect(en.money(5, 'EUR', symbol: 'EUR'), 'EUR5.00');
      expect(en.money(5, 'EUR'), '€5.00');
      for (var i = 0; i < 100; i++) {
        expect(en.money(5, 'EUR', symbol: 'S$i'), 'S${i}5.00');
      }
      expect(en.money(5, 'EUR'), '€5.00');
    });
  });

  group('moneyMinor', () {
    test("divides by the currency's smallest unit", () {
      final en = formats('en');
      expect(en.moneyMinor(8450, 'EUR'), '€84.50');
      expect(en.moneyMinor(1200, 'JPY'), '¥1,200');
      expect(en.moneyMinor(1500, 'KWD', symbol: 'KWD'), 'KWD1.500');
      expect(en.moneyMinor(8450, 'XYZ'), 'XYZ84.50');
      expect(en.moneyMinor(-5, 'EUR'), '-€0.05');
      expect(en.moneyMinor(0, 'EUR'), '€0.00');
      expect(formats('fr').moneyMinor(8450, 'EUR'), '84,50$_nb€');
    });

    test('takes the symbol it is given', () {
      expect(
        formats('en').moneyMinor(8450, 'CAD', symbol: r'CA$'),
        r'CA$84.50',
      );
    });

    test('writes every count of cents exactly', () {
      final en = formats('en');
      for (var cents = 0; cents < 200000; cents++) {
        final whole = en.integer(cents ~/ 100);
        final rest = (cents % 100).toString().padLeft(2, '0');
        expect(en.moneyMinor(cents, 'EUR'), '€$whole.$rest');
      }
      expect(en.moneyMinor(123456789012345, 'EUR'), '€1,234,567,890,123.45');
    });
  });

  group('compact money', () {
    test('abbreviates to three significant digits', () {
      final en = formats('en');
      expect(en.money(1250, 'EUR', compact: true), '€1.25K');
      expect(en.money(1200, 'EUR', compact: true), '€1.2K');
      expect(en.money(3400000, 'EUR', compact: true), '€3.4M');
      expect(en.money(-1500, 'EUR', compact: true), '-€1.5K');
      expect(en.money(12345, 'JPY', compact: true), '¥12.3K');
      expect(
        formats('fr').money(1250, 'EUR', compact: true),
        '1,25${_nb}k$_nb€',
      );
    });

    test('writes a whole amount with no decimals', () {
      final en = formats('en');
      expect(formats('de').money(1000, 'EUR', compact: true), '1000$_nb€');
      expect(formats('de').money(-12345, 'EUR', compact: true), '-12345$_nb€');
      expect(en.money(0, 'EUR', compact: true), '€0');
      expect(en.money(5, 'EUR', compact: true), '€5');
      expect(en.money(500, 'EUR', compact: true), '€500');
      expect(en.money(500.0, 'EUR', compact: true), '€500');
      expect(en.money(-500, 'EUR', compact: true), '-€500');
      expect(formats('fr').money(500, 'EUR', compact: true), '500$_nb€');
    });

    test('keeps the cents of an amount under a thousand that has some', () {
      final en = formats('en');
      expect(en.money(0.5, 'EUR', compact: true), '€0.50');
      expect(en.money(84.5, 'EUR', compact: true), '€84.50');
    });

    test('takes a symbol, and an amount in its smallest unit', () {
      final en = formats('en');
      expect(en.money(1250, 'CAD', symbol: r'CA$', compact: true), r'CA$1.25K');
      expect(en.moneyMinor(125000, 'EUR', compact: true), '€1.25K');
      expect(en.moneyMinor(50000, 'EUR', compact: true), '€500');
      expect(en.moneyMinor(1250, 'JPY', compact: true), '¥1.25K');
    });
  });

  group("the README's total", () {
    Widget app(Locale locale, {required int total, String currency = 'EUR'}) =>
        MaterialApp(
          theme: buildAppTheme(defaultTokens),
          locale: locale,
          localizationsDelegates: const AdminLanguages([adminEn, adminFr])
              .delegates,
          supportedLocales: const [Locale('en'), Locale('fr')],
          home: OrderTotal(total: total, currency: currency),
        );

    testWidgets("is in the reader's pattern", (tester) async {
      await tester.pumpWidget(app(const Locale('en'), total: 8450));
      expect(find.text('€84.50'), findsOneWidget);

      await tester.pumpWidget(app(const Locale('fr'), total: 8450));
      await tester.pump();
      expect(find.text('84,50$_nb€'), findsOneWidget);
    });

    testWidgets("has the currency's decimals", (tester) async {
      await tester.pumpWidget(
        app(const Locale('fr'), total: 1200, currency: 'JPY'),
      );
      expect(find.text('1${_nnb}200$_nb¥'), findsOneWidget);
    });
  });

  test("the README's table says what each format writes", () {
    final en = formats('en');
    final fr = AdminFormats('fr', messages: const AdminLocalizationsFr());
    final rows = <(String Function(AdminFormats), String, String)>[
      ((f) => f.decimal(1234.5), '1,234.5', '1${_nnb}234,5'),
      ((f) => f.compact(1250), '1.25K', '1,25${_nb}k'),
      ((f) => f.percent(0.42), '42%', '42$_nb%'),
      ((f) => f.bytes(757760), '758 kB', '758${_nb}ko'),
      ((f) => f.money(84.5, 'EUR'), '€84.50', '84,50$_nb€'),
      ((f) => f.moneyMinor(8450, 'EUR'), '€84.50', '84,50$_nb€'),
      ((f) => f.money(1200, 'JPY'), '¥1,200', '1${_nnb}200$_nb¥'),
      (
        (f) => f.money(1250, 'EUR', compact: true),
        '€1.25K',
        '1,25${_nb}k$_nb€',
      ),
    ];
    for (final (write, english, french) in rows) {
      expect(write(en), english);
      expect(write(fr), french);
    }
  });
}
