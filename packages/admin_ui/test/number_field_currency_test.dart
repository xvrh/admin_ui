// A number field that holds money is told the currency: it draws the sign
// `AdminFormats.money` writes on the side of the number the app's locale
// has it, and takes the currency's decimals. The widget under test at the
// end is the README's sample, `readme/money_field.dart`.

import 'package:admin_ui/admin_ui.dart';
import 'package:admin_ui/l10n/ar.dart';
import 'package:admin_ui/l10n/de.dart';
import 'package:admin_ui/l10n/es.dart';
import 'package:admin_ui/l10n/fr.dart';
import 'package:admin_ui/l10n/it.dart';
import 'package:admin_ui/l10n/ja.dart';
import 'package:admin_ui/l10n/ko.dart';
import 'package:admin_ui/l10n/nl.dart';
import 'package:admin_ui/l10n/pl.dart';
import 'package:admin_ui/l10n/pt.dart';
import 'package:admin_ui/l10n/tr.dart';
import 'package:admin_ui/l10n/zh.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'readme/money_field.dart';

/// The languages the kit has strings in.
const _kit = AdminLanguages([
  adminEn, adminFr, adminDe, adminEs, adminIt, adminPt, adminNl, //
  adminPl, adminTr, adminJa, adminKo, adminZh, adminAr,
]);

final _bidiMarks = RegExp('[‎‏؜]');

/// [child] in an app shown in [locale].
Widget _app(String locale, Widget child) => MaterialApp(
  theme: buildAppTheme(irisTheme.tokens),
  locale: Locale(locale),
  supportedLocales: _kit.locales,
  localizationsDelegates: _kit.delegates,
  home: Scaffold(
    body: Center(child: SizedBox(width: 320, child: child)),
  ),
);

/// A bare number field that keeps its value as a form does, and records
/// what it reported.
class const _Amount({
  super.key,
  final num? initial,
  final String? currency,
  final int? decimals,
  final String? prefix,
  final String? unit,
  final num? min,
  final num? max,
  final NumberAppearance appearance = NumberAppearance.plain,
  final List<num?>? reported,
  final List<String?>? invalid,
}) extends StatefulWidget {
  @override
  State<_Amount> createState() => _AmountState();
}

class _AmountState extends State<_Amount> {
  late num? _value = widget.initial;

  @override
  Widget build(BuildContext context) => NumberBody(
    value: _value,
    currency: widget.currency,
    decimals: widget.decimals,
    prefix: widget.prefix,
    unit: widget.unit,
    min: widget.min,
    max: widget.max,
    appearance: widget.appearance,
    onInvalid: widget.invalid?.add,
    onChanged: (v) {
      widget.reported?.add(v);
      setState(() => _value = v);
    },
  );
}

String _text(WidgetTester tester) =>
    tester.widget<TextField>(find.byType(TextField)).controller!.text;

/// Whether [sign] is drawn in the field, on the side its text starts from.
bool _leads(WidgetTester tester, String sign) {
  final field = tester.getRect(find.byType(TextField));
  final drawn = tester.getRect(find.text(sign));
  expect(field.contains(drawn.center), isTrue, reason: 'in the field');
  final rtl =
      Directionality.of(tester.element(find.byType(TextField))) ==
      TextDirection.rtl;
  return rtl
      ? drawn.center.dx > field.center.dx
      : drawn.center.dx < field.center.dx;
}

void main() {
  group('a field of a currency', () {
    testWidgets('draws the sign ahead of the number in English', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app('en', const _Amount(initial: 84.5, currency: 'EUR')),
      );
      expect(_leads(tester, '€'), isTrue);
      expect(_text(tester), '84.50');
    });

    testWidgets('draws the sign after the number in French', (tester) async {
      await tester.pumpWidget(
        _app('fr', const _Amount(initial: 84.5, currency: 'EUR')),
      );
      expect(_leads(tester, '€'), isFalse);
      expect(_text(tester), '84,50');
    });

    testWidgets('draws the sign after the number in Arabic, where the field '
        'starts on the right', (tester) async {
      await tester.pumpWidget(
        _app('ar', const _Amount(initial: 84.5, currency: 'EUR')),
      );
      final field = tester.getRect(find.byType(TextField));
      expect(_leads(tester, '€'), isFalse);
      expect(
        tester.getRect(find.text('€')).center.dx,
        lessThan(field.center.dx),
      );
    });

    testWidgets("draws the sign where money has it, in each of the kit's "
        'languages', (tester) async {
      for (final locale in _kit.locales) {
        final language = locale.languageCode;
        await tester.pumpWidget(
          _app(language, const _Amount(initial: 84.5, currency: 'EUR')),
        );
        await tester.pump();
        final written = AdminFormats(language)
            .money(84.5, 'EUR')
            .replaceAll(_bidiMarks, '');
        expect(
          _leads(tester, '€'),
          written.startsWith('€'),
          reason: '$language writes $written',
        );
      }
    });

    testWidgets("takes the currency's decimals", (tester) async {
      for (final (currency, shown) in const [
        ('EUR', '84.00'),
        ('JPY', '84'),
        ('KWD', '84.000'),
      ]) {
        await tester.pumpWidget(
          _app(
            'en',
            _Amount(key: Key(currency), initial: 84, currency: currency),
          ),
        );
        expect(_text(tester), shown, reason: currency);
      }
    });

    testWidgets('takes no decimal separator for a currency with none', (
      tester,
    ) async {
      final reported = <num?>[];
      await tester.pumpWidget(
        _app('en', _Amount(currency: 'JPY', reported: reported)),
      );
      await tester.enterText(find.byType(EditableText), '1200');
      await tester.enterText(find.byType(EditableText), '1200.5');
      expect(_text(tester), '1200');
      expect(reported, [1200]);
    });

    testWidgets('decimals given beside the currency are the ones shown', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app('en', const _Amount(initial: 1.25, currency: 'EUR', decimals: 4)),
      );
      expect(_text(tester), '1.2500');
      expect(_leads(tester, '€'), isTrue);
    });

    testWidgets('the sign is no part of the value', (tester) async {
      final reported = <num?>[];
      await tester.pumpWidget(
        _app('fr', _Amount(currency: 'EUR', reported: reported)),
      );
      await tester.enterText(find.byType(EditableText), '12,5');
      await tester.pump();
      expect(reported, [12.5]);
      expect(_text(tester), '12,5');
    });

    testWidgets('is read with its sign', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _app('fr', const _Amount(initial: 84.5, currency: 'EUR')),
      );
      expect(
        tester.getSemantics(find.byType(EditableText)).hint,
        contains('€'),
      );
      handle.dispose();
    });

    testWidgets('writes the sign money writes: a short one, or the code', (
      tester,
    ) async {
      for (final (currency, sign) in const [
        ('USD', r'$'),
        ('GBP', '£'),
        ('CHF', 'CHF'),
        ('eur', '€'),
      ]) {
        await tester.pumpWidget(
          _app(
            'en',
            _Amount(key: Key(currency), initial: 1, currency: currency),
          ),
        );
        expect(find.text(sign), findsOneWidget, reason: currency);
        expect(
          AdminFormats('en').money(1, currency),
          startsWith(sign),
          reason: currency,
        );
      }
    });

    testWidgets('stands in for a prefix and a unit, on either side', (
      tester,
    ) async {
      for (final language in ['en', 'fr']) {
        await tester.pumpWidget(
          _app(
            language,
            const _Amount(initial: 1, currency: 'EUR', prefix: '~', unit: 'kg'),
          ),
        );
        await tester.pump();
        expect(find.text('€'), findsOneWidget, reason: language);
        expect(find.text('~'), findsNothing, reason: language);
        expect(find.text('kg'), findsNothing, reason: language);
      }
    });

    testWidgets('with no currency, the prefix and the unit are drawn and '
        'there are no decimals', (tester) async {
      await tester.pumpWidget(
        _app('en', const _Amount(initial: 84, prefix: '~', unit: 'kg')),
      );
      expect(_leads(tester, '~'), isTrue);
      expect(_leads(tester, 'kg'), isFalse);
      expect(_text(tester), '84');
    });

    testWidgets('follows the app into another language', (tester) async {
      await tester.pumpWidget(
        _app('en', const _Amount(initial: 1234.5, currency: 'EUR')),
      );
      expect(_leads(tester, '€'), isTrue);
      expect(_text(tester), '1,234.50');

      await tester.pumpWidget(
        _app('de', const _Amount(initial: 1234.5, currency: 'EUR')),
      );
      await tester.pump();
      expect(_leads(tester, '€'), isFalse);
      expect(_text(tester), '1.234,50');
    });

    testWidgets('says a bound with the sign', (tester) async {
      final invalid = <String?>[];
      await tester.pumpWidget(
        _app(
          'en',
          _Amount(
            initial: 150,
            currency: 'EUR',
            min: 0,
            max: 100,
            invalid: invalid,
          ),
        ),
      );
      await tester.pump();
      expect(invalid.last, contains('€0.00'));
      expect(invalid.last, contains('€100.00'));

      invalid.clear();
      await tester.pumpWidget(
        _app(
          'fr',
          _Amount(
            key: const Key('fr'),
            initial: 150,
            currency: 'EUR',
            min: 0,
            max: 100,
            invalid: invalid,
          ),
        ),
      );
      await tester.pump();
      expect(invalid.last, contains('100,00 €'));
      expect(invalid.last, isNot(contains('€0')));
    });

    testWidgets("a slider's readout has the sign on its side", (tester) async {
      await tester.pumpWidget(
        _app(
          'en',
          const _Amount(
            initial: 50,
            currency: 'EUR',
            appearance: NumberAppearance.slider,
          ),
        ),
      );
      expect(find.text('€50.00'), findsOneWidget);

      await tester.pumpWidget(
        _app(
          'fr',
          const _Amount(
            initial: 50,
            currency: 'EUR',
            appearance: NumberAppearance.slider,
          ),
        ),
      );
      await tester.pump();
      expect(find.text('50,00 €'), findsOneWidget);
    });
  });

  group('a field given another currency', () {
    testWidgets('shows its number with the decimals of the new one', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app('en', const _Amount(initial: 84, currency: 'EUR')),
      );
      expect(_text(tester), '84.00');

      await tester.pumpWidget(
        _app('en', const _Amount(initial: 84, currency: 'JPY')),
      );
      expect(_text(tester), '84');
      expect(find.text('¥'), findsOneWidget);
      expect(find.text('€'), findsNothing);

      await tester.pumpWidget(
        _app('en', const _Amount(initial: 84, currency: 'KWD')),
      );
      expect(_text(tester), '84.000');
    });

    testWidgets('a digit typed after it adds to the number shown', (
      tester,
    ) async {
      final reported = <num?>[];
      await tester.pumpWidget(
        _app('en', _Amount(initial: 84, currency: 'EUR', reported: reported)),
      );
      await tester.pumpWidget(
        _app('en', _Amount(initial: 84, currency: 'JPY', reported: reported)),
      );
      await tester.enterText(find.byType(EditableText), '${_text(tester)}1');
      expect(reported, [841]);
    });

    testWidgets('keeps a number that is being typed as it is typed', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app('en', const _Amount(initial: 84, currency: 'EUR')),
      );
      await tester.enterText(find.byType(EditableText), '12.5');
      await tester.pumpWidget(
        _app('en', const _Amount(initial: 84, currency: 'JPY')),
      );
      expect(_text(tester), '12.5');
    });

    testWidgets('and so does one given other decimals', (tester) async {
      await tester.pumpWidget(
        _app('en', const _Amount(initial: 84, decimals: 2)),
      );
      expect(_text(tester), '84.00');
      await tester.pumpWidget(
        _app('en', const _Amount(initial: 84, decimals: 0)),
      );
      expect(_text(tester), '84');
    });
  });

  group('an amount pasted into the field', () {
    Future<List<num?>> paste(
      WidgetTester tester,
      String locale,
      String text, {
      String? currency,
      int? decimals,
      num? min,
    }) async {
      final reported = <num?>[];
      await tester.pumpWidget(
        _app(
          locale,
          _Amount(
            key: UniqueKey(),
            currency: currency,
            decimals: decimals,
            min: min,
            reported: reported,
          ),
        ),
      );
      await tester.enterText(find.byType(EditableText), text);
      await tester.pump();
      return reported;
    }

    testWidgets('is taken without its sign, as money writes it', (
      tester,
    ) async {
      for (final language in ['en', 'fr', 'de', 'nl', 'pt', 'ar']) {
        final formats = AdminFormats(language);
        final reported = await paste(
          tester,
          language,
          formats.money(1234.5, 'EUR'),
          currency: 'EUR',
        );
        expect(reported, [1234.5], reason: language);
        expect(
          _text(tester),
          formats.decimal(1234.5, fractionDigits: 2),
          reason: language,
        );
      }
    });

    testWidgets('with decimals is refused by a currency that has none', (
      tester,
    ) async {
      expect(await paste(tester, 'en', '1200.50', currency: 'JPY'), isEmpty);
      expect(_text(tester), isEmpty);
      expect(await paste(tester, 'fr', '1200,50', currency: 'JPY'), isEmpty);
      expect(_text(tester), isEmpty);
      expect(await paste(tester, 'en', '¥1,200', currency: 'JPY'), [1200]);
    });

    testWidgets('with decimals is refused by a whole-number field', (
      tester,
    ) async {
      expect(await paste(tester, 'en', '12.5'), isEmpty);
      expect(_text(tester), isEmpty);
      expect(await paste(tester, 'en', '12 kg'), [12]);
    });

    testWidgets('below zero is refused by a field that takes no minus', (
      tester,
    ) async {
      expect(await paste(tester, 'en', '-5', min: 0), isEmpty);
      expect(await paste(tester, 'en', '−5', min: 0), isEmpty);
      expect(_text(tester), isEmpty);
      expect(await paste(tester, 'en', '-5'), [-5]);
    });
  });

  group('the sign and its side', () {
    test("are money's, for each currency in each of the kit's languages", () {
      const decimals = {'EUR': 2, 'USD': 2, 'GBP': 2, 'JPY': 0, 'KWD': 3};
      for (final language in [
        for (final locale in _kit.locales) locale.languageCode,
        'sv',
        'de_CH',
        'he',
      ]) {
        final formats = AdminFormats(language);
        for (final MapEntry(key: currency, value: digits) in decimals.entries) {
          final field = formats.moneyField(currency);
          final written = formats.money(1, currency).replaceAll(_bidiMarks, '');
          final reason = '$currency in $language is $written';
          expect(written, contains(field.sign), reason: reason);
          expect(field.leads, written.startsWith(field.sign), reason: reason);
          expect(written.endsWith(field.sign), !field.leads, reason: reason);
          expect(field.decimals, digits, reason: reason);
        }
      }
    });

    test('a code intl does not know is its own sign, with two decimals', () {
      final field = AdminFormats('en').moneyField('xts');
      expect(field, (sign: 'XTS', leads: true, decimals: 2));
    });
  });

  group('a form', () {
    Future<LocalScope> pump(
      WidgetTester tester,
      String locale,
      Widget Function(LocalScope) build,
    ) async {
      final scope = LocalScope();
      addTearDown(scope.dispose);
      await tester.pumpWidget(_app(locale, build(scope)));
      return scope;
    }

    testWidgets("'s decimal field takes a currency", (tester) async {
      final scope = await pump(
        tester,
        'fr',
        (s) => DecimalField(s.decimal('n'), label: 'Amount', currency: 'EUR'),
      );
      expect(_leads(tester, '€'), isFalse);
      await tester.enterText(find.byType(EditableText), '12,5');
      await tester.pump();
      expect(scope.decimal('n').value, 12.5);
      expect(
        tester.widget<NumberBody>(find.byType(NumberBody)).decimals,
        isNull,
      );
    });

    testWidgets("'s optional decimal field takes a currency", (tester) async {
      final scope = await pump(
        tester,
        'en',
        (s) => OptionalDecimalField(
          s.decimalOrNull('n'),
          label: 'Amount',
          currency: 'JPY',
        ),
      );
      expect(_leads(tester, '¥'), isTrue);
      await tester.enterText(find.byType(EditableText), '1200');
      await tester.pump();
      expect(scope.decimalOrNull('n').value, 1200);
      expect(
        tester.widget<NumberBody>(find.byType(NumberBody)).decimals,
        isNull,
      );
    });

    testWidgets("'s decimal fields keep two decimals with no currency, and "
        'the ones they are given', (tester) async {
      await pump(
        tester,
        'en',
        (s) => Column(
          children: [
            DecimalField(s.decimal('a'), label: 'A'),
            OptionalDecimalField(s.decimalOrNull('b'), label: 'B'),
            DecimalField(s.decimal('c'), label: 'C', decimals: 1),
            DecimalField(
              s.decimal('d'),
              label: 'D',
              currency: 'EUR',
              decimals: 4,
            ),
          ],
        ),
      );
      expect(
        [
          for (final body in tester.widgetList<NumberBody>(
            find.byType(NumberBody),
          ))
            body.decimals,
        ],
        [2, 2, 1, 4],
      );
    });

    testWidgets('that is read-only keeps the sign', (tester) async {
      await pump(
        tester,
        'en',
        (s) => FieldStateScope(
          readOnly: true,
          child: DecimalField(s.decimal('n'), label: 'Amount', currency: 'EUR'),
        ),
      );
      expect(find.text('€'), findsOneWidget);
      expect(tester.widget<TextField>(find.byType(TextField)).readOnly, isTrue);
    });
  });

  group("the README's amount", () {
    testWidgets("has the sign on the reader's side, and the currency's "
        'decimals', (tester) async {
      final scope = LocalScope();
      addTearDown(scope.dispose);
      final amount = scope.decimal('amount')..set(84.5);

      await tester.pumpWidget(
        _app('en', RefundAmount(amount: amount, currency: 'EUR')),
      );
      expect(_leads(tester, '€'), isTrue);
      expect(_text(tester), '84.50');

      await tester.pumpWidget(
        _app('fr', RefundAmount(amount: amount, currency: 'EUR')),
      );
      await tester.pump();
      expect(_leads(tester, '€'), isFalse);
      expect(_text(tester), '84,50');
    });
  });
}
