import 'package:admin_ui/admin_ui.dart';
import 'package:admin_ui/l10n/ar.dart';
import 'package:admin_ui/l10n/de.dart';
import 'package:admin_ui/l10n/fr.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// A field that takes certain characters only drops the others. On a desktop
// Tab selects all a field holds, and a key it does not take, pressed by
// mistake, must not delete that.

const _languages = AdminLanguages([adminEn, adminFr, adminDe, adminAr]);

const _desktops = TargetPlatformVariant({
  TargetPlatform.macOS,
  TargetPlatform.windows,
});

Future<void> _pump(
  WidgetTester tester,
  Widget field, {
  String locale = 'en',
}) async {
  final [language, ...country] = locale.split('_');
  final full = Locale(language, country.firstOrNull);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(defaultTokens),
      locale: full,
      supportedLocales: [full, ..._languages.locales],
      localizationsDelegates: _languages.delegates,
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(width: 360, child: field),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// The text field with the keyboard.
EditableTextState _field(WidgetTester tester) => tester
    .stateList<EditableTextState>(find.byType(EditableText))
    .singleWhere((state) => state.widget.focusNode.hasFocus);

String _text(WidgetTester tester) => _field(tester).textEditingValue.text;

Future<void> _tab(WidgetTester tester) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  await tester.pumpAndSettle();
}

/// Puts [text] in place of what is selected, as the engine does with a key.
Future<void> _type(WidgetTester tester, String text) async {
  for (final character in text.split('')) {
    final TextEditingValue(:text, :selection) = _field(tester).textEditingValue;
    tester.testTextInput.updateEditingValue(
      TextEditingValue(
        text: text.replaceRange(selection.start, selection.end, character),
        selection: TextSelection.collapsed(offset: selection.start + 1),
      ),
    );
    await tester.pump();
  }
}

/// Pastes [text] in place of what is selected.
Future<void> _paste(WidgetTester tester, String text) async {
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async => call.method == 'Clipboard.getData' ? {'text': text} : null,
  );
  await _field(tester).pasteText(SelectionChangedCause.keyboard);
  await tester.pump();
}

/// Composes [text] in place of what is selected, as an input method does: each
/// character is added to the ones before it, and all are committed at the end.
Future<void> _compose(WidgetTester tester, String text) async {
  final TextEditingValue(text: before, :selection) = _field(tester)
      .textEditingValue;
  for (var length = 1; length <= text.length; length++) {
    final end = selection.start + length;
    final composed = TextEditingValue(
      text: before.replaceRange(
        selection.start,
        selection.end,
        text.substring(0, length),
      ),
      selection: TextSelection.collapsed(offset: end),
      composing: TextRange(start: selection.start, end: end),
    );
    tester.testTextInput.updateEditingValue(composed);
    await tester.pump();
    final value = _field(tester).textEditingValue;
    expect(value.composing, composed.composing);
    expect(value.selection, composed.selection);
  }
  tester.testTextInput.updateEditingValue(
    _field(tester).textEditingValue.copyWith(composing: TextRange.empty),
  );
  await tester.pump();
}

void _select(WidgetTester tester, int start, int end) {
  _field(tester).userUpdateTextEditingValue(
    _field(tester).textEditingValue.copyWith(
      selection: TextSelection(baseOffset: start, extentOffset: end),
    ),
    SelectionChangedCause.keyboard,
  );
}

void main() {
  group('a number', () {
    late List<num?> reported;
    setUp(() => reported = []);

    /// A number field entered with Tab, which selects [initial].
    Future<void> enter(
      WidgetTester tester, {
      num? initial = 1499,
      int decimals = 2,
      num? min,
      String locale = 'en',
    }) async {
      num? value = initial;
      await _pump(
        tester,
        locale: locale,
        StatefulBuilder(
          builder: (context, setState) => NumberBody(
            value: value,
            decimals: decimals,
            min: min,
            onChanged: (v) => setState(() {
              reported.add(v);
              value = v;
            }),
          ),
        ),
      );
      await _tab(tester);
      final entered = _field(tester).textEditingValue;
      expect(entered.selection.textInside(entered.text), entered.text);
    }

    for (final stray in ['a', '€', ' ', 'é', '٪', '๑']) {
      testWidgets('selected, stays as it is under "$stray"', (tester) async {
        await enter(tester);
        final before = _field(tester).textEditingValue;
        await _type(tester, stray);
        expect(_field(tester).textEditingValue, before);
        await _tab(tester);
        expect(reported, isEmpty);

        // Still selected, a digit replaces it.
        await enter(tester);
        await _type(tester, '${stray}7');
        expect(_text(tester), '7');
        expect(reported, [7]);
      }, variant: _desktops);
    }

    testWidgets('selected, stays under a space where one groups thousands', (
      tester,
    ) async {
      await enter(tester, locale: 'fr');
      final before = _field(tester).textEditingValue;
      await _type(tester, ' ');
      expect(_field(tester).textEditingValue, before);
      expect(reported, isEmpty);
      await _type(tester, '1 234');
      expect(_text(tester), '1 234');
      expect(reported.last, 1234);
    }, variant: _desktops);

    testWidgets('keeps the cursor where it is under a letter', (tester) async {
      await enter(tester, initial: 1234, decimals: 0);
      _select(tester, 1, 1);
      await _type(tester, 'a');
      expect(
        _field(tester).textEditingValue,
        const TextEditingValue(
          text: '1,234',
          selection: TextSelection.collapsed(offset: 1),
        ),
      );
      _select(tester, 2, 4);
      await _type(tester, 'a');
      expect(
        _field(tester).textEditingValue,
        const TextEditingValue(
          text: '1,234',
          selection: TextSelection(baseOffset: 2, extentOffset: 4),
        ),
      );
      expect(reported, isEmpty);
    }, variant: _desktops);

    testWidgets('is left by a click and a letter as it was', (tester) async {
      await enter(tester);
      await tester.tap(find.byType(NumberBody), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      _field(tester).selectAll(SelectionChangedCause.keyboard);
      await _type(tester, 'a');
      expect(_text(tester), '1,499.00');
      expect(reported, isEmpty);
    }, variant: _desktops);

    for (final words in [
      'hello',
      'n/a',
      '€ ',
      'about, say.',
      // Two numbers, or one written another way: joined, their digits would
      // be a third.
      '12 of 15',
      '1e5',
      '1.5E+03',
      '12:30',
      '12/15',
      '12–15',
      '12€50',
      r'$12 and $15',
      '3\t12.50',
      '12.50\t3',
      '1\t250',
      '12 15',
      '12, 500',
      '12  500',
      "5'10",
      '10 20 30',
      '1250 500',
      '100 20 300',
      '1.5 250',
      '0 500',
      '12. 50',
      '1½',
      '10²',
      // Negative in accounts.
      '(1,234.50)',
      r'$ (5.00)',
      '（5）',
      // A minus, or a dash between a word and a number.
      'Total – 12.50',
      'Total - 12.50',
      '—',
    ]) {
      testWidgets('selected, stays under a paste of "$words"', (tester) async {
        await enter(tester);
        await _paste(tester, words);
        expect(_text(tester), '1,499.00');
        expect(reported, isEmpty);
      }, variant: _desktops);
    }

    for (final (locale, pasted, shown) in [
      ('en', r'$1,234.50', '1,234.50'),
      ('en', '1234.5 USD', '1234.5'),
      ('fr', '1 234,50 €', '1 234,50'),
      ('fr', '1\u202F234,50\u00A0€', '1\u202F234,50'),
      ('de', '1.234,50 €', '1.234,50'),
      ('de', '€ 1.234,50', '1.234,50'),
      // Thousands grouped as another language does.
      ('en', '1 234.50', '1234.50'),
      ('en', 'CHF 1’234.50', '1234.50'),
    ]) {
      testWidgets('$locale: selected, gives way to a pasted "$pasted"', (
        tester,
      ) async {
        await enter(tester, locale: locale);
        await _paste(tester, pasted);
        expect(_text(tester), shown);
        expect(reported, [1234.5]);
      }, variant: _desktops);
    }

    for (final (locale, pasted, shown, value) in [
      // The dot of a word is no decimal point.
      ('en', 'Rs. 500', '500', 500),
      ('en', 'Rs.500', '500', 500),
      ('en', 'S/.500', '500', 500),
      ('en', 'रु. 1,250', '1,250', 1250),
      ('en', 'U.S. 500', '500', 500),
      ('en', 'approx. .5', '.5', .5),
      ('en', r'$ 500.', '500.', 500),
      ('en', '500 kr.', '500', 500),
      ('en', '5.', '5.', 5),
      ('fr', 'No. 5', '5', 5),
      ('de', 'Nr. 5', '5', 5),
      ('de_CH', 'Fr. 50', '50', 50),
      // A dash in front of a number is a minus.
      ('en', '–12.50', '-12.50', -12.5),
      ('en', '—5', '-5', -5),
      ('en', '– 5', '-5', -5),
      ('en', r'–$5', '-5', -5),
      ('en', r'$ – 5', '-5', -5),
      ('en', 'Total: ‑5', '-5', -5),
      ('ar_EG', '–٣٫٥', '-٣٫٥', -3.5),
      ('de', '1.250,– €', '1.250,', 1250),
      // A dash within a word is no minus.
      ('en', 'Paris–Lyon 45', '45', 45),
      ('en', 'Wi‑Fi 45', '45', 45),
      ('en', 'T-shirt 25', '25', 25),
      ('en', 'दिल्ली–मुंबई 45', '45', 45),
      ('en', 'T-shirt –5', '-5', -5),
      // Thousands grouped as other languages do.
      ('en', '1 000 000', '1000000', 1000000),
      ('en', '12 34 567.50', '1234567.50', 1234567.5),
      ('en', '1\u2009234.50', '1234.50', 1234.5),
      ('en', '1\u202F234.50', '1234.50', 1234.5),
      ('en_IN', '₹12,34,567.50', '12,34,567.50', 1234567.5),
      ('fr', '1\u2009234,50 €', '1\u2009234,50', 1234.5),
      ('de_CH', '1,234.50', '1234.50', 1234.5),
      ('en', 'Price (net) 5', '5', 5),
      ('en', '5 m²', '5', 5),
    ]) {
      testWidgets('$locale: selected, gives way to a pasted "$pasted" as '
          '$value', (tester) async {
        await enter(tester, locale: locale);
        await _paste(tester, pasted);
        expect(_text(tester), shown);
        expect(reported, [value]);
      }, variant: _desktops);
    }

    for (final (locale, pasted) in [
      ('fr', '100, 200'),
      ('de', '12, 15'),
      ('de', '1 234,50\t2'),
      ('de_CH', '12,50'),
      ('ar_EG', '٣,٥'),
    ]) {
      testWidgets('$locale: selected, stays under a paste of "$pasted"', (
        tester,
      ) async {
        await enter(tester, locale: locale);
        final before = _field(tester).textEditingValue;
        await _paste(tester, pasted);
        expect(_field(tester).textEditingValue, before);
        expect(reported, isEmpty);
      }, variant: _desktops);
    }

    testWidgets('keeps its decimals under a paste over the rest', (
      tester,
    ) async {
      await enter(tester);
      _select(tester, 0, 5);
      await _paste(tester, '250 USD');
      expect(_text(tester), '250.00');
      expect(reported, [250]);
    }, variant: _desktops);

    testWidgets('selected, gives way to a minus, a decimal separator of the '
        'locale and a digit', (tester) async {
      for (final (locale, typed, value) in [
        ('en', '-5', -5),
        ('en', '.5', .5),
        ('fr', ',5', .5),
        ('fr', '-2,5', -2.5),
        ('de', ',25', .25),
      ]) {
        await enter(tester, locale: locale);
        await _type(tester, typed);
        expect(_text(tester), typed);
        expect(reported.last, value, reason: '$locale $typed');
        reported.clear();
      }
    }, variant: _desktops);

    testWidgets('selected, stays under a minus or a separator it does not '
        'take', (tester) async {
      await enter(tester, decimals: 0, min: 0);
      await _type(tester, '-');
      await _type(tester, '.');
      await _paste(tester, '-5');
      await _paste(tester, '–5');
      await _paste(tester, '12.50');
      expect(_text(tester), '1,499');
      expect(reported, isEmpty);
    }, variant: _desktops);

    testWidgets('is deleted, whole or in part', (tester) async {
      await enter(tester, initial: 1234, decimals: 0);
      _select(tester, 4, 5);
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pump();
      expect(_text(tester), '1,23');
      _field(tester).selectAll(SelectionChangedCause.keyboard);
      await tester.sendKeyEvent(LogicalKeyboardKey.delete);
      await tester.pump();
      expect(_text(tester), '');
      expect(reported.last, isNull);
    }, variant: _desktops);

    // What an input method types in its full-width mode, and an Arabic
    // keyboard: dropped, a separator or a minus would leave another number.
    for (final (locale, text, shown, value) in [
      ('en', '１２', '12', 12),
      ('en', '１２．５０', '12.50', 12.5),
      ('en', '１，２３４．５０', '1,234.50', 1234.5),
      ('en', '－５', '-5', -5),
      ('en', '٣٫٥', '3.5', 3.5),
      ('fr', '１２，５０', '12,50', 12.5),
      ('fr', '１２．５０', '12.50', 12.5),
      ('fr', '١٬٢٣٤٫٥', '1\u202F234,5', 1234.5),
      ('de', '１．２３４，５０', '1.234,50', 1234.5),
      ('de', '－٣٫٥', '-3,5', -3.5),
      ('ar', '١٬٢٣٤٫٥', '1,234.5', 1234.5),
      ('ar', '－１２．５', '-12.5', -12.5),
      ('ar_EG', '١٬٢٣٤٫٥', '١٬٢٣٤٫٥', 1234.5),
      ('ar_EG', '－１２．５', '-12.5', -12.5),
    ]) {
      testWidgets('$locale: selected, gives way to $text typed, pasted or '
          'composed', (tester) async {
        for (final put in [_type, _paste, _compose]) {
          reported.clear();
          await enter(tester, locale: locale);
          await put(tester, text);
          expect(_text(tester), shown);
          expect(reported.last, value);
        }
      }, variant: _desktops);
    }

    testWidgets('selected, stays under a full-width minus or decimal point it '
        'does not take', (tester) async {
      await enter(tester, decimals: 0, min: 0);
      await _paste(tester, '－５');
      await _paste(tester, '１２．５０');
      expect(_text(tester), '1,499');
      expect(reported, isEmpty);
    }, variant: _desktops);
  });

  group('a masked text', () {
    late List<String> reported;
    setUp(() => reported = []);

    Future<void> enter(
      WidgetTester tester, {
      String mask = Masks.phoneUS,
      String value = '(555) 123-4567',
    }) async {
      await _pump(
        tester,
        MaskedBody(mask: mask, value: value, onChanged: reported.add),
      );
      await _tab(tester);
      final entered = _field(tester).textEditingValue;
      expect(entered.selection.textInside(entered.text), value);
    }

    testWidgets('selected, whole or in part, stays under a character no slot '
        'takes', (tester) async {
      await enter(tester);
      final whole = _field(tester).textEditingValue;
      await _type(tester, 'a');
      await _type(tester, '-');
      await _paste(tester, 'none');
      expect(_field(tester).textEditingValue, whole);

      _select(tester, 6, 9);
      final part = _field(tester).textEditingValue;
      await _type(tester, 'a');
      expect(_field(tester).textEditingValue, part);
      expect(reported, isEmpty);

      await _type(tester, '9');
      expect(_text(tester), '(555) 945-67');
      _field(tester).selectAll(SelectionChangedCause.keyboard);
      await _type(tester, '9');
      expect(_text(tester), '(9');
    }, variant: _desktops);

    testWidgets('of letters and digits stays under a digit where a letter '
        'goes', (tester) async {
      await enter(tester, mask: 'AA-##', value: 'xy-12');
      await _type(tester, '7');
      expect(_text(tester), 'xy-12');
      await _type(tester, 'z');
      expect(_text(tester), 'z');
    }, variant: _desktops);

    testWidgets('is still deleted', (tester) async {
      await enter(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pump();
      expect(_text(tester), '');
      expect(reported, ['']);
    }, variant: _desktops);
  });

  group('a date', () {
    late List<DateTime?> reported;
    setUp(() => reported = []);
    final day = DateTime(2026, 6, 18);

    testWidgets('selected in its one field, stays under a letter', (
      tester,
    ) async {
      await _pump(tester, MaskedDateField(value: day, onChanged: reported.add));
      await _tab(tester);
      await _type(tester, 'a');
      expect(_text(tester), '06/18/2026');
      await _tab(tester);
      expect(reported, isEmpty, reason: 'an optional date was cleared');
    }, variant: _desktops);

    testWidgets('in cells, stays under a letter', (tester) async {
      await _pump(tester, DateBody(value: day, onChanged: reported.add));
      await tester.tap(find.byType(DateBody), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      await tester.tap(
        find.byType(EditableText).at(1),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      final before = _field(tester).textEditingValue;
      expect(before.text, '18');
      await _type(tester, 'a');
      expect(_field(tester).textEditingValue, before);
      expect(reported, isEmpty);

      await _type(tester, '20');
      expect(reported.last, DateTime(2026, 6, 20));
    }, variant: _desktops);
  });

  testWidgets('a one-time code, selected, stays under a letter', (
    tester,
  ) async {
    await _pump(
      tester,
      OneTimeCodeForm(
        onSubmit: (_, {required remember, required isRecoveryCode}) {},
      ),
    );
    await _type(tester, '123456');
    _field(tester).selectAll(SelectionChangedCause.keyboard);
    final before = _field(tester).textEditingValue;
    await _type(tester, 'a');
    expect(_field(tester).textEditingValue, before);
    await _type(tester, '7');
    expect(_text(tester), '7');
  }, variant: _desktops);
}
