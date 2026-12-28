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
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(defaultTokens),
      locale: Locale(locale),
      supportedLocales: _languages.locales,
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

    for (final words in ['hello', 'n/a', '€ ', 'about, say.']) {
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

    testWidgets('takes full-width digits as plain ones', (tester) async {
      await enter(tester, decimals: 0);
      // An input method composes the digits, then commits them.
      for (final (text, composing) in [
        ('１', const TextRange(start: 0, end: 1)),
        ('１２', const TextRange(start: 0, end: 2)),
        ('１２', TextRange.empty),
      ]) {
        tester.testTextInput.updateEditingValue(
          TextEditingValue(
            text: text,
            selection: TextSelection.collapsed(offset: text.length),
            composing: composing,
          ),
        );
        await tester.pump();
      }
      expect(_text(tester), '12');
      expect(reported.last, 12);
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
