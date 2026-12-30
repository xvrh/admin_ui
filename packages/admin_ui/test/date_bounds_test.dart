import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'date_field.dart';

// A first and a last day hold for a date that is typed or pasted as for one
// picked in the calendar. One outside is not reported, and the field says why.

// A time of day counts for neither bound.
final _min = DateTime(2026, 6, 10, 14, 30);
final _max = DateTime(2026, 6, 20);
final _value = DateTime(2026, 6, 15);

const _message = 'Enter a date from Jun 10, 2026 to Jun 20, 2026';

DateHost _host(
  DateEditorStyle editor, {
  DateTime? initial,
  DateGranularity granularity = DateGranularity.date,
}) => DateHost(
  key: UniqueKey(),
  initial: initial ?? _value,
  min: _min,
  max: _max,
  editor: editor,
  granularity: granularity,
);

void main() {
  setUpAll(initializeDateFormatting);

  for (final editor in DateEditorStyle.values) {
    /// What the editor shows of a date written '06/25/2026'.
    List<String> parts(String text) =>
        editor == DateEditorStyle.segmented ? text.split('/') : [text];

    group('${editor.name}:', () {
      for (final (enter, text) in [
        (typeDate, '06/25/2026'),
        (typeDate, '06/09/2026'),
        (pasteDate, 'Jun 25, 2026'),
        (pasteDate, '2026-06-09'),
      ]) {
        final how = identical(enter, pasteDate) ? 'pasted' : 'typed';
        testWidgets('$text $how is kept, not reported, and says why', (
          tester,
        ) async {
          await openDate(tester, _host(editor));
          await enter(tester, text);
          final host = hostOf(tester);
          expect(host.value, _value);
          expect(host.reported.toSet().difference({_value}), isEmpty);
          expect(
            shownIn(tester),
            parts(text.contains('25') ? '06/25/2026' : '06/09/2026'),
          );
          expect(messageOf(tester), _message);
          // As once the field is left.
          await leaveField(tester);
          expect(host.value, _value);
          expect(messageOf(tester), _message);
        }, variant: desktop);
      }

      testWidgets('the first day and the last are taken', (tester) async {
        await openDate(tester, _host(editor));
        await typeDate(tester, '06/10/2026');
        expect(hostOf(tester).value, DateTime(2026, 6, 10));
        expect(messageOf(tester), isNull);
        await pasteDate(tester, 'Jun 20, 2026');
        expect(hostOf(tester).value, DateTime(2026, 6, 20));
        expect(messageOf(tester), isNull);
      }, variant: desktop);

      for (final enterKey in [true, false]) {
        testWidgets('6/25/26 is judged '
            '${enterKey ? 'at Enter' : 'once the field is left'}', (
          tester,
        ) async {
          await openDate(tester, _host(editor));
          await typeDate(tester, '6/25/26');
          if (enterKey) {
            await tester.sendKeyEvent(LogicalKeyboardKey.enter);
            await tester.testTextInput.receiveAction(TextInputAction.done);
            await tester.pump();
          } else {
            await leaveField(tester);
          }
          expect(hostOf(tester).value, _value);
          expect(messageOf(tester), _message);
          expect(
            shownIn(tester),
            editor == DateEditorStyle.segmented
                ? ['06', '25', '2026']
                : ['06/25/26'],
          );
        }, variant: desktop);
      }

      testWidgets('one corrected is reported, and the message goes', (
        tester,
      ) async {
        await openDate(tester, _host(editor));
        await typeDate(tester, '06/25/2026');
        expect(messageOf(tester), _message);
        await typeDate(tester, '06/18/2026');
        expect(hostOf(tester).value, DateTime(2026, 6, 18));
        expect(messageOf(tester), isNull);
      }, variant: desktop);

      testWidgets('one bound alone is what the message says', (tester) async {
        final june = DateTime(2026, 6, 15);
        for (final (min, max, message) in [
          (june, null, 'Enter Jun 15, 2026 or later'),
          (null, june, 'Enter Jun 15, 2026 or earlier'),
        ]) {
          await openDate(
            tester,
            DateHost(key: UniqueKey(), editor: editor, min: min, max: max),
          );
          await pasteDate(tester, min == null ? '6/16/2026' : '6/14/2026');
          expect(messageOf(tester), message);
          await pasteDate(tester, min == null ? '6/14/2026' : '6/16/2026');
          expect(messageOf(tester), isNull);
          expect(hostOf(tester).reported, hasLength(1));
        }
      }, variant: desktop);

      testWidgets('a value outside is let be until it changes, and its day '
          'typed again', (tester) async {
        final old = DateTime(2026, 3, 9);
        await openDate(tester, _host(editor, initial: old));
        await selectCell(tester);
        await leaveField(tester);
        expect(messageOf(tester), isNull);
        expect(hostOf(tester).reported, isEmpty);

        await typeDate(tester, '03/08/2026');
        expect(messageOf(tester), _message);
        expect(hostOf(tester).value, old);
        await typeDate(tester, '03/09/2026');
        expect(messageOf(tester), isNull);
        expect(hostOf(tester).value, old);

        // Once it has another day, that one is gone.
        await typeDate(tester, '06/18/2026');
        await typeDate(tester, '03/09/2026');
        expect(messageOf(tester), _message);
        expect(hostOf(tester).value, DateTime(2026, 6, 18));
      }, variant: desktop);

      testWidgets('the time of a date outside can be corrected', (
        tester,
      ) async {
        await openDate(
          tester,
          _host(
            editor,
            initial: DateTime(2026, 3, 9, 8, 15),
            granularity: DateGranularity.dateTime,
          ),
        );
        if (editor == DateEditorStyle.segmented) {
          await typeDate(tester, '1645', cell: 3);
        } else {
          await typeDate(tester, '03/09/2026 1645');
        }
        expect(hostOf(tester).value, DateTime(2026, 3, 9, 16, 45));
        expect(messageOf(tester), isNull);
      }, variant: desktop);

      testWidgets('an empty field reports nothing until the date is inside', (
        tester,
      ) async {
        await openDate(
          tester,
          DateHost(
            editor: editor,
            min: DateTime(2026, 7, 10),
            granularity: DateGranularity.dateTime,
          ),
        );
        // Any part of it is in June, today's month, but for its month.
        await typeDate(tester, '06/18/2026 1430');
        expect(hostOf(tester).reported, isEmpty);
        expect(messageOf(tester), 'Enter Jul 10, 2026 or later');
        await pasteDate(tester, '7/18/2026 14:30');
        expect(hostOf(tester).reported, [DateTime(2026, 7, 18, 14, 30)]);
        expect(messageOf(tester), isNull);
      }, variant: desktop);

      testWidgets('a field emptied takes the day it had', (tester) async {
        final old = DateTime(2026, 3, 9);
        await openDate(tester, _host(editor, initial: old));
        if (editor == DateEditorStyle.segmented) {
          await tester.tap(find.bySemanticsLabel('Clear date'), kind: .mouse);
          await tester.pumpAndSettle();
        } else {
          await emptyText(tester);
        }
        expect(hostOf(tester).value, isNull);
        await pasteDate(tester, '3/9/2026');
        expect(DateUtils.isSameDay(hostOf(tester).value, old), isTrue);
        expect(messageOf(tester), isNull);
      }, variant: desktop);

      testWidgets('another value takes the place of what is typed', (
        tester,
      ) async {
        await openDate(tester, _host(editor));
        // The keyboard is still in the year.
        await typeDate(tester, '06/18/2027');
        expect(messageOf(tester), _message);
        hostOf(tester).put(DateTime(2026, 6, 17));
        await tester.pump();
        await tester.pump();
        expect(shownIn(tester), parts('06/17/2026'));
        expect(messageOf(tester), isNull);
        await leaveField(tester);
        expect(hostOf(tester).value, DateTime(2026, 6, 17));
      }, variant: desktop);

      for (final day in ['June 18', 'June 15']) {
        testWidgets('so does $day, picked in the calendar', (tester) async {
          await openDate(tester, _host(editor));
          await typeDate(tester, '06/25/2026');
          expect(messageOf(tester), _message);
          await pickDay(tester, day);
          final picked = DateTime(2026, 6, int.parse(day.substring(5)));
          expect(hostOf(tester).value, picked);
          expect(shownIn(tester), parts('06/${picked.day}/2026'));
          expect(messageOf(tester), isNull);
        }, variant: desktop);

        testWidgets('and $day, picked with the keyboard still in the field', (
          tester,
        ) async {
          await openDate(tester, _host(editor));
          await typeDate(tester, '06/18/2027');
          final text = focusedText(tester);
          await openCalendar(tester);
          text.widget.focusNode.requestFocus();
          await tester.pump();
          final picked = DateTime(2026, 6, int.parse(day.substring(5)));
          tester.widget<Calendar>(find.byType(Calendar)).onChanged!(picked);
          await tester.pumpAndSettle();
          expect(shownIn(tester), parts('06/${picked.day}/2026'));
          expect(messageOf(tester), isNull);
        }, variant: desktop);
      }

      testWidgets('bounds that move take in what is typed', (tester) async {
        for (final text in ['06/25/2026', '6/25/26']) {
          await openDate(tester, _host(editor));
          await typeDate(tester, text);
          await leaveField(tester);
          expect(messageOf(tester), _message);
          hostOf(tester).bound(max: DateTime(2026, 6, 24));
          await tester.pumpAndSettle();
          expect(messageOf(tester), 'Enter Jun 24, 2026 or earlier');
          expect(hostOf(tester).value, _value);
          hostOf(tester).bound(max: DateTime(2026, 6, 25));
          await tester.pumpAndSettle();
          expect(messageOf(tester), isNull);
          expect(hostOf(tester).value, DateTime(2026, 6, 25));
          expect(shownIn(tester), parts('06/25/2026'));
        }
      }, variant: desktop);

      testWidgets('a paste that is no date says so over one outside', (
        tester,
      ) async {
        await openDate(tester, _host(editor));
        await pasteDate(tester, '6/25/2026');
        await pasteDate(tester, 'tomorrow');
        expect(messageOf(tester), 'Enter a date like 06/18/2026');
        expect(shownIn(tester), parts('06/25/2026'));
        // The one it holds, pasted again, is still outside.
        await pasteDate(tester, '6/25/2026');
        expect(messageOf(tester), _message);
        await pasteDate(tester, '6/25/2026');
        expect(messageOf(tester), _message);
        expect(hostOf(tester).value, _value);
      }, variant: desktop);

      for (final (min, max, message) in [
        (
          DateTime(2026, 6, 20),
          DateTime(2026, 6, 10),
          'Enter a date from Jun 20, 2026 to Jun 10, 2026',
        ),
        (
          DateTime(2026, 6, 18, 20),
          DateTime(2026, 6, 18, 8),
          'Enter a date from Jun 18, 2026 to Jun 18, 2026',
        ),
      ]) {
        testWidgets(
          'a first day ${min.day == max.day ? 'that is' : 'after'} the last',
          (tester) async {
            await openDate(
              tester,
              DateHost(initial: _value, min: min, max: max, editor: editor),
            );
            await typeDate(tester, '06/19/2026');
            expect(messageOf(tester), message);
            expect(hostOf(tester).value, _value);
            // The keyboard comes and goes, and the calendar opens.
            await openCalendar(tester);
            await tester.sendKeyEvent(LogicalKeyboardKey.tab);
            await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
            await tester.pumpAndSettle();
            await tester.sendKeyEvent(LogicalKeyboardKey.escape);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            expect(hostOf(tester).value, _value);
          },
          variant: desktop,
        );
      }

      testWidgets('a time alone has no bounds', (tester) async {
        await openDate(
          tester,
          _host(
            editor,
            initial: DateTime(2026, 3, 9, 8),
            granularity: DateGranularity.time,
          ),
        );
        await typeDate(tester, '1430');
        expect(hostOf(tester).value, DateTime(2026, 3, 9, 14, 30));
        expect(messageOf(tester), isNull);
        // Nor has one on today's date.
        await openDate(
          tester,
          DateHost(
            key: UniqueKey(),
            min: DateTime(9000),
            editor: editor,
            granularity: DateGranularity.time,
          ),
        );
        await typeDate(tester, '1430');
        expect(hostOf(tester).value!.hour, 14);
        expect(messageOf(tester), isNull);
      }, variant: desktop);
    });
  }

  group('the cells', () {
    for (final frames in [true, false]) {
      testWidgets('go through dates outside on the way to one inside'
          '${frames ? '' : ', faster than a frame'}', (tester) async {
        await openDate(tester, DateHost(initial: _value, min: _min));
        await selectCell(tester);
        await typeKeys(tester, '01', frames: frames);
        expect(shownIn(tester), ['01', '15', '2026']);
        expect(messageOf(tester), 'Enter Jun 10, 2026 or later');
        expect(find.text('MM / DD / YYYY'), findsNothing);
        await typeKeys(tester, '05', frames: frames);
        expect(shownIn(tester), ['01', '05', '2026']);
        // The closed field and the calendar stay on the value.
        expect(find.text('Jun 15, 2026'), findsOneWidget);
        expect(find.text('June 2026'), findsOneWidget);
        await typeKeys(tester, '2027', frames: frames);
        expect(shownIn(tester), ['01', '05', '2027']);
        expect(hostOf(tester).reported, [DateTime(2027, 1, 5)]);
        expect(messageOf(tester), isNull);
        expect(find.text('MM / DD / YYYY'), findsOneWidget);
      }, variant: desktop);
    }

    testWidgets('keep a day that only the month to come has', (tester) async {
      // 31 July, over a day in June, all of it outside until its year.
      await openDate(
        tester,
        DateHost(initial: _value, min: _min, locale: 'en_GB'),
      );
      await typeDate(tester, '31/07/2025');
      expect(shownIn(tester), ['31', '07', '2025']);
      expect(hostOf(tester).value, DateTime(2026, 7, 31));
      expect(messageOf(tester), 'Enter 10 Jun 2026 or later');
    }, variant: desktop);

    for (final editor in [DateEditorStyle.segmented, DateEditorStyle.masked]) {
      testWidgets('of a popover that closes lose what is typed: '
          '${editor.name}', (tester) async {
        for (final tokens in [defaultTokens, shadcnTheme.tokens]) {
          await openDate(tester, _host(editor), tokens: tokens);
          final before = shownIn(tester);
          await typeDate(tester, '06/25/2026');
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          // Opened again before it has left the screen, where it moves.
          await tester.pump(const Duration(milliseconds: 16));
          await openEditor(tester);
          expect(shownIn(tester), before);
          expect(messageOf(tester), isNull);
          expect(hostOf(tester).value, _value);
        }
      }, variant: desktop);
    }

    testWidgets('left for the page with a year of two digits outside', (
      tester,
    ) async {
      await openDate(tester, _host(DateEditorStyle.segmented));
      await typeDate(tester, '6/18/27');
      await tester.tapAt(const Offset(20, 780), kind: .mouse);
      await tester.pumpAndSettle();
      expect(find.byType(Calendar), findsNothing);
      expect(hostOf(tester).value, DateTime(2026, 6, 18));
    }, variant: desktop);
  });

  group('a masked field on its own', () {
    testWidgets('has bounds too', (tester) async {
      final reported = <DateTime?>[];
      final invalid = <String?>[];
      await tester.pumpWidget(
        MaterialApp(
          supportedLocales: languages.locales,
          localizationsDelegates: languages.delegates,
          home: Scaffold(
            body: MaskedDateField(
              value: _value,
              min: _min,
              max: _max,
              locale: 'en_GB',
              onChanged: reported.add,
              onInvalid: invalid.add,
            ),
          ),
        ),
      );
      await typeDate(tester, '25/06/2026');
      expect(reported, isEmpty);
      expect(invalid, ['Enter a date from 10 Jun 2026 to 20 Jun 2026']);
      final scope = tester.widget<FieldStateScope>(
        find
            .descendant(
              of: find.byType(MaskedDateField),
              matching: find.byType(FieldStateScope),
            )
            .first,
      );
      expect(scope.invalid, isTrue);
      await typeDate(tester, '18/06/2026');
      expect(reported, [DateTime(2026, 6, 18)]);
      expect(invalid.last, isNull);
    }, variant: desktop);
  });

  group('the message', () {
    for (final (locale, between, first, last) in [
      (
        const Locale('en'),
        'Enter a date from Jun 10, 2026 to Jun 20, 2026',
        'Enter Jun 10, 2026 or later',
        'Enter Jun 20, 2026 or earlier',
      ),
      (
        const Locale('en', 'GB'),
        'Enter a date from 10 Jun 2026 to 20 Jun 2026',
        'Enter 10 Jun 2026 or later',
        'Enter 20 Jun 2026 or earlier',
      ),
      (
        const Locale('ar'),
        'أدخل تاريخًا من \u206810 يونيو 2026\u2069 إلى '
            '\u206820 يونيو 2026\u2069',
        'أدخل \u206810 يونيو 2026\u2069 أو تاريخًا لاحقًا',
        'أدخل \u206820 يونيو 2026\u2069 أو تاريخًا سابقًا',
      ),
      (
        const Locale('de'),
        'Datum zwischen dem 10. Juni 2026 und dem 20. Juni 2026 eingeben',
        'Datum ab dem 10. Juni 2026 eingeben',
        'Datum bis zum 20. Juni 2026 eingeben',
      ),
      (
        const Locale('es'),
        'Escribe una fecha entre el 10 jun 2026 y el 20 jun 2026',
        'Escribe el 10 jun 2026 o una fecha posterior',
        'Escribe el 20 jun 2026 o una fecha anterior',
      ),
      (
        const Locale('fr'),
        'Saisissez une date entre le 10 juin 2026 et le 20 juin 2026',
        'Saisissez le 10 juin 2026 ou une date ultérieure',
        'Saisissez le 20 juin 2026 ou une date antérieure',
      ),
      (
        const Locale('it'),
        'Inserisci una data compresa tra 10 giu 2026 e 20 giu 2026',
        'Inserisci 10 giu 2026 o una data successiva',
        'Inserisci 20 giu 2026 o una data precedente',
      ),
      (
        const Locale('ja'),
        '2026年6月10日から2026年6月20日までの日付を入力してください',
        '2026年6月10日以降の日付を入力してください',
        '2026年6月20日以前の日付を入力してください',
      ),
      (
        const Locale('ko'),
        '2026년 6월 10일부터 2026년 6월 20일까지의 날짜를 입력하세요',
        '2026년 6월 10일 또는 그 이후 날짜를 입력하세요',
        '2026년 6월 20일 또는 그 이전 날짜를 입력하세요',
      ),
      (
        const Locale('nl'),
        'Geef een datum op tussen 10 jun 2026 en 20 jun 2026',
        'Geef 10 jun 2026 of een latere datum op',
        'Geef 20 jun 2026 of een eerdere datum op',
      ),
      (
        const Locale('pl'),
        'Wpisz datę od 10 cze 2026 do 20 cze 2026',
        'Wpisz 10 cze 2026 lub późniejszą datę',
        'Wpisz 20 cze 2026 lub wcześniejszą datę',
      ),
      (
        const Locale('pt'),
        'Digite uma data entre 10 de jun. de 2026 e 20 de jun. de 2026',
        'Digite 10 de jun. de 2026 ou uma data posterior',
        'Digite 20 de jun. de 2026 ou uma data anterior',
      ),
      (
        const Locale('tr'),
        '10 Haz 2026 ile 20 Haz 2026 arasında bir tarih girin',
        '10 Haz 2026 veya daha sonraki bir tarih girin',
        '20 Haz 2026 veya daha önceki bir tarih girin',
      ),
      (
        const Locale('zh'),
        '请输入2026年6月10日到2026年6月20日之间的日期',
        '请输入2026年6月10日或之后的日期',
        '请输入2026年6月20日或之前的日期',
      ),
    ]) {
      testWidgets('is in the language and the notation of $locale', (
        tester,
      ) async {
        for (final editor in DateEditorStyle.values) {
          for (final (min, max, message) in [
            (_min, _max, between),
            (_min, null, first),
            (null, _max, last),
          ]) {
            await openDate(
              tester,
              DateHost(
                key: UniqueKey(),
                initial: _value,
                editor: editor,
                min: min,
                max: max,
              ),
              app: locale,
            );
            await pasteDate(tester, max == null ? '2025-06-15' : '2027-06-15');
            expect(messageOf(tester), message, reason: editor.name);
            expect(hostOf(tester).reported, isEmpty);
            expect(tester.takeException(), isNull);
          }
        }
      }, variant: desktop);
    }

    testWidgets('writes the days as the field does, whatever the app', (
      tester,
    ) async {
      for (final (editor, app, locale, message) in [
        for (final editor in DateEditorStyle.values) ...[
          (
            editor,
            const Locale('fr'),
            'en_GB',
            'Saisissez une date entre le 10 Jun 2026 et le 20 Jun 2026',
          ),
          // In its own digits, as the closed field.
          (
            editor,
            const Locale('en'),
            'ar_EG',
            'Enter a date from \u2068١٠ يونيو ٢٠٢٦\u2069 to '
                '\u2068٢٠ يونيو ٢٠٢٦\u2069',
          ),
          (
            editor,
            const Locale('ar'),
            'ja',
            'أدخل تاريخًا من \u20682026年6月10日\u2069 إلى '
                '\u20682026年6月20日\u2069',
          ),
        ],
      ]) {
        await openDate(
          tester,
          DateHost(
            key: UniqueKey(),
            initial: _value,
            editor: editor,
            min: _min,
            max: _max,
            locale: locale,
          ),
          app: app,
        );
        await pasteDate(tester, '2027-06-15');
        expect(messageOf(tester), message, reason: '${editor.name} $locale');
      }
    }, variant: desktop);

    test('has another text in each language, with the days in it', () {
      for (final read in <String Function(FieldsMessages)>[
        (m) => m.dateBetween('A1', 'Z9'),
        (m) => m.dateNotBefore('A1'),
        (m) => m.dateNotAfter('Z9'),
      ]) {
        final english = read(const FieldsMessagesEn());
        final texts = {
          for (final l in languages.languages)
            if (l.locale.languageCode != 'en')
              l.locale.languageCode: read(l.strings.fields),
        };
        expect(texts.values.toSet(), hasLength(12));
        expect(texts.values, isNot(contains(english)));
        for (final MapEntry(key: language, value: text) in texts.entries) {
          expect(text.contains('A1'), english.contains('A1'), reason: language);
          expect(text.contains('Z9'), english.contains('Z9'), reason: language);
        }
      }
    });
  });

  testWidgets('a popover with the longest message overflows nowhere', (
    tester,
  ) async {
    for (final theme in adminThemes) {
      await openDate(
        tester,
        _host(DateEditorStyle.segmented),
        app: const Locale('de'),
        tokens: theme.tokens,
      );
      await pasteDate(tester, '25.6.2026');
      expect(messageOf(tester), startsWith('Datum zwischen'));
      expect(tester.takeException(), isNull, reason: theme.name);
    }
  });
}
