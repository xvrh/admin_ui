/// @docImport 'spell_check.dart';
library;

import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'severity.dart';
import 'spelling.dart';

/// A text controller that underlines the [misspelt] words of its text with a
/// wavy line in the danger colour. A [SpellCheck] around its field tells them.
///
/// Mix it into the controller of an app's own, such as one bound to a shared
/// document, for the kit's text fields to check what it holds; a controller
/// without it goes unchecked. [SpellingTextController] is a plain one.
mixin SpellingMarks on TextEditingController {
  List<TextRange> _misspelt = const [];

  /// The words of [text] to check: [spellingWords], less what the
  /// controller knows to be none, such as a variable of a template.
  Iterable<SpellingWord> wordsOf(String text) => spellingWords(text);

  /// Where the text has a word the spell check does not take, in order. As
  /// the text changes they follow it, until the next check says anew: one
  /// before or after what changed stays on its word, one it touched goes.
  List<TextRange> get misspelt => _misspelt;

  set misspelt(List<TextRange> misspelt) {
    if (listEquals(misspelt, _misspelt)) return;
    _misspelt = misspelt;
    notifyListeners();
  }

  @override
  set value(TextEditingValue value) {
    _misspelt = followEdit(_misspelt, text, value.text);
    super.value = value;
  }

  /// The text from [start] to [end], its misspelt words underlined: for a
  /// controller that styles its text itself to build its span from.
  @protected
  List<TextSpan> markedSpans(BuildContext context, int start, int end) {
    final style = TextStyle(
      decoration: TextDecoration.underline,
      decorationStyle: TextDecorationStyle.wavy,
      decorationColor: severityStyleOf(context, Severity.danger).accent,
    );
    final spans = <TextSpan>[];
    var cut = start;
    for (final range in _misspelt) {
      if (range.end <= cut || range.start >= end) continue;
      final from = max(range.start, cut);
      final to = min(range.end, end);
      if (from > cut) spans.add(TextSpan(text: text.substring(cut, from)));
      spans.add(TextSpan(text: text.substring(from, to), style: style));
      cut = to;
    }
    if (cut < end) spans.add(TextSpan(text: text.substring(cut, end)));
    return spans;
  }

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    // While an input method composes, the text is its own: no span is cut
    // through what it underlines.
    if (_misspelt.isEmpty || (withComposing && value.isComposingRangeValid)) {
      return super.buildTextSpan(
        context: context,
        style: style,
        withComposing: withComposing,
      );
    }
    return TextSpan(
      style: style,
      children: markedSpans(context, 0, text.length),
    );
  }
}

/// A [TextEditingController] whose misspelt words are underlined: what the
/// kit's text fields make for themselves. See [SpellingMarks].
class SpellingTextController({super.text})
    extends TextEditingController
    with SpellingMarks;
