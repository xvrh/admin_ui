import 'package:admin_ui/admin_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'date_field.dart' as date;

Object? _captured = #unset;

Widget _host({
  String locale = 'en_US',
  DateGranularity granularity = DateGranularity.date,
  DateTime? initial,
}) {
  _captured = #unset;
  return MaterialApp(
    locale: Locale(locale.split('_').first),
    supportedLocales: [Locale(locale.split('_').first)],
    home: Scaffold(
      body: MaskedDateField(
        value: initial,
        granularity: granularity,
        locale: locale,
        onChanged: (v) => _captured = v,
      ),
    ),
  );
}

// A single enterText replaces the whole value — i.e. behaves like a paste.
Future<void> _type(WidgetTester tester, String s) async {
  await tester.enterText(find.byType(TextField), s);
  await tester.pump();
}

// Append one character at a time onto the current text, so the formatter sees
// each keystroke as a +1 edit (real typing, which triggers per-segment clamp).
Future<void> _typeEach(WidgetTester tester, String chars) async {
  for (final ch in chars.split('')) {
    final cur = tester
        .widget<TextField>(find.byType(TextField))
        .controller!
        .text;
    await tester.enterText(find.byType(TextField), cur + ch);
    await tester.pump();
  }
}

/// Double-clicks the part of the text at [offset], which selects it.
Future<void> _doubleClick(WidgetTester tester, int offset) async {
  final text = tester
      .state<EditableTextState>(find.byType(EditableText))
      .renderEditable;
  final at = text.localToGlobal(
    text.getLocalRectForCaret(TextPosition(offset: offset)).center,
  );
  for (var i = 0; i < 2; i++) {
    await tester.tapAt(at, kind: .mouse);
    await tester.pump(const Duration(milliseconds: 50));
  }
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  setUpAll(initializeDateFormatting);

  testWidgets('US order parses typed digits as M/D/Y', (tester) async {
    await tester.pumpWidget(_host(locale: 'en_US'));
    await _type(tester, '06182026');
    expect(_captured, DateTime(2026, 6, 18));
  });

  testWidgets('UK order: an unambiguous date stays D/M/Y', (tester) async {
    await tester.pumpWidget(_host(locale: 'en_GB'));
    await _type(tester, '01022026'); // 01 Feb 2026
    expect(_captured, DateTime(2026, 2, 1));
  });

  testWidgets('US order: the same digits read as M/D/Y', (tester) async {
    await tester.pumpWidget(_host(locale: 'en_US'));
    await _type(tester, '01022026'); // Jan 2 2026
    expect(_captured, DateTime(2026, 1, 2));
  });

  testWidgets('an ISO paste into a US field still lands correctly', (
    tester,
  ) async {
    await tester.pumpWidget(_host(locale: 'en_US'));
    await _type(tester, '2026-06-18'); // separators stripped → 20260618
    expect(_captured, DateTime(2026, 6, 18));
  });

  testWidgets('a partial value never emits a date', (tester) async {
    await tester.pumpWidget(_host(locale: 'en_US'));
    await _type(tester, '0618'); // incomplete
    expect(_captured, anyOf(equals(#unset), isNull)); // never a half-baked date
  });

  testWidgets('emptying the field emits null', (tester) async {
    await tester.pumpWidget(
      _host(locale: 'en_US', initial: DateTime(2026, 1, 1)),
    );
    await _type(tester, '');
    expect(_captured, isNull);
  });

  testWidgets('Feb 30 is no date, not the 28th', (tester) async {
    await tester.pumpWidget(_host(locale: 'en_US'));
    await _typeEach(tester, '02302026');
    expect(_captured, #unset);
  });

  testWidgets('date & time parses both halves', (tester) async {
    await tester.pumpWidget(
      _host(locale: 'en_US', granularity: DateGranularity.dateTime),
    );
    await _type(tester, '061820261430');
    expect(_captured, DateTime(2026, 6, 18, 14, 30));
  });

  testWidgets('typing an over-max month clamps live (99 → 12)', (tester) async {
    await tester.pumpWidget(_host(locale: 'en_US'));
    await _typeEach(tester, '99');
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, startsWith('12'));
  });

  testWidgets('typing an over-max day clamps live (US: 99 → 31)', (
    tester,
  ) async {
    await tester.pumpWidget(_host(locale: 'en_US'));
    await _typeEach(tester, '0699'); // month 06, day 99 → 31
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, startsWith('06/31'));
  });

  for (final (locale, text, parts) in [
    (
      'en_US',
      '06/15/2026 14:30',
      [
        (0, '07', DateTime(2026, 7, 15, 14, 30)),
        (3, '28', DateTime(2026, 6, 28, 14, 30)),
        (6, '2027', DateTime(2027, 6, 15, 14, 30)),
      ],
    ),
    (
      'en_GB',
      '15/06/2026 14:30',
      [
        (0, '07', DateTime(2026, 6, 7, 14, 30)),
        (0, '28', DateTime(2026, 6, 28, 14, 30)),
        (3, '12', DateTime(2026, 12, 15, 14, 30)),
      ],
    ),
    (
      'ja',
      '2026/06/15 14:30',
      [
        (0, '2027', DateTime(2027, 6, 15, 14, 30)),
        (5, '11', DateTime(2026, 11, 15, 14, 30)),
        (8, '31', DateTime(2026, 6, 30, 14, 30)),
      ],
    ),
  ]) {
    testWidgets('a part double-clicked and typed over leaves the others as '
        'they are, in $locale', (tester) async {
      for (final time in [false, true]) {
        for (final (offset, typed, expected) in parts) {
          await date.openDate(
            tester,
            date.DateHost(
              key: UniqueKey(),
              initial: DateTime(2026, 6, 15, 14, 30),
              editor: DateEditorStyle.inline,
              granularity: time
                  ? DateGranularity.dateTime
                  : DateGranularity.date,
              locale: locale,
            ),
          );
          await _doubleClick(tester, offset + 1);
          final selection = date.focusedText(tester).textEditingValue.selection;
          final end = offset + typed.length;
          expect(
            (selection.start, selection.end),
            (offset, end),
            reason: text.substring(offset, end),
          );
          await date.typeKeys(tester, typed);
          final field = date.hostOf(tester);
          // No June has a 31st.
          if (typed == '31') {
            expect(field.reported, isEmpty);
            expect(field.invalid, isNotNull);
          } else {
            expect(field.reported, [
              if (time) expected else DateUtils.dateOnly(expected),
            ]);
            expect(field.invalid, isNull);
          }
          final shown = date.shownIn(tester).single;
          expect(shown, startsWith(text.substring(0, offset) + typed));
          expect(shown, contains(text.substring(end, 10)));
          expect(shown, endsWith(time ? '14:30' : text.substring(end, 10)));
        }
      }
    }, variant: date.desktop);
  }

  testWidgets('a part too great is clamped where others follow it', (
    tester,
  ) async {
    await date.openDate(
      tester,
      date.DateHost(
        initial: DateTime(2026, 6, 15),
        editor: DateEditorStyle.inline,
      ),
    );
    for (final (typed, expected) in [
      ('99', '12/15/2026'),
      ('00', '01/15/2026'),
    ]) {
      await _doubleClick(tester, 1);
      await date.typeKeys(tester, typed);
      expect(date.shownIn(tester), [expected]);
    }
  }, variant: date.desktop);

  testWidgets('an hour typed before another one is no error on the way', (
    tester,
  ) async {
    await date.openDate(
      tester,
      date.DateHost(
        initial: DateTime(2026, 6, 15, 9),
        editor: DateEditorStyle.inline,
        granularity: DateGranularity.dateTime,
      ),
    );
    await date.selectCell(tester);
    final text = date.focusedText(tester);
    text.updateEditingValue(
      text.textEditingValue.copyWith(
        selection: const TextSelection.collapsed(offset: 12),
      ),
    );
    for (final key in ['2', '1']) {
      await date.typeKeys(tester, key);
      expect(date.hostOf(tester).invalid, isNull, reason: key);
    }
    expect(date.hostOf(tester).value!.hour, 21);
  }, variant: date.desktop);

  testWidgets('single-digit parts: "1/1/2000" enters Jan 1 (separator pads)', (
    tester,
  ) async {
    await tester.pumpWidget(_host(locale: 'en_US'));
    await _typeEach(tester, '1/1/2000');
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, '01/01/2000');
    expect(_captured, DateTime(2000, 1, 1));
  });

  testWidgets('a paste is not clamped, so cross-format detection still works', (
    tester,
  ) async {
    await tester.pumpWidget(_host(locale: 'en_US'));
    // 20 as a first segment would clamp to 12 if treated as typing; as a paste
    // it must survive so ISO order is detected.
    await _type(tester, '20260618');
    expect(_captured, DateTime(2026, 6, 18));
  });

  for (final (granularity, start, end, pasted, shown, Object captured) in [
    (DateGranularity.date, 0, 5, '07/04', '07/04/2026', DateTime(2026, 7, 4)),
    (
      DateGranularity.date,
      3,
      10,
      '19/2027',
      '06/19/2027',
      DateTime(2027, 6, 19),
    ),
    (DateGranularity.time, 2, 5, ':15', '14:15', DateTime(2026, 6, 18, 14, 15)),
    // No month of the calendar.
    (DateGranularity.date, 0, 5, '99/04', '06/18/2026', #unset),
  ]) {
    testWidgets('"$pasted" pasted from $start to $end of a ${granularity.name} '
        'gives $shown', (tester) async {
      await tester.pumpWidget(
        _host(granularity: granularity, initial: DateTime(2026, 6, 18, 14, 35)),
      );
      final field = find.byType(EditableText);
      await tester.showKeyboard(field);
      final controller = tester.widget<EditableText>(field).controller;
      final text = controller.text;
      tester.testTextInput.updateEditingValue(
        TextEditingValue(
          text: text,
          selection: TextSelection(baseOffset: start, extentOffset: end),
        ),
      );
      tester.testTextInput.updateEditingValue(
        TextEditingValue(
          text: text.replaceRange(start, end, pasted),
          selection: TextSelection.collapsed(offset: start + pasted.length),
        ),
      );
      await tester.pump();
      expect(controller.text, shown);
      expect(_captured, captured);
    });
  }

  testWidgets('a paste that is no date leaves an empty field empty', (
    tester,
  ) async {
    await tester.pumpWidget(_host());
    await _type(tester, '02/30/2026');
    expect(
      tester.widget<EditableText>(find.byType(EditableText)).controller.text,
      isEmpty,
    );
    expect(_captured, #unset);
  });

  testWidgets('the masked text reseeds from an external value', (tester) async {
    await tester.pumpWidget(
      _host(locale: 'en_US', initial: DateTime(2026, 6, 18)),
    );
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, '06/18/2026');
  });

  testWidgets('DateBody masked editor: the popover hosts a typeable field', (
    tester,
  ) async {
    DateTime? value = DateTime(2026, 6, 18);
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        supportedLocales: const [Locale('en')],
        home: Scaffold(
          body: Center(
            child: DateBody(
              value: value,
              locale: 'en_US',
              editor: DateEditorStyle.masked,
              onChanged: (v) => value = v,
            ),
          ),
        ),
      ),
    );
    // No editor until the popover opens.
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.byType(DateBody));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
    await tester.enterText(find.byType(TextField), '12252026');
    await tester.pump();
    expect(value, DateTime(2026, 12, 25));
  });

  testWidgets('DateBody inline editor: field is typeable without a popover', (
    tester,
  ) async {
    DateTime? value;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        supportedLocales: const [Locale('en')],
        home: Scaffold(
          body: Center(
            child: DateBody(
              value: value,
              locale: 'en_US',
              editor: DateEditorStyle.inline,
              onChanged: (v) => value = v,
            ),
          ),
        ),
      ),
    );
    // The field is present immediately — no trigger to tap.
    expect(find.byType(TextField), findsOneWidget);
    await tester.enterText(find.byType(TextField), '07042026');
    await tester.pump();
    expect(value, DateTime(2026, 7, 4));
  });
}
