/// @docImport '../../fields/ui/lane_stack.dart';
/// @docImport '../../forms/value_fields.dart';
/// @docImport '../../i18n/locale_status.dart';
/// @docImport 'input_field.dart';
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import 'content_language.dart';
import 'field_chrome.dart';
import 'field_menu_region.dart';
import 'spelling.dart';
import 'spelling_marks.dart';

/// Gives the text fields under it their spell check: [spelling], asked once
/// for each language, the first time a field edits a text in it.
///
/// A field checks the text of a language lane ([LaneStack], [LaneLanguage]):
/// the language is the content's, never the admin's. A field outside any lane
/// goes unchecked, for nothing says what its text is written in; wrap one
/// whose language the app knows in a [LaneLanguage].
///
/// Mount one above the app's navigator, so its dialogs check too:
///
/// ```dart
/// SpellingScope(spelling: spellingOf, child: app)
/// ```
///
/// A scope with no [spelling] keeps the one around it and adds [accepted].
class const SpellingScope({
  super.key,

  /// The same function from one build to the next: another one loads its
  /// languages anew.
  final SpellingFor? spelling,

  /// A text whose words are right here, whatever the dictionary says: what a
  /// lane is translated from, whose brand names it keeps.
  final String accepted = '',
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<SpellingScope> createState() => _SpellingScopeState();
}

class _SpellingScopeState extends State<SpellingScope> {
  _Spellings? _own;

  @override
  Widget build(BuildContext context) {
    final around = context.dependOnInheritedWidgetOfExactType<_SpellingData>();
    final spelling = widget.spelling;
    if (_own?.spellingFor != spelling) {
      _own = spelling == null ? null : _Spellings(spelling);
    }
    return _SpellingData(
      spellings: _own ?? around?.spellings,
      accepted: [
        ?around?.accepted,
        widget.accepted,
      ].where((text) => text.isNotEmpty).join('\n'),
      child: widget.child,
    );
  }
}

class const _SpellingData({
  required final _Spellings? spellings,
  required final String accepted,
  required super.child,
}) extends InheritedWidget {
  @override
  bool updateShouldNotify(_SpellingData old) =>
      spellings != old.spellings || accepted != old.accepted;
}

/// The languages a [SpellingScope] was asked for.
final class _Spellings(final SpellingFor spellingFor) {
  final _asked = <String, Future<void>>{};
  final _loaded = <String, Spelling?>{};

  /// The spelling of [language]: null until it has loaded, and when there is
  /// none for it.
  Spelling? operator [](String language) => _loaded[language];

  Future<void> load(String language) => _asked[language] ??= () async {
    try {
      _loaded[language] = await spellingFor(language);
    } catch (error) {
      debugPrint('No spell check for $language: $error');
    }
  }();
}

/// Checks the spelling of the text field [builder] makes: the words of
/// [controller], a [SpellingMarks], that the language's [Spelling] does not
/// take are underlined, and a right-click or a long press on one offers the
/// likely spellings above Cut, Copy and Paste.
///
/// The kit's text fields ([Field], [InputField]) have one. Wrap a
/// [TextField] of the app's own in it:
///
/// ```dart
/// SpellCheck(
///   controller: controller,
///   builder: (context, menu) =>
///       TextField(controller: controller, contextMenuBuilder: menu),
/// )
/// ```
///
/// The language is that of the [LaneLanguage] around, the dictionary that of
/// the [SpellingScope]: without either, or with a [controller] that shows no
/// marks, nothing is checked, and nor is a field the [FieldStateScope] around
/// disables or makes read-only. The text is checked as the field opens and a
/// moment after each change, the word being typed a little later.
///
/// On the web the browser's own menu opens in a field with no misspelt word,
/// and is off while the pointer is over one that has some.
///
/// A text that is no [TextField], such as a rich text editor's, is checked
/// too: give a [SpellingMarks] that holds the text, draw its `misspelt`, and
/// open a menu of [spellingsOf].
class const SpellCheck({
  super.key,
  required final TextEditingController controller,

  /// False for a text not to check, such as an address or a code.
  final bool enabled = true,

  /// The field's own menu, in place of the one with the spellings.
  final EditableTextContextMenuBuilder? contextMenuBuilder,

  /// Builds the field, with the `contextMenuBuilder` to give it, null
  /// included.
  required final Widget Function(
    BuildContext context,
    EditableTextContextMenuBuilder? contextMenuBuilder,
  )
  builder,
}) extends StatefulWidget {
  /// The likely spellings of [word], the likeliest first, by the nearest
  /// [SpellCheck] above [context]: what its own menu offers, for a text that
  /// is no [TextField] and opens a menu of its own. None before the language
  /// has loaded.
  static List<String> spellingsOf(BuildContext context, String word) =>
      context.findAncestorStateOfType<_SpellCheckState>()?._spellingsOf(word) ??
      const [];

  @override
  State<SpellCheck> createState() => _SpellCheckState();
}

/// From the last change to the check.
const _delay = Duration(milliseconds: 150);

/// From the last change to the check of the word the caret ends, which is
/// still being typed.
const _typingDelay = Duration(seconds: 1);

/// How many spellings the menu offers.
const _offered = 5;

class _SpellCheckState extends State<SpellCheck> {
  Timer? _timer;

  /// The text as last seen: a controller also tells of its selection.
  late String _seen;

  /// What checks the text: null while there is nothing to.
  (_Spellings, String)? _by;
  String _accepted = '';
  bool _marked = false;

  /// What the menu last offered: it asks again at each build of it.
  ({String word, List<String> spellings})? _suggested;

  @override
  void initState() {
    super.initState();
    _seen = widget.controller.text;
    widget.controller.addListener(_changed);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(SpellCheck old) {
    super.didUpdateWidget(old);
    final moved = widget.controller != old.controller;
    if (moved) {
      old.controller.removeListener(_changed);
      widget.controller.addListener(_changed);
      _seen = widget.controller.text;
    }
    if (moved || widget.enabled != old.enabled) _resolve(anew: moved);
  }

  @override
  void dispose() {
    _timer?.cancel();
    widget.controller.removeListener(_changed);
    super.dispose();
  }

  void _resolve({bool anew = false}) {
    final scope = context.dependOnInheritedWidgetOfExactType<_SpellingData>();
    final spellings = scope?.spellings;
    final language = ContentLanguage.maybeOf(context);
    final state = FieldStateScope.of(context);
    final by =
        widget.enabled &&
            state.enabled &&
            !state.readOnly &&
            widget.controller is SpellingMarks &&
            spellings != null &&
            language != null
        ? (spellings, language)
        : null;
    final accepted = scope?.accepted ?? '';
    // What another field, which checked it, marked in the same controller.
    final stale = by == null && _marks.isNotEmpty;
    final other = by != _by || anew || stale;
    if (!other && accepted == _accepted) return;
    _by = by;
    _accepted = accepted;
    if (!other) {
      _later(typing: false);
      return;
    }
    _suggested = null;
    _timer?.cancel();
    if (by != null) {
      unawaited(
        by.$1.load(by.$2).then((_) {
          if (mounted && by == _by) _check();
        }),
      );
    }
    // The marks are the controller's, whose listeners may be building now.
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (mounted) _check();
      })
      ..ensureVisualUpdate();
  }

  void _changed() {
    final text = widget.controller.text;
    if (text == _seen) return;
    _seen = text;
    _later();
  }

  List<TextRange> get _marks => switch (widget.controller) {
    SpellingMarks(:final misspelt) => misspelt,
    _ => const [],
  };

  void _later({bool typing = true}) {
    if (_by == null) return;
    _timer?.cancel();
    _timer = Timer(_delay, () {
      if (_check(typing: typing)) _timer = Timer(_typingDelay - _delay, _check);
    });
  }

  /// Marks the misspelt words. While [typing], not the one the caret ends:
  /// whether there is one.
  bool _check({bool typing = false}) {
    final controller = widget.controller;
    if (controller is! SpellingMarks) return false;
    final by = _by;
    final spelling = by == null ? null : by.$1[by.$2];
    var ranges = spelling == null
        ? const <TextRange>[]
        : misspellings(
            spelling,
            controller.wordsOf(controller.text),
            accepted: controller.wordsOf(_accepted),
          );
    final selection = controller.selection;
    final found = ranges.length;
    if (typing && selection.isValid && selection.isCollapsed) {
      ranges = [
        for (final range in ranges)
          if (range.end != selection.baseOffset) range,
      ];
    }
    controller.misspelt = ranges;
    if (_marked != ranges.isNotEmpty) {
      setState(() => _marked = ranges.isNotEmpty);
    }
    return ranges.length < found;
  }

  List<String> _spellingsOf(String word) {
    final suggested = _suggested;
    if (suggested != null && suggested.word == word) return suggested.spellings;
    final by = _by;
    final spelling = by == null ? null : by.$1[by.$2];
    final spellings = [...?spelling?.suggest(word).take(_offered)];
    _suggested = (word: word, spellings: spellings);
    return spellings;
  }

  /// The likely spellings of the misspelt word under the pointer, or at the
  /// caret, over the platform's Cut, Copy and Paste.
  Widget _menu(BuildContext context, EditableTextState editable) {
    final controller = widget.controller;
    final render = editable.renderEditable;
    final point = render.lastSecondaryTapDownPosition;
    final at = point == null
        ? controller.selection.baseOffset
        : render.getPositionForPoint(point).offset;
    final range = _marks
        .where((range) => range.start <= at && at <= range.end)
        .firstOrNull;
    return AdaptiveTextSelectionToolbar.buttonItems(
      anchors: editable.contextMenuAnchors,
      buttonItems: [
        if (range != null)
          for (final spelling in _spellingsOf(
            range.textInside(controller.text),
          ))
            ContextMenuButtonItem(
              label: spelling,
              onPressed: () {
                editable.userUpdateTextEditingValue(
                  editable.textEditingValue
                      .replaced(range, spelling)
                      .copyWith(
                        selection: TextSelection.collapsed(
                          offset: range.start + spelling.length,
                        ),
                      ),
                  SelectionChangedCause.toolbar,
                );
                editable.hideToolbar();
              },
            ),
        ...editable.contextMenuButtonItems,
      ],
    );
  }

  @override
  Widget build(BuildContext context) => FieldMenuRegion(
    menu: widget.contextMenuBuilder ?? (_marked ? _menu : null),
    builder: widget.builder,
  );
}

/// Whether a text typed with [keyboardType] is prose to check: not an
/// address, a number or a person's name.
@internal
bool isProse(TextInputType? keyboardType) =>
    keyboardType == null ||
    keyboardType == TextInputType.text ||
    keyboardType == TextInputType.multiline;
