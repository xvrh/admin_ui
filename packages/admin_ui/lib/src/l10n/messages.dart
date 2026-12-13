import 'dart:ui' show Locale;

import 'package:intl/intl.dart';

/// The base of every set of the kit's strings: [AdminLocalizations] and
/// each of its sections.
///
/// A message that counts something picks its form with [plural], under the
/// CLDR rules of [localeName], and prints the count with [number]; it never
/// tests `n == 1` or appends an 's'. A message with a value in it takes the
/// value as a parameter and places it itself, since word order differs
/// between languages: `String selected(int count)`, not a prefix the caller
/// concatenates.
///
/// An app's own strings can extend it for the same two: the README's "An
/// app's own strings" shows a class per language behind a delegate of the
/// app's.
abstract class const AdminMessages(
  /// The intl locale the messages are written in, such as 'en', 'fr' or
  /// 'ar'. It picks the plural rules and the digits of [number].
  final String localeName,
) {
  /// One of the forms for [count], chosen by the plural rules of
  /// [localeName]. [other] is required; a form a language does not use is
  /// left out, and a missing one falls back to [other].
  ///
  /// An exact 0, 1 or 2 takes [zero], [one] or [two] when given, even where
  /// the language's rules do not distinguish it: English has no zero
  /// category, but `zero: 'No items'` still reads better than '0 items'.
  /// Arabic uses all six forms: 0 zero, 1 one, 2 two, 3–10 few, 11–99 many,
  /// 100 and above other.
  String plural(
    num count, {
    String? zero,
    String? one,
    String? two,
    String? few,
    String? many,
    required String other,
  }) => Intl.plural(
    count,
    zero: zero,
    one: one,
    two: two,
    few: few,
    many: many,
    other: other,
    locale: localeName,
  );

  /// [value] in the digits and separators of [localeName]: 1,234.5 in
  /// English, 1 234,5 in French.
  String number(num value) =>
      NumberFormat.decimalPattern(localeName).format(value);

  /// [localeName] as a [Locale]: 'pt_BR' is Portuguese, of Brazil.
  ///
  /// It is what code handed the kit's strings and no context, a form's
  /// validator, looks an app's own strings up by:
  /// `ShopMessages.lookup(l10n.locale)`.
  Locale get locale {
    final [language, ...rest] = localeName.split(_subtagBreak);
    String? script;
    String? country;
    for (final subtag in rest) {
      if (subtag.length == 4) {
        script ??= subtag;
      } else {
        country ??= subtag;
      }
    }
    return Locale.fromSubtags(
      languageCode: language,
      scriptCode: script,
      countryCode: country,
    );
  }
}

final _subtagBreak = RegExp('[_-]');
