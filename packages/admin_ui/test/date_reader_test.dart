import 'package:admin_ui/src/fields/ui/date_reader.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

final _now = DateTime(2026, 12, 22);

/// What [text] says to a field in [locale], as '2026-06-18 14:30'.
String? _read(String text, {String locale = 'en_US', bool timeOnly = false}) {
  final reading = DateReader(locale, now: _now).read(text, timeOnly: timeOnly);
  if (reading == null) return null;
  final (:day, :time) = (day: reading.day, time: reading.time);
  String two(int n) => '$n'.padLeft(2, '0');
  return [
    if (day != null) DateFormat('yyyy-MM-dd', 'en_US').format(day),
    if (time != null) '${two(time.hour)}:${two(time.minute)}',
  ].join(' ');
}

void main() {
  setUpAll(initializeDateFormatting);

  group('reads', () {
    for (final (locale, text, expected) in [
      // The locale's numeric order.
      ('en_US', '06/18/2026', '2026-06-18'),
      ('en_US', '6/8/2026', '2026-06-08'),
      ('en_US', '6-8-2026', '2026-06-08'),
      ('en_US', '6.8.2026', '2026-06-08'),
      ('en_GB', '6/8/2026', '2026-08-06'),
      ('fr', '6/8/2026', '2026-08-06'),
      ('de', '6. 8. 2026', '2026-08-06'),
      ('ko', '2026. 6. 8.', '2026-06-08'),
      ('ja', '2026/6/8', '2026-06-08'),
      ('ar', '6\u200F/8\u200F/2026', '2026-08-06'),
      ('ar', '٦/٨/٢٠٢٦', '2026-08-06'),
      ('fa', '۲۰۲۶/۶/۸', '2026-06-08'),
      ('ja', '２０２６／６／８', '2026-06-08'),
      ('ja', '２０２６年６月１８日', '2026-06-18'),
      ('en_US', '02/29/2028', '2028-02-29'),
      // Another order, where only one makes it a date.
      ('en_US', '18/06/2026', '2026-06-18'),
      ('fr', '06/18/2026', '2026-06-18'),
      ('ja', '06/18/2026', '2026-06-18'),
      ('ja', '18/06/2026', '2026-06-18'),
      ('ja', '06/06/2026', '2026-06-06'),
      // A year of two digits.
      ('en_US', '6/18/26', '2026-06-18'),
      ('en_US', '6/18/46', '2046-06-18'),
      ('en_US', '6/18/47', '1947-06-18'),
      ('en_US', '6/18/99', '1999-06-18'),
      ('fr', '18/06/26', '2026-06-18'),
      ('ja', '26/06/18', '2026-06-18'),
      ('nl', '26-06-18', '2018-06-26'),
      ('en_US', '18-Jun-26', '2026-06-18'),
      ("en_US", "Jun 18, '26", '2026-06-18'),
      // ISO's, and what programs print.
      ('fr', '2026-06-18', '2026-06-18'),
      ('en_US', '2026-6-8', '2026-06-08'),
      ('en_US', '2026/06/18', '2026-06-18'),
      ('en_US', '2026-06-18T14:30', '2026-06-18 14:30'),
      ('en_US', '2026-06-18 14:30:15.123456', '2026-06-18 14:30'),
      ('en_US', '20260618', '2026-06-18'),
      ('en_US', '06182026', '2026-06-18'),
      ('fr', '18062026', '2026-06-18'),
      ('en_US', '20261112', '2026-11-12'),
      ('fr', '20121110', '2012-11-10'),
      ('en_US', '20260618T143015', '2026-06-18 14:30'),
      ('en_US', '061820261430', '2026-06-18 14:30'),
      // The month spelled out.
      ('en_US', 'Jun 18, 2026', '2026-06-18'),
      ('en_US', 'JUNE 18 2026', '2026-06-18'),
      ('en_US', 'Sept. 1, 2026', '2026-09-01'),
      ('en_US', 'Sep. 1, 2026', '2026-09-01'),
      ('en_US', 'Thursday, June 18th, 2026', '2026-06-18'),
      ('en_US', '18th of June 2026', '2026-06-18'),
      ('en_US', '2026 Jun 18', '2026-06-18'),
      ('fr', 'jeudi 18 juin 2026', '2026-06-18'),
      ('fr', '1er juil. 2026', '2026-07-01'),
      ('fr', 'mar. 16 juin 2026', '2026-06-16'),
      ('fr', '16 Mar 2026', '2026-03-16'),
      ('de', 'Donnerstag, 18. Juni 2026', '2026-06-18'),
      ('de', '18. März 2026', '2026-03-18'),
      ('es', 'jueves, 18 de junio de 2026', '2026-06-18'),
      ('pt', '18 de jun. de 2026', '2026-06-18'),
      ('it', 'mar 17 mar 2026', '2026-03-17'),
      ('it', 'mar 16 giu 2026', '2026-06-16'),
      ('it', '17 mar 2026', '2026-03-17'),
      ('pl', '18 czerwca 2026', '2026-06-18'),
      ('pl', '18 czerwiec 2026', '2026-06-18'),
      ('tr', '18 Haziran 2026', '2026-06-18'),
      ('nl', 'do 18 mrt 2026', '2026-03-18'),
      ('ar', '18 يونيو 2026', '2026-06-18'),
      ('ar', 'الخميس، 18 مارس 2026', '2026-03-18'),
      ('ja', '2026年6月18日', '2026-06-18'),
      ('ja', '2026年6月18日木曜日', '2026-06-18'),
      ('ja', '2026年6月18日(木)', '2026-06-18'),
      ('zh', '2026年6月18日星期四', '2026-06-18'),
      ('ko', '2026년 6월 18일 목요일', '2026-06-18'),
      // With a time.
      ('en_US', '6/18/2026 2:30 PM', '2026-06-18 14:30'),
      ('en_US', '6/18/2026, 2:30\u202FPM', '2026-06-18 14:30'),
      ('en_US', 'June 18, 2026 at 2:30 p.m.', '2026-06-18 14:30'),
      ('en_US', '6/18/2026 12:05 AM', '2026-06-18 00:05'),
      ('en_US', '6/18/2026 12:05 PM', '2026-06-18 12:05'),
      ('en_US', '6/18/2026 2pm', '2026-06-18 14:00'),
      ('en_US', '14:30 6/18/2026', '2026-06-18 14:30'),
      ('fr', '18 juin 2026 à 14:30', '2026-06-18 14:30'),
      ('fr', '18 juin 2026 à 14h30', '2026-06-18 14:30'),
      ('de', '18. Juni 2026 um 14:30 Uhr', '2026-06-18 14:30'),
      ('it', '18 giugno 2026 alle ore 14:30', '2026-06-18 14:30'),
      ('es', '18/6/2026, 2:30 p. m.', '2026-06-18 14:30'),
      ('ar', '18 يونيو 2026، 2:30 م', '2026-06-18 14:30'),
      ('ko', '2026. 6. 18. 오후 2:30', '2026-06-18 14:30'),
      ('ja', '2026年6月18日 午後2:30', '2026-06-18 14:30'),
      ('zh', '2026年6月18日 下午2:30', '2026-06-18 14:30'),
      ('fi', '18.6.2026 14.30', '2026-06-18 14:30'),
      ('da', '18.06.2026 14.30', '2026-06-18 14:30'),
      // Around it.
      ('en_US', '  6/18/2026\t', '2026-06-18'),
    ]) {
      test('$locale "$text"', () {
        expect(_read(text, locale: locale), expected);
      });
    }

    test('a time alone', () {
      for (final (locale, text, expected) in [
        ('en_US', '14:30', '14:30'),
        ('en_US', '2:30 PM', '14:30'),
        ('en_US', '2:30am', '02:30'),
        ('en_US', '2 PM', '14:00'),
        ('en_US', '1430', '14:30'),
        ('en_US', '14:30:15', '14:30'),
        ('de', '14:30 Uhr', '14:30'),
        ('ko', '오후 2:30', '14:30'),
        ('da', '14.30', '14:30'),
        ('en_US', '6/18/2026 14:30', '2026-06-18 14:30'),
      ]) {
        expect(
          _read(text, locale: locale, timeOnly: true),
          expected,
          reason: '$locale $text',
        );
      }
    });
  });

  group('reads nothing in', () {
    for (final (locale, text) in [
      ('en_US', ''),
      ('en_US', 'tomorrow'),
      ('en_US', '+3d'),
      // No such day.
      ('en_US', '02/30/2026'),
      ('en_US', '02302026'),
      ('en_US', '2026-06-31'),
      ('en_US', 'Feb 29, 2026'),
      ('en_US', '13/13/2026'),
      ('en_US', '0/1/2026'),
      ('ja', '2026年2月30日'),
      // Not a whole one.
      ('en_US', 'Jun 18'),
      ('en_US', '6/18'),
      ('en_US', 'June 2026'),
      ('en_US', '2026'),
      ('en_US', '6/18/6'),
      ('en_US', '6/18/206'),
      // More than one, or another thing.
      ('en_US', 'Jun 18 – 20, 2026'),
      ('en_US', 'Jun 18 – Jul 20, 2026'),
      ('en_US', '6/18/2026 6/20/2026'),
      ('en_US', '6/18/2026\t6/20/2026'),
      ('en_US', '6/18/20266/20/2026'),
      ('en_US', '1,234.56'),
      ('en_US', r'$6.18.2026'),
      ('en_US', '555-123-4567'),
      ('en_US', '192.168.1.20'),
      ('en_US', '4242424242424242'),
      ('en_US', 'Due Jun 18, 2026'),
      ('ja', '令和10年6月18日'),
      // Either of two days: no order of the locale's says which.
      ('ja', '06/08/2026'),
      ('en_US', '18/06/26'),
      // A time that is none, or two.
      ('en_US', '6/18/2026 25:10'),
      ('en_US', '6/18/2026 14:75'),
      ('en_US', '6/18/2026 14:30 AM'),
      ('en_US', '6/18/2026 10:00-12:00'),
      ('en_US', '6/18/2026 10:00 – 12:00'),
    ]) {
      test('$locale "$text"', () {
        expect(_read(text, locale: locale), isNull);
      });
    }

    test('digits alone that are no time', () {
      expect(_read('2575', timeOnly: true), isNull);
      expect(_read('noon', timeOnly: true), isNull);
      expect(_read('14:30Z', timeOnly: true), isNull);
    });
  });

  group('a zone', () {
    DateReading read(String text) => DateReader('en_US', now: _now).read(text)!;

    test('is the same moment on another clock', () {
      for (final text in [
        '2026-06-18T23:30:00Z',
        '2026-06-18T23:30Z',
        '20260618T233000Z',
        '2026-06-19T01:30:00+02:00',
        '2026-06-19T01:30+02:00',
        '2026-06-18 18:30:00-05',
        '2026-06-19 01:30:00.000 +0200',
        'Thu, 18 Jun 2026 23:30:00 GMT',
        '2026-06-18 23:30:00 UTC',
      ]) {
        final utc = read(text).inZone(utc: true);
        expect(utc.day, DateTime(2026, 6, 18), reason: text);
        expect(utc.time, (hour: 23, minute: 30), reason: text);
        final here = DateTime.utc(2026, 6, 18, 23, 30).toLocal();
        final local = read(text).inZone(utc: false);
        expect(
          (local.day, local.time),
          (
            DateTime(here.year, here.month, here.day),
            (hour: here.hour, minute: here.minute),
          ),
          reason: text,
        );
      }
    });

    test('leaves the day the text writes', () {
      expect(read('2026-06-19T01:30:00+02:00').day, DateTime(2026, 6, 19));
    });

    test('none is any clock', () {
      final reading = read('2026-06-18 23:30').inZone(utc: true);
      expect(reading.day, DateTime(2026, 6, 18));
      expect(reading.time, (hour: 23, minute: 30));
    });
  });

  group('every language reads back', () {
    for (final locale in [
      'en_US', 'en_GB', 'fr', 'de', 'es', 'it', 'pt', 'nl', 'pl', 'tr', //
      'ar', 'ja', 'ko', 'zh', 'sv', 'da', 'fi', 'cs', 'nb', 'fr_CA', 'en_CA',
    ]) {
      test('$locale the dates it writes', () {
        for (var month = 1; month <= 12; month++) {
          for (final day in [1, 9, 12, 28]) {
            final date = DateTime(2026, month, day, 14, 5);
            final formats = {
              'yMd': DateFormat.yMd(locale),
              'yMMMd': DateFormat.yMMMd(locale),
              'yMMMMd': DateFormat.yMMMMd(locale),
              'yMMMMEEEEd': DateFormat.yMMMMEEEEd(locale),
              'yMMMEd': DateFormat.yMMMEd(locale),
            };
            for (final MapEntry(key: name, value: format) in formats.entries) {
              final text = format.format(date);
              final iso = DateFormat('yyyy-MM-dd', 'en_US').format(date);
              expect(_read(text, locale: locale), iso, reason: '$name "$text"');
              final timed = '$text ${DateFormat.jm(locale).format(date)}';
              expect(
                _read(timed, locale: locale),
                '$iso 14:05',
                reason: '$name "$timed"',
              );
            }
          }
        }
      });
    }
  });

  test('a year of two digits is near now', () {
    expect(recentYear(26, now: _now), 2026);
    expect(recentYear(46, now: _now), 2046);
    expect(recentYear(47, now: _now), 1947);
    expect(recentYear(0, now: _now), 2000);
    expect(recentYear(5, now: DateTime(2095)), 2105);
    expect(recentYear(30, now: DateTime(2095)), 2030);
  });

  group('an edit put in', () {
    TextEditingValue value(String text, [int? start, int? end]) =>
        TextEditingValue(
          text: text,
          selection: start == null
              ? const TextSelection.collapsed(offset: -1)
              : TextSelection(baseOffset: start, extentOffset: end ?? start),
        );

    for (final (name, before, after, text, typed) in [
      ('a key', value('06', 2), value('061', 3), '1', true),
      ('a key over a selection', value('06', 0, 2), value('1', 1), '1', true),
      ('a key in the middle', value('06', 1), value('016', 2), '1', true),
      ('a key, the selection unknown', value('06'), value('061'), '1', true),
      ('a deletion', value('06', 2), value('0', 1), '', true),
      ('a deleted selection', value('06', 0, 2), value('', 0), '', true),
      (
        'a paste over all',
        value('06/18/2026', 0, 10),
        value('6/18/2026', 9),
        '6/18/2026',
        false,
      ),
      ('a paste at the end', value('06', 2), value('0618', 4), '18', false),
      ('a new text', value('06'), value('2026-06-18'), '2026-06-18', false),
    ]) {
      test(name, () {
        expect(insertedBy(before, after), (text: text, typed: typed));
      });
    }
  });
}
