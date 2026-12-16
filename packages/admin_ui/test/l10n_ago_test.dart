// How long ago, in the app's locale: `AdminFormats.ago`. The widget under
// test at the end is the README's sample, `readme/ago.dart`.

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
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'readme/ago.dart';

/// The no-break space most languages keep a unit with its number by.
const _nb = '\u00A0';

/// The languages the kit has strings in.
const _kit = AdminLanguages([
  adminEn, adminFr, adminDe, adminEs, adminIt, adminPt, adminNl, //
  adminPl, adminTr, adminJa, adminKo, adminZh, adminAr,
]);

/// The moment every age here is counted from.
final _now = DateTime(2026, 3, 25, 12);

/// [child] in an app shown in [locale].
Widget _app(String locale, Widget child, {AdminLanguages languages = _kit}) =>
    MaterialApp(
      theme: buildAppTheme(defaultTokens),
      locale: Locale(locale),
      supportedLocales: languages.locales,
      localizationsDelegates: languages.delegates,
      home: Scaffold(body: Center(child: child)),
    );

/// What an app shown in [locale] writes for something [gap] before [_now].
Future<String> _written(
  WidgetTester tester,
  String locale,
  Duration gap, {
  AdminLanguages languages = _kit,
}) async {
  late String text;
  await tester.pumpWidget(
    _app(
      locale,
      languages: languages,
      Builder(
        key: UniqueKey(),
        builder: (context) {
          text = context.adminFormats.ago(_now.subtract(gap), now: _now);
          return const SizedBox();
        },
      ),
    ),
  );
  await tester.pump();
  return text;
}

/// English, with units of the app's own.
class const _Terse() extends AdminLocalizationsEn {
  @override
  String ago(int count, String amount, int unit) =>
      '$amount${const ['m', 'h', 'd'][unit]}';
}

void main() {
  final english = AdminFormats('en');
  String ago(Duration gap) => english.ago(_now.subtract(gap), now: _now);

  group('ago', () {
    test('counts minutes under an hour', () {
      expect(ago(const Duration(minutes: 1)), '1 min');
      expect(ago(const Duration(minutes: 5)), '5 min');
      expect(ago(const Duration(minutes: 59, seconds: 59)), '59 min');
    });

    test('counts hours under a day', () {
      expect(ago(const Duration(minutes: 60)), '1 h');
      expect(ago(const Duration(hours: 3)), '3 h');
      expect(ago(const Duration(hours: 23, minutes: 59)), '23 h');
    });

    test('counts days under a week', () {
      expect(ago(const Duration(hours: 24)), '1 d');
      expect(ago(const Duration(days: 2)), '2 d');
      expect(ago(const Duration(days: 6, hours: 23)), '6 d');
    });

    test('writes the date from a week on', () {
      expect(ago(const Duration(days: 7)), 'Mar 18, 2026');
      expect(ago(const Duration(days: 21)), 'Mar 4, 2026');
      expect(ago(const Duration(days: 365)), 'Mar 25, 2025');
    });

    test('counts whole units, the rest left out', () {
      expect(ago(const Duration(minutes: 5, seconds: 59)), '5 min');
      expect(ago(const Duration(hours: 3, minutes: 59)), '3 h');
      expect(ago(const Duration(days: 2, hours: 23)), '2 d');
    });

    test('writes less than a minute as one', () {
      expect(ago(Duration.zero), '1 min');
      expect(ago(const Duration(seconds: 10)), '1 min');
      expect(ago(const Duration(seconds: 59)), '1 min');
    });

    test('writes a time ahead as a minute', () {
      expect(ago(const Duration(minutes: -5)), '1 min');
      expect(ago(const Duration(days: -3)), '1 min');
    });

    test('counts from the clock when it is given no moment', () {
      final clock = DateTime.now();
      expect(english.ago(clock.subtract(const Duration(minutes: 5))), '5 min');
      expect(english.ago(clock.subtract(const Duration(hours: 3))), '3 h');
      expect(english.ago(clock.subtract(const Duration(days: 2))), '2 d');
    });

    test('counts between two moments, whatever zone each is written in', () {
      final then = DateTime.utc(2026, 3, 25, 9);
      final later = then.add(const Duration(hours: 3));
      expect(english.ago(then, now: later.toLocal()), '3 h');
      expect(english.ago(then.toLocal(), now: later), '3 h');
    });

    test("writes the date as the moment's own day, not the reader's", () {
      final now = DateTime.utc(2026, 3, 25, 12);
      expect(
        english.ago(DateTime.utc(2026, 3, 4, 0, 30), now: now),
        'Mar 4, 2026',
      );
      expect(
        english.ago(DateTime.utc(2026, 3, 4, 23, 30), now: now),
        'Mar 4, 2026',
      );
    });
  });

  group('the units', () {
    test("are each of the kit's languages' own", () {
      const gaps = [
        Duration(minutes: 5),
        Duration(hours: 3),
        Duration(days: 1),
        Duration(days: 2),
        Duration(days: 5),
      ];
      final cases = <String, (AdminLocalizations, List<String>)>{
        'en': (
          const AdminLocalizationsEn(),
          ['5 min', '3 h', '1 d', '2 d', '5 d'],
        ),
        'fr': (
          const AdminLocalizationsFr(),
          ['5${_nb}min', '3${_nb}h', '1${_nb}j', '2${_nb}j', '5${_nb}j'],
        ),
        'de': (
          const AdminLocalizationsDe(),
          [
            '5${_nb}Min.',
            '3${_nb}Std.',
            '1${_nb}Tg.',
            '2${_nb}Tg.',
            '5${_nb}Tg.',
          ],
        ),
        'es': (
          const AdminLocalizationsEs(),
          ['5${_nb}min', '3${_nb}h', '1${_nb}d', '2${_nb}d', '5${_nb}d'],
        ),
        'it': (
          const AdminLocalizationsIt(),
          ['5${_nb}min', '3${_nb}h', '1${_nb}g', '2${_nb}gg', '5${_nb}gg'],
        ),
        'pt': (
          const AdminLocalizationsPt(),
          ['5 min', '3 h', '1 dia', '2 dias', '5 dias'],
        ),
        'nl': (
          const AdminLocalizationsNl(),
          [
            '5${_nb}min',
            '3${_nb}uur',
            '1${_nb}dag',
            '2${_nb}dagen',
            '5${_nb}dagen',
          ],
        ),
        'pl': (
          const AdminLocalizationsPl(),
          [
            '5${_nb}min',
            '3${_nb}godz.',
            '1${_nb}dzień',
            '2${_nb}dni',
            '5${_nb}dni',
          ],
        ),
        'tr': (
          const AdminLocalizationsTr(),
          ['5 dk.', '3 sa.', '1 gün', '2 gün', '5 gün'],
        ),
        'ja': (const AdminLocalizationsJa(), ['5分', '3時間', '1日', '2日', '5日']),
        'ko': (const AdminLocalizationsKo(), ['5분', '3시간', '1일', '2일', '5일']),
        'zh': (const AdminLocalizationsZh(), ['5分钟', '3小时', '1天', '2天', '5天']),
        'ar': (
          const AdminLocalizationsAr(),
          ['5 د', '3 س', '1 ي', '2 ي', '5 ي'],
        ),
      };
      expect(cases.keys, [for (final language in _kit.locales) '$language']);
      for (final MapEntry(key: locale, value: (messages, written))
          in cases.entries) {
        final formats = AdminFormats(locale, messages: messages);
        expect(
          [for (final gap in gaps) formats.ago(_now.subtract(gap), now: _now)],
          written,
          reason: locale,
        );
      }
    });

    test('are English in a locale the kit has no strings for', () {
      final swedish = AdminFormats('sv');
      expect(
        swedish.ago(_now.subtract(const Duration(hours: 3)), now: _now),
        '3 h',
      );
    });

    test("follow a count in the digits the app's locale writes", () {
      final egypt = AdminFormats(
        'ar_EG',
        messages: const AdminLocalizationsAr(),
      );
      expect(egypt.integer(45), '٤٥');
      expect(
        egypt.ago(_now.subtract(const Duration(minutes: 45)), now: _now),
        '٤٥ د',
      );
      expect(
        egypt.ago(_now.subtract(const Duration(hours: 3)), now: _now),
        '٣ س',
      );
      expect(
        egypt.ago(_now.subtract(const Duration(days: 2)), now: _now),
        '٢ ي',
      );
    });
  });

  group('in an app', () {
    testWidgets("the units are the app's language's", (tester) async {
      expect(await _written(tester, 'en', const Duration(days: 2)), '2 d');
      expect(await _written(tester, 'fr', const Duration(days: 2)), '2${_nb}j');
      expect(await _written(tester, 'ja', const Duration(hours: 3)), '3時間');
      expect(await _written(tester, 'ar', const Duration(minutes: 5)), '5 د');
    });

    testWidgets("the date is the app's language's", (tester) async {
      const gap = Duration(days: 21);
      expect(await _written(tester, 'en', gap), 'Mar 4, 2026');
      expect(await _written(tester, 'fr', gap), '4 mars 2026');
      expect(await _written(tester, 'de', gap), '4. März 2026');
    });

    testWidgets('the date has the digits the numbers have', (tester) async {
      const gap = Duration(days: 21);
      // The first app in Arabic loads the language's date data, whose
      // digits are the numbers' own.
      expect(await _written(tester, 'ar', gap), contains('2026'));

      // Date data with digits of its own, as Material's delegates load for
      // Arabic: a bare date is written in them, and an age's is not.
      final dates = DateFormat.yMMMd('ar').dateSymbols;
      final zero = dates.ZERODIGIT;
      dates.ZERODIGIT = '٠';
      try {
        expect(DateFormat.yMMMd('ar').format(_now), contains('٢٠٢٦'));
        expect(await _written(tester, 'ar', gap), contains('2026'));
      } finally {
        dates.ZERODIGIT = zero;
      }
    });

    testWidgets("an override of the kit's strings words the units", (
      tester,
    ) async {
      final languages = AdminLanguages([
        adminEn.copyWith(strings: const _Terse()),
      ]);
      expect(
        await _written(
          tester,
          'en',
          const Duration(minutes: 5),
          languages: languages,
        ),
        '5m',
      );
      expect(
        await _written(
          tester,
          'en',
          const Duration(days: 2),
          languages: languages,
        ),
        '2d',
      );
    });
  });

  group("the README's age", () {
    Widget age(String locale, Duration gap) =>
        _app(locale, OrderAge(placedAt: _now.subtract(gap), now: _now));

    testWidgets("is in the reader's language", (tester) async {
      await tester.pumpWidget(age('en', const Duration(days: 2)));
      expect(find.text('2 d'), findsOneWidget);

      await tester.pumpWidget(age('fr', const Duration(days: 2)));
      await tester.pump();
      expect(find.text('2${_nb}j'), findsOneWidget);
    });

    testWidgets('counts from the moment it is given', (tester) async {
      await tester.pumpWidget(
        _app(
          'en',
          OrderAge(
            placedAt: DateTime(2020, 5, 1, 9),
            now: DateTime(2020, 5, 1, 12),
          ),
        ),
      );
      expect(find.text('3 h'), findsOneWidget);
    });
  });

  testWidgets("the README's table says what ago writes", (tester) async {
    const rows = <(Duration, String, String)>[
      (Duration(minutes: 5), '5 min', '5${_nb}min'),
      (Duration(hours: 3), '3 h', '3${_nb}h'),
      (Duration(days: 2), '2 d', '2${_nb}j'),
      (Duration(days: 21), 'Mar 4, 2026', '4 mars 2026'),
    ];
    for (final (gap, english, french) in rows) {
      expect(await _written(tester, 'en', gap), english);
      expect(await _written(tester, 'fr', gap), french);
    }
  });
}
