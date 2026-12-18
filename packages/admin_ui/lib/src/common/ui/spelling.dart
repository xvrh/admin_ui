/// @docImport 'spell_check.dart';
library;

import 'dart:math';

import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/services.dart' show TextRange;

/// What says whether a word of one language is spelt right, and what it may
/// have been meant to be. The kit has none of its own: an app gives one per
/// language through a [SpellingScope], over a dictionary it ships.
abstract interface class Spelling {
  bool check(String word);

  /// Words [word] may have been meant to be, the likeliest first.
  List<String> suggest(String word);
}

/// The [Spelling] of a language, such as 'fr' or 'pt-BR', spelled as the
/// app's lanes have it: null when there is none for it.
typedef SpellingFor = Future<Spelling?> Function(String language);

/// A [Spelling] that knows [words] and nothing else: for demos and tests. A
/// word in lower case is also right capitalised or in capitals.
class const WordListSpelling(
  final Set<String> words, {

  /// What a word outside [words] may have been meant to be.
  final Map<String, List<String>> suggestions = const {},
}) implements Spelling {
  @override
  bool check(String word) =>
      words.contains(word) || words.contains(word.toLowerCase());

  @override
  List<String> suggest(String word) => suggestions[word] ?? const [];
}

/// A word of a text, and where it is in it.
typedef SpellingWord = ({String word, int start, int end});

final _wordPattern = RegExp(
  r"[\p{L}\p{M}]+(?:[-'’][\p{L}\p{M}]+)*",
  unicode: true,
);

/// A web or email address.
final _address = RegExp(r'(?:https?://|www\.)\S+|[^\s@]+@[^\s@]+\.[^\s@]+');

final _elided = RegExp(
  r"^(?:[ldjmnstc]|qu|jusqu|lorsqu|puisqu|quoiqu)['’]",
  caseSensitive: false,
);

/// The words of [text] to check, where they are. Numbers, addresses (a
/// link, an email) and what a digit or an underscore touches (`mp3`,
/// `snake_case`) are not words.
Iterable<SpellingWord> spellingWords(String text) sync* {
  final words = text.replaceAllMapped(_address, (m) => ' ' * m[0]!.length);
  bool isCode(int at) {
    if (at < 0 || at >= words.length) return false;
    final unit = words.codeUnitAt(at);
    return unit == 0x5F || (unit >= 0x30 && unit <= 0x39);
  }

  for (final match in _wordPattern.allMatches(words)) {
    if (isCode(match.start - 1) || isCode(match.end)) continue;
    yield (word: match[0]!, start: match.start, end: match.end);
  }
}

/// Whether [check] takes [word], or one of what [word] can be read as: with
/// the other apostrophe, straight or curly, as a dictionary has one, without
/// an elided article ("l’"), or each part of a word with hyphens.
bool _spelt(bool Function(String word) check, String word) {
  if (check(word)) return true;
  if (word.contains('’') && check(word.replaceAll('’', "'"))) return true;
  if (word.contains("'") && check(word.replaceAll("'", '’'))) return true;
  final elided = _elided.firstMatch(word);
  if (elided != null && check(word.substring(elided.end))) return true;
  if (word.contains('-')) {
    return word
        .split('-')
        .where((part) => part.isNotEmpty)
        .every((part) => _spelt(check, part));
  }
  return false;
}

/// Where the [words] of a text ([spellingWords]) are not taken by [spelling],
/// in order. A word that [accepted] holds too, such as a brand name in the
/// text translated from, is taken.
List<TextRange> misspellings(
  Spelling spelling,
  Iterable<SpellingWord> words, {
  Iterable<SpellingWord> accepted = const [],
}) {
  final known = {
    for (final (:word, start: _, end: _) in accepted) ...[
      word,
      ...word.split('-'),
    ],
  };
  bool check(String word) => known.contains(word) || spelling.check(word);
  return [
    for (final (:word, :start, :end) in words)
      if (!_spelt(check, word)) TextRange(start: start, end: end),
  ];
}

/// [ranges] of [before], where they are in [after]: those before what
/// changed stay, those after it move with it, and those it touched are
/// dropped, for the next check to tell.
@internal
List<TextRange> followEdit(
  List<TextRange> ranges,
  String before,
  String after,
) {
  if (ranges.isEmpty || before == after) return ranges;
  final shortest = min(before.length, after.length);
  var head = 0;
  while (head < shortest && before.codeUnitAt(head) == after.codeUnitAt(head)) {
    head++;
  }
  var tail = 0;
  while (tail < shortest - head &&
      before.codeUnitAt(before.length - 1 - tail) ==
          after.codeUnitAt(after.length - 1 - tail)) {
    tail++;
  }
  final changedEnd = before.length - tail;
  final shift = after.length - before.length;
  return [
    for (final range in ranges)
      if (range.end < head)
        range
      else if (range.start > changedEnd)
        TextRange(start: range.start + shift, end: range.end + shift),
  ];
}
