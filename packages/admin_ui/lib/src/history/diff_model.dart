import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'word_alignment.dart';

/// Lifecycle state of a point in an entity's version timeline.
enum VersionStatus { draft, current, published, restored, archived }

/// How one element changed between the base (left) and compare (right) sides of
/// a diff. Also tags runs inside an inline text diff, where only [unchanged],
/// [added] and [removed] occur.
enum DiffOp { unchanged, added, removed, changed, moved }

/// One point in an entity's version timeline — presentational; a Screen maps the
/// host's version archive onto it. Two of these are the endpoints of a
/// [VersionDiff].
@immutable
class const VersionRef({
  required final String id,

  /// Human label for the entry — "Reworded hero", "Published v4".
  required final String label,

  /// Who made it; empty where nobody is known, which shows its time alone.
  required final String author,
  required final String initials,

  /// Pre-formatted relative or absolute time — "2 hours ago", "Mar 4, 14:22".
  required final String timestamp,
  required final VersionStatus status,

  /// Avatar swatch; null derives a stable hue from [initials].
  final Color? color,

  /// Monotonic version number, when the entry is an archived publish.
  final int? number,

  /// The heading a [VersionList] files it under, such as "Today" or a month;
  /// versions in a row with the same one share it. Null files it under none.
  final String? group,

  /// What it covers, shown after [author]: "Dutch", "All languages".
  final String? scope,

  /// What it changed, in a line: "Title, Body".
  final String? summary,
});

/// A run of text within an inline diff, tagged with how it changed. [op] is one
/// of [DiffOp.unchanged], [DiffOp.added] or [DiffOp.removed].
@immutable
class const DiffSegment(final String text, final DiffOp op);

/// Which renderer a [FieldDiff] picks: inline word diff for [text], a block
/// diff for [richText], a nested record diff for [recordList], a before→after
/// swap for the rest.
enum DiffFieldKind {
  text,
  richText,
  scalar,
  choice,
  media,
  reference,
  recordList,
}

/// One block's change inside a rich-body diff. Keyed by the stable block [id] so
/// a reorder is reported as a [DiffOp.moved], not a remove + add.
@immutable
class const BlockChange({
  required final String id,

  /// Block type — 'paragraph', 'heading_2', 'image', 'quote', …
  required final String type,
  required final DiffOp op,

  /// Plain-text content before; null when the block was [DiffOp.added].
  final String? before,

  /// Plain-text content after; null when the block was [DiffOp.removed].
  final String? after,

  /// Position before / after, when the block was [DiffOp.moved] (or changed
  /// and shifted).
  final int? fromIndex,
  final int? toIndex,

  /// Human one-liner for a block that carries no plain text (image filename,
  /// embed host, "Divider"…). Rendered in place of an empty [before]/[after].
  /// Null for ordinary text blocks, which diff via [before]/[after].
  final String? summary,
}) {
  /// True when this block also shifted position (moved, or changed-and-shifted).
  bool get shifted =>
      fromIndex != null && toIndex != null && fromIndex != toIndex;
}

/// One field's change for one locale. For a non-translatable field there is a
/// single entry whose [locale] is empty. Text fields carry [before]/[after]
/// (the view word-diffs them); rich fields carry [blocks].
@immutable
class const LocaleDiff({
  required final String locale,
  required final DiffOp op,

  /// Whole-value before/after, for text-like fields.
  final String? before,
  final String? after,

  /// Per-block changes, for rich-body fields.
  final List<BlockChange> blocks = const [],
}) {
  bool get changed => op != DiffOp.unchanged;
}

/// A single field's change across one or more locales.
///
/// Built from its lanes, or from the field's two values by a factory that
/// works out each lane's op: [FieldDiff.text] for plain text, which the view
/// diffs word by word ([InlineDiff.words]), [FieldDiff.translated] for text
/// in several languages, and [FieldDiff.scalar] for any other value, compared
/// as the text it is shown as. A value that is null or empty is absent, so a
/// lane is [DiffOp.added] when only the compare side has one, [DiffOp.removed]
/// when only the base side does, and otherwise [DiffOp.changed] or
/// [DiffOp.unchanged] as the two differ or not.
@immutable
class const FieldDiff({
  /// The reader's name for the field, in the admin's language: what a view
  /// heads it with.
  required final String label,

  /// The app's name for the field, unique among a [VersionDiff]'s fields:
  /// what a host names it by, as a snapshot's `changedHere` does. No view
  /// shows it.
  required final String fieldKey,
  required final DiffFieldKind kind,

  /// Per-locale changes. A non-translatable field has one entry, locale ''.
  /// Empty for a [DiffFieldKind.recordList] field, which carries [records].
  required final List<LocaleDiff> locales,
  final bool translatable = false,

  /// Per-record changes, for a [DiffFieldKind.recordList] (owned `objectList`)
  /// field. Empty for every other kind.
  final List<RecordChange> records = const [],
}) {
  /// This diff as it stands for one [language]: that language's lane and the
  /// shared one.
  FieldDiff only(String language) => FieldDiff(
    label: label,
    fieldKey: fieldKey,
    kind: kind,
    translatable: translatable,
    records: records,
    locales: [
      for (final l in locales)
        if (l.locale == '' || l.locale == language) l,
    ],
  );

  /// A plain-text field under [key], from its [before] (base) and [after]
  /// (compare) values: one lane, which the view word-diffs.
  factory FieldDiff.text(
    String key,
    String label,
    String? before,
    String? after,
  ) => FieldDiff(
    label: label,
    fieldKey: key,
    kind: DiffFieldKind.text,
    locales: [_lane('', before, after)],
  );

  /// A translated text field under [key], from its values by locale code:
  /// one lane per language, each added, removed, changed or unchanged on its
  /// own.
  ///
  /// The lanes follow [locales], a lane for each even where neither side has
  /// a value, then any other code either map holds, so none is dropped.
  /// Without [locales] they follow [before]'s codes, then [after]'s new ones.
  factory FieldDiff.translated(
    String key,
    String label,
    Map<String, String?> before,
    Map<String, String?> after, {
    List<String>? locales,
  }) {
    final codes = {...?locales, ...before.keys, ...after.keys};
    return FieldDiff(
      label: label,
      fieldKey: key,
      kind: DiffFieldKind.text,
      translatable: true,
      locales: [
        for (final code in codes) _lane(code, before[code], after[code]),
      ],
    );
  }

  /// A field under [key] holding any other value — a number, a choice, a
  /// date, a list — from its [before] and [after] values, each shown as the
  /// text [format] gives it (its `toString()` without one). The op follows
  /// that text, as the reader sees it: two lists with the same items are
  /// unchanged, and a value whose text is empty is absent.
  ///
  /// [kind] tags what the value is — [DiffFieldKind.scalar],
  /// [DiffFieldKind.choice], [DiffFieldKind.media] or
  /// [DiffFieldKind.reference]; the view diffs each as its text.
  static FieldDiff scalar<T extends Object>(
    String key,
    String label,
    T? before,
    T? after, {
    String Function(T value)? format,
    DiffFieldKind kind = DiffFieldKind.scalar,
  }) {
    assert(
      const {
        DiffFieldKind.scalar,
        DiffFieldKind.choice,
        DiffFieldKind.media,
        DiffFieldKind.reference,
      }.contains(kind),
      'FieldDiff.scalar builds a one-value field; $kind has its own shape',
    );
    String? text(T? value) =>
        value == null ? null : (format?.call(value) ?? '$value');
    return FieldDiff(
      label: label,
      fieldKey: key,
      kind: kind,
      locales: [_lane('', text(before), text(after))],
    );
  }

  bool get changed =>
      locales.any((l) => l.changed) || records.any((r) => r.changed);

  Set<String> get changedLocales => {
    for (final l in locales)
      if (l.changed) l.locale,
  };

  /// The locales actually touched, in declaration order; falls back to all when
  /// nothing changed (so an unchanged field still renders its lanes).
  List<LocaleDiff> visibleLocales({bool onlyChanged = true}) =>
      onlyChanged && changed
      ? [
          for (final l in locales)
            if (l.changed) l,
        ]
      : locales;
}

/// One owned record's change inside a [DiffFieldKind.recordList] field. Keyed by
/// the stable record [id] so a reorder reads as [DiffOp.moved], not remove + add.
/// A record's children are themselves fields, so [fields] is recursive — a child
/// may be a translated lane, a rich body, or a nested record list.
@immutable
class const RecordChange({
  required final String id,
  required final DiffOp op,

  /// Header label — the record's first text-ish child value, else "Item N".
  required final String label,

  /// The record's child-field diffs.
  required final List<FieldDiff> fields,

  /// Position before / after, when the record shifted.
  final int? fromIndex,
  final int? toIndex,
}) {
  bool get changed => op != DiffOp.unchanged || fields.any((f) => f.changed);

  bool get shifted =>
      fromIndex != null && toIndex != null && fromIndex != toIndex;
}

/// A comparison between two [VersionRef] endpoints, decomposed per field and
/// per locale. The View renders this directly; a Screen / diff engine builds it
/// from two reconstructed entity snapshots.
@immutable
class const VersionDiff({
  /// Older / left side.
  required final VersionRef base,

  /// Newer / right side.
  required final VersionRef compare,
  required final List<FieldDiff> fields,

  /// Locale codes present across the diff, in the order a view shows them.
  final List<String> locales = const [],
}) {
  /// The diff from [base] to [compare] over [fields] — usually built with
  /// [FieldDiff.text], [FieldDiff.translated] and [FieldDiff.scalar] from the
  /// two records — in the order they are declared.
  ///
  /// Nothing is dropped: an unchanged field stays, for a view of the whole
  /// version to show. The [locales] are every language a translated field
  /// has a lane in, a record's fields included, in the order they first
  /// appear. Each field's [FieldDiff.fieldKey] must be unique, since a host
  /// names the field by it.
  factory VersionDiff.of({
    required VersionRef base,
    required VersionRef compare,
    required List<FieldDiff> fields,
  }) {
    assert(
      fields.map((f) => f.fieldKey).toSet().length == fields.length,
      'VersionDiff.of: two fields share a key',
    );
    final locales = <String>{};
    void collect(Iterable<FieldDiff> fields) {
      for (final field in fields) {
        if (field.translatable) {
          for (final lane in field.locales) {
            if (lane.locale.isNotEmpty) locales.add(lane.locale);
          }
        }
        for (final record in field.records) {
          collect(record.fields);
        }
      }
    }

    collect(fields);
    return VersionDiff(
      base: base,
      compare: compare,
      fields: List.unmodifiable(fields),
      locales: List.unmodifiable(locales),
    );
  }

  bool get hasChanges => fields.any((f) => f.changed);

  int get changedFieldCount => fields.where((f) => f.changed).length;
}

/// The lane for [locale] between [before] and [after]; see [FieldDiff].
LocaleDiff _lane(String locale, String? before, String? after) {
  final had = before != null && before.isNotEmpty;
  final has = after != null && after.isNotEmpty;
  final op = switch ((had, has)) {
    (false, false) => DiffOp.unchanged,
    (false, true) => DiffOp.added,
    (true, false) => DiffOp.removed,
    (true, true) => before == after ? DiffOp.unchanged : DiffOp.changed,
  };
  return LocaleDiff(locale: locale, op: op, before: before, after: after);
}

/// Pure, deterministic inline diffing. No state, no I/O — safe to call at render
/// time or in a test.
abstract final class InlineDiff {
  /// Word-level diff: the segments that turn [before] into [after] — unchanged
  /// runs interleaved with [DiffOp.removed] (before-only) and [DiffOp.added]
  /// (after-only) runs. Tokenised on word / whitespace boundaries so spacing is
  /// preserved and edits land on whole words.
  ///
  /// A short stretch the texts share between two changes — a space, a word
  /// such as "de" both happen to have — is folded into them, so a sentence
  /// rewritten reads as what went, then what came, rather than word by word.
  /// One longer than the changes on either side of it stays shared.
  static List<DiffSegment> words(String before, String after) {
    final numbers = <String, int>{};
    final a = _Words(before, numbers), b = _Words(after, numbers);
    final pair = alignWords(a.numbers, b.numbers);

    // What both share and what changes, in turn, a shared stretch folded
    // into the changes around it once the second is known.
    final parts = <_Part>[];
    for (var i = 0, j = 0; i < a.length || j < b.length;) {
      final (from, to) = (i, j);
      final shared = i < a.length && pair[i] == j;
      if (shared) {
        while (i < a.length && pair[i] == j) {
          i++;
          j++;
        }
      } else {
        while (i < a.length && pair[i] < 0) {
          i++;
        }
        j = i < a.length ? pair[i] : b.length;
      }
      final part = _Part(a.stretch(from, i), b.stretch(to, j), shared: shared);
      if (!shared && parts.length > 1) {
        final (first, between) = (parts[parts.length - 2], parts.last);
        if (between.size <= first.size && between.size <= part.size) {
          parts.length -= 2;
          parts.add(_Part(first.a.to(part.a), first.b.to(part.b)));
          continue;
        }
      }
      parts.add(part);
    }
    return [
      for (final p in parts)
        if (p.shared)
          DiffSegment(p.a.text, DiffOp.unchanged)
        else ...[
          if (p.a.isNotEmpty) DiffSegment(p.a.text, DiffOp.removed),
          if (p.b.isNotEmpty) DiffSegment(p.b.text, DiffOp.added),
        ],
    ];
  }
}

/// A text cut into its words, each under its number: the same one wherever
/// the same word stands, in either text.
class _Words {
  final String text;
  final List<int> numbers = [];

  /// Where each word starts, then where the text ends.
  final List<int> _starts = [];

  _Words(this.text, Map<String, int> known) {
    for (final m in _word.allMatches(text)) {
      _starts.add(m.start);
      numbers.add(known.putIfAbsent(m[0]!, () => known.length));
    }
    _starts.add(text.length);
  }

  int get length => numbers.length;

  /// The words [from] to [to], end excluded.
  _Stretch stretch(int from, int to) =>
      _Stretch(text, _starts[from], _starts[to]);

  /// A word, the spaces around it, or the punctuation that ends it: a comma
  /// added after a word leaves the word shared.
  static final _word = RegExp(
    r'\s+|[,.;:!?]+(?=\s|$)|\S+?(?=[,.;:!?]*(?:\s|$))',
  );
}

/// Part of [source], from [start] to [end]: copied out only once wanted,
/// since folding a long text makes thousands.
class const _Stretch(final String source, final int start, final int end) {
  bool get isNotEmpty => end > start;
  String get text => source.substring(start, end);

  /// This one and all there is up to the end of [other].
  _Stretch to(_Stretch other) => _Stretch(source, start, other.end);

  /// Its length without the spaces at its ends.
  int get letters {
    var (from, until) = (start, end);
    while (from < until && _isSpace(from)) {
      from++;
    }
    while (until > from && _isSpace(until - 1)) {
      until--;
    }
    return until - from;
  }

  bool _isSpace(int at) => source[at].trim().isEmpty;
}

/// A stretch both texts share, or a change: what went, from the first, and
/// what came, from the second.
class const _Part(
  final _Stretch a,
  final _Stretch b, {
  final bool shared = false,
}) {
  /// How much is shared or changed, in letters.
  int get size => math.max(a.letters, b.letters);
}
