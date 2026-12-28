import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show internal;

/// The largest table [alignWords] fills, in cells: texts of about a thousand
/// words and spaces each, five hundred words. It is what a frame can afford.
const _maxTable = 1 << 20;

/// How many words two stretches with no word of their own in common may
/// differ by before they are taken for two different texts.
const _maxEdits = 1500;

/// Which entry of [after] each entry of [before] is, or -1 where it is none
/// of them: the longest run of entries both have, in order, or close to it
/// where the lists are long.
///
/// The entries are the words of two texts, numbered so that equal words have
/// equal numbers. Up to [_maxTable] it is the longest common subsequence,
/// from the table of every pair of words, whose time and memory both grow
/// with the product of the lengths. Past it, the texts are cut into
/// stretches short enough for a table: at the words that stand once in each
/// (the "patience" method), or, where there are none, as in a text that
/// repeats itself, along the shortest way from one stretch to the other
/// (Myers' algorithm). Two long stretches that have next to nothing in common
/// are left as one replacing the other.
@internal
Int32List alignWords(List<int> before, List<int> after) {
  final found = Int32List(before.length)..fillRange(0, before.length, -1);
  // Stretches still to align. A list rather than recursion: a text can be
  // cut a few words at a time.
  final open = <_Stretch>[(0, before.length, 0, after.length)];
  while (open.isNotEmpty) {
    var (a, aEnd, b, bEnd) = open.removeLast();
    while (a < aEnd && b < bEnd && before[a] == after[b]) {
      found[a++] = b++;
    }
    if (a == aEnd || b == bEnd) continue;
    if (_fitsTable(a, aEnd, b, bEnd)) {
      _byTable(before, after, (a, aEnd, b, bEnd), found);
      continue;
    }
    while (aEnd > a && bEnd > b && before[aEnd - 1] == after[bEnd - 1]) {
      found[--aEnd] = --bEnd;
    }
    if (a == aEnd || b == bEnd) continue;
    final rest = (a, aEnd, b, bEnd);
    if (_fitsTable(a, aEnd, b, bEnd)) {
      _byTable(before, after, rest, found);
      continue;
    }
    final landmarks = _landmarks(before, after, rest);
    if (landmarks.isEmpty) {
      _byShortestWay(before, after, rest, found);
      continue;
    }
    for (final (i, j) in landmarks) {
      found[i] = j;
      open.add((a, i, b, j));
      (a, b) = (i + 1, j + 1);
    }
    open.add((a, aEnd, b, bEnd));
  }
  return found;
}

/// A stretch of each text, end excluded: `before` from and to, then `after`.
typedef _Stretch = (int, int, int, int);

bool _fitsTable(int a, int aEnd, int b, int bEnd) =>
    (aEnd - a + 1) * (bEnd - b + 1) <= _maxTable;

/// The longest common subsequence of a stretch, by the textbook table.
void _byTable(
  List<int> before,
  List<int> after,
  _Stretch stretch,
  Int32List found,
) {
  final (a, aEnd, b, bEnd) = stretch;
  final n = aEnd - a, m = bEnd - b;
  final width = m + 1;
  // Row i, column j: the longest run from `before[a + i]` and
  // `after[b + j]` on. At most the shorter length, which [_maxTable] keeps
  // within 16 bits.
  final longest = Uint16List((n + 1) * width);
  for (var i = n - 1; i >= 0; i--) {
    final row = i * width, below = row + width;
    final word = before[a + i];
    for (var j = m - 1; j >= 0; j--) {
      longest[row + j] = word == after[b + j]
          ? longest[below + j + 1] + 1
          : math.max(longest[below + j], longest[row + j + 1]);
    }
  }
  var i = 0, j = 0;
  while (i < n && j < m) {
    if (before[a + i] == after[b + j]) {
      found[a + i++] = b + j++;
    } else if (longest[(i + 1) * width + j] >= longest[i * width + j + 1]) {
      i++;
    } else {
      j++;
    }
  }
}

/// The words that stand once in each side of [stretch], as pairs of places,
/// less those that would cross: the longest chain in the same order in both.
List<(int, int)> _landmarks(
  List<int> before,
  List<int> after,
  _Stretch stretch,
) {
  final (a, aEnd, b, bEnd) = stretch;
  const twice = -1;
  Map<int, int> once(List<int> words, int from, int to) {
    final places = <int, int>{};
    for (var i = from; i < to; i++) {
      places.update(words[i], (_) => twice, ifAbsent: () => i);
    }
    return places;
  }

  final inBefore = once(before, a, aEnd);
  final inAfter = once(after, b, bEnd);
  final pairs = <(int, int)>[
    for (var i = a; i < aEnd; i++)
      if (inBefore[before[i]] == i)
        if (inAfter[before[i]] case final j? when j != twice) (i, j),
  ];

  // The longest increasing run of the second places: `ends[k]` is the pair
  // with the lowest one that ends a chain of k + 1.
  final ends = <int>[];
  final previous = Int32List(pairs.length);
  for (var p = 0; p < pairs.length; p++) {
    var low = 0, high = ends.length;
    while (low < high) {
      final middle = (low + high) >> 1;
      if (pairs[ends[middle]].$2 < pairs[p].$2) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    previous[p] = low == 0 ? -1 : ends[low - 1];
    low == ends.length ? ends.add(p) : ends[low] = p;
  }
  final chain = <(int, int)>[];
  for (var p = ends.lastOrNull ?? -1; p >= 0; p = previous[p]) {
    chain.add(pairs[p]);
  }
  return chain.reversed.toList();
}

/// Myers' shortest edit script of [stretch], given up past [_maxEdits].
void _byShortestWay(
  List<int> before,
  List<int> after,
  _Stretch stretch,
  Int32List found,
) {
  final (a, aEnd, b, bEnd) = stretch;
  final n = aEnd - a, m = bEnd - b;
  final most = math.min(n + m, _maxEdits);
  // For each number of edits, how far into `before` the furthest way gets on
  // each diagonal, `before` less `after`, from -edits to edits by two.
  final reached = <Int32List>[];
  int far(int edits, int diagonal) => reached[edits][(diagonal + edits) >> 1];
  // Whether the furthest way onto a diagonal comes down from the one above,
  // a word of `after` added, rather than by one of `before` removed.
  bool adds(int edits, int diagonal) =>
      diagonal == -edits ||
      (diagonal != edits &&
          far(edits - 1, diagonal - 1) < far(edits - 1, diagonal + 1));
  int start(int edits, int diagonal) => edits == 0
      ? 0
      : adds(edits, diagonal)
      ? far(edits - 1, diagonal + 1)
      : far(edits - 1, diagonal - 1) + 1;

  for (var edits = 0; edits <= most; edits++) {
    final row = Int32List(edits + 1);
    for (var diagonal = -edits; diagonal <= edits; diagonal += 2) {
      var i = start(edits, diagonal);
      while (i < n &&
          i - diagonal < m &&
          before[a + i] == after[b + i - diagonal]) {
        i++;
      }
      row[(diagonal + edits) >> 1] = i;
      if (i < n || i - diagonal < m) continue;

      // Both ends reached: back along the way, keeping what it shares.
      reached.add(row);
      var end = i;
      for (var step = edits, at = diagonal; step >= 0; step--) {
        final from = start(step, at);
        for (var k = from; k < end; k++) {
          found[a + k] = b + k - at;
        }
        if (step == 0) break;
        at += adds(step, at) ? 1 : -1;
        end = far(step - 1, at);
      }
      return;
    }
    reached.add(row);
  }
}
