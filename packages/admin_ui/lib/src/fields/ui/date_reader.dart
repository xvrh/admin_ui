import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart' show DateUtils;

import '../../l10n/date_locale.dart';

/// A part of a date.
@internal
enum DatePart {
  year(4),
  month(2),
  day(2);

  /// How many digits it is written in.
  final int width;

  const DatePart(this.width);
}

/// The order [locale]'s short date writes its parts in, and what it writes
/// between them: M/d/y in en_US, dd/MM/y in fr, y/M/d in ja. All three parts
/// are always there, and a locale with no date data is ISO's.
@internal
(List<DatePart>, String) dateLayoutOf(String? locale) {
  String pattern;
  try {
    pattern = DateFormat.yMd(locale).pattern ?? 'y/M/d';
  } catch (_) {
    pattern = 'y/M/d';
  }
  final order = <DatePart>[];
  for (final ch in pattern.split('')) {
    final p = switch (ch) {
      'y' => DatePart.year,
      'M' || 'L' => DatePart.month,
      'd' => DatePart.day,
      _ => null,
    };
    if (p != null && !order.contains(p)) order.add(p);
  }
  for (final p in DatePart.values) {
    if (!order.contains(p)) order.add(p);
  }
  // Bidi marks around the separators (Arabic's 'd‏/M‏/y') are not one.
  var sep = '/';
  for (final ch in pattern.split('')) {
    if (!RegExp('[a-zA-Z\u200E\u200F\u061C]').hasMatch(ch) &&
        ch.trim().isNotEmpty) {
      sep = ch;
      break;
    }
  }
  return (order, sep);
}

/// Whether the calendar has this day.
@internal
bool isRealDate(int year, int month, int day) =>
    year >= 1 &&
    year <= 9999 &&
    month >= 1 &&
    month <= 12 &&
    day >= 1 &&
    day <= DateUtils.getDaysInMonth(year, month);

/// The year [twoDigits] stand for: the one that ends in them from 79 years
/// ago to 20 years from now, as intl reads a 'yy'.
@internal
int recentYear(int twoDigits, {DateTime? now}) {
  final current = (now ?? DateTime.now()).year;
  final year = current - current % 100 + twoDigits;
  if (year > current + 20) return year - 100;
  if (year <= current - 80) return year + 100;
  return year;
}

/// [text] with the digits of any script intl writes dates in, and the
/// full-width ones an input method types, as ASCII ones, each in its place.
@internal
String asciiDigits(String text) => text.replaceAllMapped(_otherDigits, (match) {
  final unit = match[0]!.codeUnitAt(0);
  final zero = _zeros.lastWhere((z) => z <= unit);
  return String.fromCharCode(0x30 + unit - zero);
});

const _zeros = [0x660, 0x6F0, 0x966, 0x9E6, 0x1040, 0xFF10];

final _otherDigits = RegExp(
  '[${_zeros.map((z) => '${String.fromCharCode(z)}-'
      '${String.fromCharCode(z + 9)}').join()}]',
);

/// What one edit put into a field: the characters that went in, and whether
/// they are a key's (one, or none for a deletion) or came together, as a
/// paste's do.
@internal
({String text, bool typed}) insertedBy(
  TextEditingValue oldValue,
  TextEditingValue newValue,
) {
  final before = oldValue.text;
  final after = newValue.text;
  // What stands in place of the selection, when the rest is as it was:
  // '6/18' pasted over all of '06/18' is all of it, not one '0' fewer.
  String? replaced;
  final selection = oldValue.selection;
  if (selection.isValid) {
    final head = before.substring(0, selection.start);
    final tail = before.substring(selection.end);
    if (after.length >= head.length + tail.length &&
        after.startsWith(head) &&
        after.endsWith(tail)) {
      replaced = after.substring(head.length, after.length - tail.length);
      if (replaced.length <= 1) return (text: replaced, typed: true);
    }
  }
  var same = 0;
  while (same < before.length &&
      same < after.length &&
      before[same] == after[same]) {
    same++;
  }
  // One character more, wherever it went in, is a key too.
  if (after.length == before.length + 1 &&
      after.endsWith(before.substring(same))) {
    return (text: after[same], typed: true);
  }
  if (replaced != null) return (text: replaced, typed: false);
  final deleted =
      after.length < before.length && before.endsWith(after.substring(same));
  return deleted ? (text: '', typed: true) : (text: after, typed: false);
}

/// What a text says: a day, a time of day, or both.
@internal
class const DateReading._(this._date, this._time, this._offset) {
  final (int, int, int)? _date;
  final (int, int)? _time;

  /// How far ahead of UTC the time was written, or null when the text does
  /// not say.
  final Duration? _offset;

  /// The day the text writes, whatever its time and zone.
  DateTime? get day => switch (_date) {
    (final y, final m, final d) => DateTime(y, m, d),
    null => null,
  };

  /// The time of day the text writes.
  ({int hour, int minute})? get time => switch (_time) {
    (final h, final m) => (hour: h, minute: m),
    null => null,
  };

  /// This reading on the user's clock, or on UTC's: a time written in a
  /// zone, '2026-06-18T14:30:00Z', is the same moment there, which may be on
  /// another day. One that names no zone is as it was written.
  DateReading inZone({required bool utc}) {
    final (offset, date, time) = (_offset, _date, _time);
    if (offset == null || date == null || time == null) return this;
    final moment = DateTime.utc(
      date.$1,
      date.$2,
      date.$3,
      time.$1,
      time.$2,
    ).subtract(offset);
    final there = utc ? moment : moment.toLocal();
    return DateReading._(
      (there.year, there.month, there.day),
      (there.hour, there.minute),
      null,
    );
  }
}

/// Reads a date, a time or both out of a text from anywhere: another page, a
/// spreadsheet, a log.
///
/// It takes ISO's notation, the locale's numeric order with or without
/// leading zeros and with any of the usual separators, a date with its month
/// spelled out in the locale's language or in English, the year, month and
/// day signs of Chinese, Japanese and Korean, and eight digits with nothing
/// between them. A weekday, and the words a language puts between the parts,
/// may stand among them.
///
/// [read] is null for what says no date for certain, never a guess: a day the
/// calendar does not have, a date without its year, two dates, a word it
/// does not know. A numeric date out of the locale's order is taken only
/// where one order makes it a date: '18/06/2026' in en_US.
@internal
class DateReader {
  /// Reads as a field in [locale] does; [now] is what a year of two digits
  /// is near to.
  DateReader(String? locale, {this._now})
    : _order = dateLayoutOf(locale).$1,
      _own = _Words.of(dateLocaleOf(locale) ?? 'en_US');

  final DateTime? _now;
  final List<DatePart> _order;
  final _Words _own;

  static final _english = _Words.of('en_US');

  /// What [text] says, or null. With [timeOnly] digits alone are a time,
  /// '1430', where they would be a date.
  DateReading? read(String text, {bool timeOnly = false}) {
    var rest = asciiDigits(text)
        .replaceAll(_marks, '')
        .replaceAll(_spaces, ' ')
        .trim()
        .toLowerCase();
    if (rest.isEmpty) return null;

    if (timeOnly) {
      if (_fourDigits.firstMatch(rest) case final m?) {
        return _timed(null, int.parse(m[1]!), int.parse(m[2]!));
      }
    } else if (_run.firstMatch(rest) case final m?) {
      final date = _dateOfRun(m[1]!);
      if (date == null) return null;
      if (m[2] == null) return DateReading._(date, null, null);
      return _timed(
        date,
        int.parse(m[2]!),
        int.parse(m[3]!),
        offset: m[4] == null ? null : Duration.zero,
      );
    }

    // ISO's 'T' between a date and a time.
    final iso = _isoT.hasMatch(rest);
    if (iso) rest = rest.replaceFirst(_isoT, ' ');

    (int, int)? time;
    Duration? offset;
    final clock = _clockOf(rest);
    if (clock != null) {
      final read = _readClock(clock, iso: iso);
      if (read == null) return null;
      (time, offset) = read;
      // A space, so that a number on either side stays a number of its own.
      rest = rest.replaceRange(clock.start, clock.end, ' ');
      if (!_digit.hasMatch(rest)) {
        // A time alone. A zone moves one along with its day, and there is
        // none here to move.
        final alone =
            offset == null &&
            !_stray.hasMatch(rest) &&
            _word
                .allMatches(rest)
                .every((w) => _own.passes(w[0]!) || _english.passes(w[0]!));
        return alone ? DateReading._(null, time, null) : null;
      }
    }
    final date = _readDate(rest, _own) ?? _readDate(rest, _english);
    return date == null ? null : DateReading._(date, time, offset);
  }

  DateReading? _timed(
    (int, int, int)? date,
    int hour,
    int minute, {
    Duration? offset,
  }) => hour > 23 || minute > 59
      ? null
      : DateReading._(date, (hour, minute), offset);

  /// The date of eight digits with nothing between them. Two of them cannot
  /// be a month where the year starts, so there is one place for it.
  (int, int, int)? _dateOfRun(String digits) {
    int at(int from, int to) => int.parse(digits.substring(from, to));
    if (at(0, 2) > 12 && at(4, 6) <= 12) {
      final (y, m, d) = (at(0, 4), at(4, 6), at(6, 8));
      return isRealDate(y, m, d) ? (y, m, d) : null;
    }
    return _yearLast(at(4, 8), at(0, 2), at(2, 4));
  }

  /// The date of [year] and the two numbers written before it, in the
  /// locale's order of a day and a month, or in the only one that makes a
  /// date of them.
  (int, int, int)? _yearLast(int year, int first, int second) {
    final monthFirst = isRealDate(year, first, second)
        ? (year, first, second)
        : null;
    final dayFirst = isRealDate(year, second, first)
        ? (year, second, first)
        : null;
    if (monthFirst == null || dayFirst == null) return monthFirst ?? dayFirst;
    if (first == second) return dayFirst;
    // A locale that writes the year first has no order for the two after it.
    if (_order.first == DatePart.year) return null;
    return _order.indexOf(DatePart.month) < _order.indexOf(DatePart.day)
        ? monthFirst
        : dayFirst;
  }

  RegExpMatch? _clockOf(String text) =>
      _own.clock.firstMatch(text) ?? _english.clock.firstMatch(text);

  /// The time a match of [_Words.clock] writes and its zone, or null for one
  /// that is no time: '25:10'.
  ///
  /// What follows a time after a sign is a zone in [iso]'s notation and after
  /// seconds; in '10:00-12:00' it is another time.
  ((int, int), Duration?)? _readClock(RegExpMatch match, {required bool iso}) {
    var hour = int.parse((match.namedGroup('h') ?? match.namedGroup('h2'))!);
    final minute = int.parse(match.namedGroup('m') ?? '0');
    final second = int.parse(match.namedGroup('s') ?? '0');
    if (hour > 23 || minute > 59 || second > 59) return null;
    final period =
        (match.namedGroup('p') ??
                match.namedGroup('p1') ??
                match.namedGroup('p2'))
            ?.replaceAll(_dotsAndSpaces, '');
    if (period != null) {
      final afternoon =
          _own.isAfternoon(period) || _english.isAfternoon(period);
      if (hour > 12 && !afternoon) return null;
      if (hour <= 12) hour = hour % 12 + (afternoon ? 12 : 0);
    }
    Duration? offset;
    if (match.namedGroup('sign') case final sign?) {
      if (!iso && match.namedGroup('s') == null) return null;
      final ahead = Duration(
        hours: int.parse(match.namedGroup('oh')!),
        minutes: int.parse(match.namedGroup('om') ?? '0'),
      );
      if (ahead > const Duration(hours: 14)) return null;
      offset = sign == '+' ? ahead : -ahead;
    } else if (match.namedGroup('z') != null) {
      offset = Duration.zero;
    }
    return ((hour, minute), offset);
  }

  /// The date [text] writes, a month's name among [words], or null.
  (int, int, int)? _readDate(String text, _Words words) {
    if (_stray.hasMatch(text)) return null;
    if (_signs.firstMatch(text) case final m?) {
      // What is left may be a weekday.
      final rest = text.replaceRange(m.start, m.end, ' ');
      if (!_word.allMatches(rest).every((w) => words.passes(w[0]!)) ||
          rest.contains(_digit)) {
        return null;
      }
      return _checked(_yearOf(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
    }

    final numbers = [for (final m in _number.allMatches(text)) m[0]!];
    if (numbers.any((n) => n.length > 4 || n.length == 3)) return null;
    // A word that is a month and a weekday, 'mar' in Italian, is the weekday
    // when another names the month.
    final months = <int>{};
    final maybe = <int>{};
    for (final m in _word.allMatches(text)) {
      final word = m[0]!;
      final month = words.months[word];
      if (month != null) {
        (words.passes(word) ? maybe : months).add(month);
      } else if (!words.passes(word)) {
        return null;
      }
    }
    final named = months.isEmpty ? maybe : months;
    if (named.length > 1) return null;

    if (named.firstOrNull case final month?) {
      if (numbers.length != 2) return null;
      final yearAt = numbers.first.length == 4 ? 0 : 1;
      final year = numbers[yearAt];
      final day = numbers[1 - yearAt];
      if (day.length > 2 || year.length == 1) return null;
      return _checked(_yearOf(year), month, int.parse(day));
    }

    if (numbers.length != 3) return null;
    final [a, b, c] = numbers;
    if (b.length > 2) return null;
    if (a.length == 4) {
      return c.length > 2
          ? null
          : _checked(int.parse(a), int.parse(b), int.parse(c));
    }
    if (c.length == 4) {
      return _yearLast(int.parse(c), int.parse(a), int.parse(b));
    }
    // Three short numbers are in the locale's order or in none.
    int part(DatePart p) => int.parse(numbers[_order.indexOf(p)]);
    if (numbers[_order.indexOf(DatePart.year)].length != 2) return null;
    return _checked(
      recentYear(part(DatePart.year), now: _now),
      part(DatePart.month),
      part(DatePart.day),
    );
  }

  int _yearOf(String digits) => digits.length == 2
      ? recentYear(int.parse(digits), now: _now)
      : int.parse(digits);

  (int, int, int)? _checked(int year, int month, int day) =>
      isRealDate(year, month, day) ? (year, month, day) : null;

  static final _marks = RegExp(
    '[\u200B-\u200F\u061C\u202A-\u202E\u2066-\u2069]',
  );
  static final _spaces = RegExp(r'\s+');
  static final _digit = RegExp('[0-9]');
  static final _number = RegExp('[0-9]+');
  static final _word = RegExp(r'[\p{L}\p{M}]+', unicode: true);
  static final _dotsAndSpaces = RegExp('[. ]');
  static final _fourDigits = RegExp(r'^(\d{2})(\d{2})$');
  static final _run = RegExp(
    r'^(\d{8})(?:[t ]?(\d{2})(\d{2})(?:\d{2})?(z)?)?$',
  );
  static final _isoT = RegExp(r'(?<=\d)t(?=\d)');

  /// A date with the signs of Chinese, Japanese or Korean after its parts.
  static final _signs = RegExp(
    r'(?<!\d)(\d{4}|\d{2})\s?[年년]\s?(\d{1,2})\s?[月월]\s?(\d{1,2})\s?[日일]',
  );

  /// What stands in no date.
  static final _stray = RegExp(
    r"[^\p{L}\p{M}0-9 .,/\\\-\u2010-\u2015\u2212\u3001\u060C\uFF0F()·'\u2019]",
    unicode: true,
  );
}

/// The words of a language's dates, in lower case and without their dots.
class _Words {
  _Words._({
    required this.months,
    required this._others,
    required List<String> periods,
    required bool dotted,
  }) : _afternoon = periods.last,
       clock = _clockFor(periods, dotted: dotted);

  factory _Words.of(String locale) => _cache[locale] ??= _build(locale);

  static final _cache = <String, _Words>{};

  /// The number of each month, by its long and its short name.
  final Map<String, int> months;

  /// The weekdays, and what the language's patterns write between the parts.
  final Set<String> _others;

  final String _afternoon;

  /// A time of day, with its day period and its zone.
  final RegExp clock;

  /// Whether [word] may stand in a date and says nothing of which.
  bool passes(String word) => _others.contains(word) || _joins.contains(word);

  bool isAfternoon(String period) => period == _afternoon || period == 'pm';

  /// What the kit's languages, and a browser writing a date in them, put
  /// between a date and its time or after a day's number, and intl's
  /// patterns leave out: '18. Juni 2026 um 14:30', '1er juin 2026'.
  static const _joins = {
    'at', 'of', 'st', 'nd', 'rd', 'th', //
    'um', 'uhr', 'à', 'er', 'às', 'º', 'alle', 'ore', 'om',
  };

  static _Words _build(String locale) {
    final time = DateFormat.jm(locale);
    final symbols = time.dateSymbols;
    String plain(String word) => word.toLowerCase().replaceAll('.', '').trim();
    final months = <String, int>{};
    for (final names in [
      symbols.MONTHS,
      symbols.STANDALONEMONTHS,
      symbols.SHORTMONTHS,
      symbols.STANDALONESHORTMONTHS,
    ]) {
      for (final (i, name) in names.indexed) {
        months.putIfAbsent(plain(name), () => i + 1);
      }
    }
    // English writes both 'Sep' and 'Sept.', and intl one of them.
    months.putIfAbsent('sept', () => 9);
    return _Words._(
      months: months,
      others: {
        for (final names in [
          symbols.WEEKDAYS,
          symbols.STANDALONEWEEKDAYS,
          symbols.SHORTWEEKDAYS,
          symbols.STANDALONESHORTWEEKDAYS,
        ])
          for (final name in names)
            for (final m in DateReader._word.allMatches(plain(name))) m[0]!,
        for (final pattern in symbols.DATEFORMATS)
          for (final quoted in _quoted.allMatches(pattern))
            for (final m in DateReader._word.allMatches(plain(quoted[1]!)))
              m[0]!,
      },
      periods: [for (final p in symbols.AMPMS) plain(p).replaceAll(' ', '')],
      dotted: _dotted.hasMatch(time.pattern ?? ''),
    );
  }

  static final _quoted = RegExp("'([^']+)'");
  static final _dotted = RegExp(r'H+\.m');

  /// A time with [periods] or English's before or after it. A dot stands
  /// between its hour and minute where [dotted] says that the language
  /// writes it so, as Finnish and Danish do: '18.6.2026 14.30'.
  static RegExp _clockFor(List<String> periods, {required bool dotted}) {
    final period = [
      for (final p in periods)
        // One Latin letter, Polish 'a' and 'p', is on no page: the
        // language's clock has 24 hours.
        if (p.length > 1 || !RegExp('[a-z]').hasMatch(p))
          p.split('').map(RegExp.escape).join(r'\.? ?'),
      r'[ap]\.? ?m',
    ].join('|');
    // Not on from another number, of a date or of a longer time.
    const start = r'(?<![\d:.,/])';
    const wordEnd = r'(?![\p{L}\d])';
    return RegExp(
      '(?:(?<p1>$period)\\.? ?)?'
      '$start(?<h>\\d{1,2})'
      '(?: ?: ?| ?h ?${dotted ? r'|\.' : ''})'
      '(?<m>\\d{2})(?::(?<s>\\d{2})(?:[.,]\\d+)?)?'
      '(?: ?(?<p>$period)\\.?$wordEnd)?'
      '(?: ?(?<z>z|utc|gmt)(?!\\p{L}))?'
      '(?: ?(?<sign>[+\\-\u2212])(?<oh>\\d{2}):?(?<om>\\d{2})?)?'
      '(?![:.]?\\d)'
      '|$start(?<h2>\\d{1,2}) ?(?<p2>$period)\\.?$wordEnd',
      unicode: true,
    );
  }
}
