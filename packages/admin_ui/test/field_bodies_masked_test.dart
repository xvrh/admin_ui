import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Drive a formatter the way a TextField would: from [before] to [after] with
/// the caret at [cursor] in the [after] string. Returns the reformatted result.
TextEditingValue _edit(
  MaskFormatter f,
  String before,
  String after,
  int cursor,
) {
  return f.formatEditUpdate(
    TextEditingValue(
      text: before,
      selection: TextSelection.collapsed(offset: before.length),
    ),
    TextEditingValue(
      text: after,
      selection: TextSelection.collapsed(offset: cursor),
    ),
  );
}

const _desktops = TargetPlatformVariant({
  TargetPlatform.macOS,
  TargetPlatform.windows,
});

TextEditingValue _value(WidgetTester tester) =>
    tester.state<EditableTextState>(find.byType(EditableText)).textEditingValue;

/// Puts [text] in place of what is selected, as the engine does with a key,
/// and waits for the undo history, which takes a new entry every half second.
Future<void> _type(WidgetTester tester, String text) async {
  for (final character in text.split('')) {
    final TextEditingValue(:text, :selection) = _value(tester);
    tester.testTextInput.updateEditingValue(
      TextEditingValue(
        text: text.replaceRange(selection.start, selection.end, character),
        selection: TextSelection.collapsed(offset: selection.start + 1),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
  }
}

Future<void> _undo(WidgetTester tester) async {
  final command = defaultTargetPlatform == TargetPlatform.macOS
      ? LogicalKeyboardKey.metaLeft
      : LogicalKeyboardKey.controlLeft;
  await tester.sendKeyDownEvent(command);
  await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
  await tester.sendKeyUpEvent(command);
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  group('apply / unmask', () {
    test('formats a raw payload through the mask', () {
      expect(
        MaskFormatter.apply(Masks.phoneUS, '5551234567'),
        '(555) 123-4567',
      );
      expect(MaskFormatter.apply(Masks.date, '12312024'), '12/31/2024');
      expect(
        MaskFormatter.apply(Masks.creditCard, '4242424242424242'),
        '4242 4242 4242 4242',
      );
    });

    test('drops characters that overflow the mask', () {
      expect(MaskFormatter.apply(Masks.time, '12345'), '12:34');
    });

    test('drops characters that do not fit the next slot', () {
      // Letters can't fill digit slots.
      expect(
        MaskFormatter.apply(Masks.phoneUS, '55ab5512345'),
        '(555) 512-345',
      );
    });

    test('honours literals via backslash escape', () {
      expect(MaskFormatter.apply(Masks.hexColor, 'ff8800'), '#ff8800');
      // A typed '#' is a literal that gets re-inserted, not a payload char.
      expect(MaskFormatter.apply(Masks.hexColor, '#ff8800'), '#ff8800');
    });

    test('mixed letter/digit mask', () {
      expect(MaskFormatter.apply('AAA-####', 'xyz1234'), 'xyz-1234');
    });

    test('unmask recovers the raw payload', () {
      expect(
        MaskFormatter.unmask(Masks.phoneUS, '(555) 123-4567'),
        '5551234567',
      );
      expect(MaskFormatter.unmask(Masks.hexColor, '#ff8800'), 'ff8800');
    });

    test('template renders tokens as fill characters', () {
      expect(MaskFormatter(Masks.phoneUS).template(), '(___) ___-____');
      expect(MaskFormatter(Masks.hexColor).template(), '#______');
    });
  });

  group('live editing', () {
    final phone = MaskFormatter(Masks.phoneUS);

    test('typing the first digit inserts the leading literal', () {
      final r = _edit(phone, '', '5', 1);
      expect(r.text, '(5');
      expect(r.selection.baseOffset, 2);
    });

    test('separator appears only once the next digit arrives', () {
      // Three digits: no dangling ") " yet.
      var r = _edit(phone, '(55', '(555', 4);
      expect(r.text, '(555');
      expect(r.selection.baseOffset, 4);
      // The fourth digit pulls in the ") " between the groups.
      r = _edit(phone, '(555', '(5556', 5);
      expect(r.text, '(555) 6');
      expect(r.selection.baseOffset, 7);
    });

    test('pasting a raw number reflows and lands the caret at the end', () {
      final r = _edit(phone, '', '5551234567', 10);
      expect(r.text, '(555) 123-4567');
      expect(r.selection.baseOffset, 14);
    });

    test(
      'inserting in the middle keeps the caret after the inserted digit',
      () {
        // "(555) 123-4567" with a 9 typed after the "(5" → caret was at 3.
        final r = _edit(phone, '(555) 123-4567', '(5955) 123-4567', 3);
        expect(r.text, '(595) 512-3456'); // 7 leftmost digits kept, rest reflow
        expect(r.selection.baseOffset, 3);
      },
    );

    test('deleting the last digit drops the now-trailing separator', () {
      // "12/3" → delete the 3 → "12" with the slash peeled off (not sticky).
      final date = MaskFormatter(Masks.date);
      final r = _edit(date, '12/3', '12/', 3);
      expect(r.text, '12');
      expect(r.selection.baseOffset, 2);
    });

    test('clearing to empty stays empty (no literals resurface)', () {
      final r = _edit(phone, '(5', '(', 1);
      expect(r.text, '');
      expect(r.selection.baseOffset, 0);
    });
  });

  group('on a desktop', () {
    /// Enters [field] with Tab, which selects all it holds.
    Future<TextEditingValue> enter(WidgetTester tester, Widget field) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(defaultTokens),
          home: Scaffold(body: field),
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump(const Duration(seconds: 1));
      final entered = _value(tester);
      expect(entered.text, isNotEmpty);
      expect(entered.selection.textInside(entered.text), entered.text);
      return entered;
    }

    /// An eager mask whose host keeps the value it is told.
    Widget time() {
      var value = '12:30';
      return StatefulBuilder(
        builder: (context, setState) => MaskedBody(
          mask: Masks.time,
          eager: true,
          value: value,
          onChanged: (v) => setState(() => value = v),
        ),
      );
    }

    for (final (name, field, typed) in [
      (
        'a mask',
        () => MaskedBody(
          mask: Masks.phoneUS,
          value: '(555) 123-4567',
          onChanged: (_) {},
        ),
        ['(7', '(75'],
      ),
      ('an eager mask', time, ['1', '14:', '14:3']),
    ]) {
      testWidgets('an undo in $name puts the text and its selection back', (
        tester,
      ) async {
        final values = [await enter(tester, field())];
        for (final text in typed) {
          await _type(
            tester,
            text.replaceAll(RegExp(r'\D'), '').characters.last,
          );
          expect(_value(tester).text, text);
          values.add(_value(tester));
        }
        for (final value in values.reversed.skip(1)) {
          await _undo(tester);
          expect(_value(tester), value);
        }
      }, variant: _desktops);
    }

    testWidgets('an undo in a date puts the text and its selection back', (
      tester,
    ) async {
      await enter(
        tester,
        MaskedDateField(value: DateTime(2026, 6, 18), onChanged: (_) {}),
      );
      void select(int start, int end) {
        tester
            .state<EditableTextState>(find.byType(EditableText))
            .userUpdateTextEditingValue(
              _value(tester).copyWith(
                selection: TextSelection(baseOffset: start, extentOffset: end),
              ),
              SelectionChangedCause.keyboard,
            );
      }

      select(3, 4);
      await _type(tester, '2');
      final whole = _value(tester);
      expect(whole.text, '06/28/2026');
      expect(whole.selection, const TextSelection.collapsed(offset: 4));
      select(0, 10);
      await _type(tester, '07');
      final part = _value(tester);
      expect(part.text, '07/');
      await _type(tester, '1');
      expect(_value(tester).text, '07/1');

      await _undo(tester);
      expect(_value(tester), part);
      await _undo(tester);
      await _undo(tester);
      expect(_value(tester), whole);
    }, variant: _desktops);

    for (final (granularity, digits) in [
      (DateGranularity.time, 4),
      (DateGranularity.date, 8),
    ]) {
      // The history keeps every state of slow presses, and some of fast ones.
      for (final pace in [60, 100, 200, 400, 600]) {
        testWidgets('undo in a ${granularity.name} puts back what Backspace '
            'took, a press every $pace ms', (tester) async {
          for (var presses = 1; presses <= digits; presses++) {
            final start = DateTime(2026, 6, 18, 14, 35);
            DateTime? value = start;
            final entered = await enter(
              tester,
              StatefulBuilder(
                key: ValueKey(presses),
                builder: (context, setState) => MaskedDateField(
                  value: value,
                  granularity: granularity,
                  onChanged: (v) => setState(() {
                    value = v;
                    // Emptied, or the date it showed, never another.
                    if (v == null) return;
                    if (granularity == DateGranularity.time) {
                      expect((v.hour, v.minute), (start.hour, start.minute));
                    } else {
                      expect(v, DateUtils.dateOnly(start));
                    }
                  }),
                ),
              ),
            );
            await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
            for (var i = 0; i < presses; i++) {
              await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
              await tester.pump(Duration(milliseconds: pace));
            }
            await tester.pump(const Duration(seconds: 1));
            // Each undo puts something back, until all is.
            var text = _value(tester).text;
            expect(text, isNot(entered.text));
            while (text != entered.text) {
              await _undo(tester);
              final before = text;
              text = _value(tester).text;
              expect(text.length, greaterThan(before.length));
              expect(entered.text, startsWith(text));
            }
            expect(value, isNotNull);
          }
        }, variant: _desktops);
      }
    }

    testWidgets('Backspace to a separator that shows early leaves the cursor '
        'after it', (tester) async {
      await enter(tester, time());
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pump();
      expect(
        _value(tester),
        const TextEditingValue(
          text: '12:',
          selection: TextSelection.collapsed(offset: 3),
        ),
      );
      await _type(tester, '45');
      expect(_value(tester).text, '12:45');
    }, variant: _desktops);

    testWidgets('a deleted separator stays deleted', (tester) async {
      await enter(tester, time());
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      for (final text in ['12:3', '12:', '1']) {
        await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
        await tester.pump();
        expect(_value(tester).text, text);
      }
      await _type(tester, '2');
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.delete);
      await tester.pump();
      expect(
        _value(tester),
        const TextEditingValue(
          text: '12',
          selection: TextSelection.collapsed(offset: 2),
        ),
      );
    }, variant: _desktops);
  });

  group('driven by the value', () {
    late StateSetter setState;
    Future<void> pump(WidgetTester tester, Widget Function() field) =>
        tester.pumpWidget(
          MaterialApp(
            theme: buildAppTheme(defaultTokens),
            home: Scaffold(
              body: StatefulBuilder(
                builder: (context, set) {
                  setState = set;
                  return field();
                },
              ),
            ),
          ),
        );

    testWidgets('its text is written anew under another mask', (tester) async {
      for (final (before, after, value, shown) in [
        (
          MaskFormatter('#### #### #### ####'),
          MaskFormatter('#### ###### #####'),
          '3782 8224 6310 005',
          '3782 822463 10005',
        ),
        (
          MaskFormatter(Masks.phoneUS),
          MaskFormatter('## ## ## ## ##'),
          '(555) 123-4567',
          '55 51 23 45 67',
        ),
        (
          MaskFormatter(Masks.time),
          MaskFormatter(Masks.time, eager: true),
          '12',
          '12:',
        ),
        (
          MaskFormatter(Masks.time, eager: true),
          MaskFormatter(Masks.time),
          '12:',
          '12',
        ),
      ]) {
        for (final custom in [false, true]) {
          var formatter = before;
          await pump(
            tester,
            () => MaskedBody(
              key: ValueKey((after, custom)),
              mask: formatter.mask,
              eager: formatter.eager,
              formatter: custom ? formatter : null,
              value: value,
              onChanged: (_) {},
            ),
          );
          expect(_value(tester).text, value);
          setState(() => formatter = after);
          await tester.pump();
          expect(_value(tester).text, shown, reason: 'custom: $custom');
        }
      }
    });

    for (final (name, typed, mask, stored, shown) in [
      (
        'the mask follows the digits typed',
        '12345678000195',
        (String text) => MaskFormatter.unmask('#' * 14, text).length > 11
            ? '##.###.###/####-##'
            : '###.###.###-###',
        (String text) => text,
        '12.345.678/0001-95',
      ),
      (
        'the mask follows the bare digits the app keeps',
        '12345678000195',
        (String text) =>
            text.length > 11 ? '##.###.###/####-##' : '###.###.###-###',
        (String text) => text.replaceAll(RegExp('[^0-9]'), ''),
        '12.345.678/0001-95',
      ),
      (
        'the app keeps it in upper case',
        'abc123',
        (String text) => 'AAA-###',
        (String text) => text.toUpperCase(),
        'ABC-123',
      ),
    ]) {
      testWidgets('typing goes on after its text as $name', (tester) async {
        var value = '';
        await pump(
          tester,
          () => MaskedBody(
            mask: mask(value),
            value: value,
            onChanged: (v) => setState(() => value = stored(v)),
          ),
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        for (final key in typed.split('')) {
          await _type(tester, key);
          await tester.pump();
        }
        expect(
          _value(tester),
          TextEditingValue(
            text: shown,
            selection: TextSelection.collapsed(offset: shown.length),
          ),
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
        await tester.pump();
        expect(_value(tester).text, shown.substring(0, shown.length - 1));
      }, variant: _desktops);
    }

    testWidgets('its cursor stays under a mask that writes the same text', (
      tester,
    ) async {
      var value = '12';
      var eager = true;
      await pump(
        tester,
        () => MaskedBody(
          mask: Masks.time,
          eager: eager,
          value: value,
          onChanged: (v) => setState(() => value = v),
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.delete);
      await tester.pump();
      const shown = TextEditingValue(
        text: '12',
        selection: TextSelection.collapsed(offset: 2),
      );
      expect(_value(tester), shown);
      setState(() => eager = false);
      await tester.pump();
      expect(_value(tester), shown);
    }, variant: _desktops);

    for (final (name, stored, formatter) in [
      ('formatted', (String text) => text, () => null),
      (
        'formatted, under a formatter made at each build',
        (String text) => text,
        () => MaskFormatter(Masks.phoneUS, eager: true),
      ),
      (
        'as bare digits',
        (String text) => MaskFormatter.unmask(Masks.phoneUS, text),
        () => null,
      ),
    ]) {
      testWidgets('Backspace in an eager mask whose text is kept $name leaves '
          'the cursor at the end', (tester) async {
        var value = stored('(555) 1');
        await pump(
          tester,
          () => MaskedBody(
            mask: Masks.phoneUS,
            eager: true,
            formatter: formatter(),
            value: value,
            onChanged: (v) => setState(() => value = stored(v)),
          ),
        );
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        for (final text in ['(555) ', '(555', '(55']) {
          await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
          await tester.pump();
          expect(
            _value(tester),
            TextEditingValue(
              text: text,
              selection: TextSelection.collapsed(offset: text.length),
            ),
          );
        }
        await _type(tester, '9');
        expect(_value(tester).text, '(559) ');
        // A separator that is deleted stays so.
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.sendKeyEvent(LogicalKeyboardKey.delete);
        await tester.pump();
        expect(
          _value(tester),
          const TextEditingValue(
            text: '(559',
            selection: TextSelection.collapsed(offset: 4),
          ),
        );
      }, variant: _desktops);
    }
  });

  group('eager separators', () {
    final time = MaskFormatter(Masks.time, eager: true);

    test(
      'completing a group reveals the separator with the caret after it',
      () {
        final r = _edit(time, '1', '15', 2);
        expect(r.text, '15:');
        expect(r.selection.baseOffset, 3);
      },
    );

    test('apply eagerly trails the separator at a group boundary', () {
      expect(MaskFormatter.apply(Masks.time, '15', eager: true), '15:');
      expect(MaskFormatter.apply(Masks.phoneUS, '555', eager: true), '(555) ');
    });

    test('a mid-group value gets no trailing separator', () {
      final r = _edit(time, '1', '1', 1);
      expect(r.text, '1');
    });

    test('backspacing the eager separator deletes the digit before it', () {
      // "15:" → backspace → "1": the auto colon isn't independently deletable,
      // so it eats the "5" rather than just dropping the colon (which would
      // leave "15" looking unchanged) or trapping the caret on the colon.
      final r = _edit(time, '15:', '15', 2);
      expect(r.text, '1');
      expect(r.selection.baseOffset, 1);
    });

    test('backspacing to the separator leaves it', () {
      final r = _edit(time, '15:3', '15:', 3);
      expect(r.text, '15:');
      expect(r.selection.baseOffset, 3);
    });

    test('backspacing a separator mid-string deletes the digit before it', () {
      // Caret just after the colon → the "5" is eaten (rest reflows), rather
      // than the colon getting re-inserted and the caret trapped on it.
      final r = _edit(time, '15:30', '1530', 2);
      expect(r.text, '13:0');
      expect(r.selection.baseOffset, 1);
    });

    test('typing past the separator fills the next group', () {
      final r = _edit(time, '15:', '15:3', 4);
      expect(r.text, '15:3');
      expect(r.selection.baseOffset, 4);
    });
  });

  group('ghost mask overlay', () {
    String? ghostOf(WidgetTester tester) {
      for (final rt in tester.widgetList<RichText>(find.byType(RichText))) {
        final s = rt.text.toPlainText();
        if (s.contains('_')) return s;
      }
      return null;
    }

    testWidgets('shows the full template when empty', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: MaskedBody(mask: Masks.date, ghostMask: true)),
        ),
      );
      expect(ghostOf(tester), '__/__/____');
    });

    testWidgets('keeps the field its own rounded, filled chrome', (
      tester,
    ) async {
      // Regression: the chrome must come from the TextField itself (rounded
      // OutlineInputBorder + fill), not a square wrapper that clips the corners.
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: MaskedBody(mask: Masks.date, ghostMask: true)),
        ),
      );
      final deco = tester.widget<TextField>(find.byType(TextField)).decoration!;
      expect(deco.filled, isTrue);
      expect(deco.border, isA<OutlineInputBorder>());
    });

    testWidgets('draws no outline over the field, at rest or focused', (
      tester,
    ) async {
      final focus = FocusNode();
      addTearDown(focus.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MaskedBody(
              mask: Masks.date,
              focusNode: focus,
              onChanged: (_) {},
              ghostMask: true,
            ),
          ),
        ),
      );
      // The field's own decorator comes first, the ghost's over it.
      final ghost = find.byType(InputDecorator).last;
      final noLine = paints
        ..everything((method, arguments) {
          if (method != #drawRRect &&
              method != #drawDRRect &&
              method != #drawPath) {
            return true;
          }
          return (arguments.last as Paint).color.a == 0;
        });

      expect(tester.renderObject(ghost), noLine);

      focus.requestFocus();
      await tester.pumpAndSettle();
      expect(tester.renderObject(ghost), noLine);
    });

    testWidgets('renders typed value plus the remaining ghost suffix', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: MaskedBody(mask: Masks.date, value: '12', ghostMask: true),
          ),
        ),
      );
      // Typed "12" then the grey "/__/____" tail — same paragraph, aligned.
      expect(ghostOf(tester), '12/__/____');
    });
  });
}
