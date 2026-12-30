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

final _july = DateTime(2026, 7);
final _endOfJuly = DateTime(2026, 7, 31);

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

      // Each way to finish a date, then to enter one outside.
      for (final (how, finish)
          in <(String, Future<void> Function(WidgetTester))>[
            ('typed', (t) => typeDate(t, '07/18/2026')),
            ('pasted', (t) => pasteDate(t, 'Jul 18, 2026')),
            (
              'typed with a year of two digits, and Enter',
              (t) async {
                await typeDate(t, '7/18/26');
                await t.sendKeyEvent(LogicalKeyboardKey.enter);
                await t.testTextInput.receiveAction(TextInputAction.done);
                await t.pump();
              },
            ),
            (
              'typed with a year of two digits, and left',
              (t) async {
                await typeDate(t, '7/18/26');
                await leaveField(t);
              },
            ),
          ]) {
        testWidgets('one outside leaves the date $how before it', (
          tester,
        ) async {
          for (final initial in [_value, null]) {
            for (final outside in [typeDate, pasteDate]) {
              await openDate(
                tester,
                DateHost(
                  key: UniqueKey(),
                  initial: initial,
                  min: _min,
                  max: DateTime(2026, 7, 20),
                  editor: editor,
                ),
              );
              await finish(tester);
              final value = hostOf(tester).value;
              expect(DateUtils.isSameDay(value, DateTime(2026, 7, 18)), isTrue);
              await outside(tester, '07/25/2026');
              expect(messageOf(tester), isNotNull);
              expect(hostOf(tester).value, value);
              // It is still that one after a second one outside.
              await outside(tester, '08/01/2026');
              expect(hostOf(tester).value, value);
              expect(shownIn(tester), parts('08/01/2026'));
            }
          }
        }, variant: desktop);
      }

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

        // Over another one too, until the keyboard leaves that one.
        await typeDate(tester, '06/18/2026');
        expect(hostOf(tester).value, DateTime(2026, 6, 18));
        await typeDate(tester, '03/09/2026');
        expect(messageOf(tester), isNull);
        expect(hostOf(tester).value, old);
        await typeDate(tester, '06/18/2026');
        await leaveField(tester);
        await typeDate(tester, '03/09/2026');
        expect(messageOf(tester), _message);
        expect(hostOf(tester).value, DateTime(2026, 6, 18));
      }, variant: desktop);

      testWidgets('the day of a value given while it is typed in is taken', (
        tester,
      ) async {
        await openDate(tester, _host(editor));
        await typeDate(tester, '06/18/2026');
        final given = DateTime(2026, 3, 9);
        hostOf(tester).put(given);
        await tester.pump();
        await typeDate(tester, '06/18/2026');
        await typeDate(tester, '03/09/2026');
        expect(hostOf(tester).value, given);
        expect(messageOf(tester), isNull);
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

      if (editor != DateEditorStyle.segmented) {
        testWidgets('a field emptied first stays empty over one outside', (
          tester,
        ) async {
          await openDate(tester, _host(editor));
          await emptyText(tester);
          await typeDate(tester, '06/25/2026');
          expect(messageOf(tester), _message);
          await leaveField(tester);
          expect(hostOf(tester).reported, [null]);
        }, variant: desktop);
      }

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

      testWidgets('bounds that go take in what is typed', (tester) async {
        for (final (min, max) in [(_min, null), (null, _max), (_min, _max)]) {
          await openDate(
            tester,
            DateHost(
              key: UniqueKey(),
              initial: _value,
              min: min,
              max: max,
              editor: editor,
            ),
          );
          final text = max == null ? '06/05/2026' : '06/25/2026';
          await typeDate(tester, text);
          expect(messageOf(tester), isNotNull);
          hostOf(tester).bound();
          await tester.pump();
          expect(tester.takeException(), isNull);
          if (editor == DateEditorStyle.segmented) {
            expect(messageOf(tester), isNull);
          }
          await tester.pumpAndSettle();
          expect(messageOf(tester), isNull);
          expect(hostOf(tester).value, DateTime(2026, 6, max == null ? 5 : 25));
          expect(shownIn(tester), parts(text));
        }
      }, variant: desktop);

      testWidgets('a day picked keeps the time typed with one outside', (
        tester,
      ) async {
        for (final initial in [DateTime(2026, 6, 15, 14, 30), null]) {
          DateHost host() => DateHost(
            key: UniqueKey(),
            initial: initial,
            min: _min,
            max: _max,
            editor: editor,
            granularity: DateGranularity.dateTime,
          );
          await openDate(tester, host());
          await typeDate(tester, '06/25/2026 1645');
          expect(messageOf(tester), _message);
          expect(hostOf(tester).value, initial);
          await pickDay(tester, 'June 18');
          expect(hostOf(tester).value, DateTime(2026, 6, 18, 16, 45));
          expect(messageOf(tester), isNull);

          // The value's, or the time a new date takes, once that text is gone.
          if (editor == DateEditorStyle.inline) continue;
          await openDate(tester, host());
          await typeDate(tester, '06/25/2026 1645');
          await openEditor(tester);
          await openEditor(tester);
          await pickDay(tester, 'June 18');
          expect(
            hostOf(tester).value,
            initial == null
                ? DateTime(2026, 6, 18, 9)
                : DateTime(2026, 6, 18, 14, 30),
          );
        }
      }, variant: desktop);

      testWidgets('a day picked in a field without a time keeps that of the '
          'value', (tester) async {
        await openDate(
          tester,
          _host(editor, initial: DateTime(2026, 6, 15, 14, 30)),
        );
        await typeDate(tester, '06/25/2026');
        await pickDay(tester, 'June 18');
        expect(hostOf(tester).value, DateTime(2026, 6, 18, 14, 30));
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
      expect(hostOf(tester).reported, contains(DateTime(2026, 7, 31)));
      expect(hostOf(tester).value, _value);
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
      expect(hostOf(tester).reported, contains(DateTime(2026, 6, 18)));
      expect(hostOf(tester).value, _value);
    }, variant: desktop);
  });

  // Typed over 15 June, 07/25/2026 passes by 15 July and 2 July, which are
  // inside, and are no date that was entered.
  group('a date outside that passes by others', () {
    final last = DateTime(2026, 7, 20);

    DateHost host({
      DateTime? initial,
      DateGranularity granularity = DateGranularity.date,
      DateTime? Function(DateTime? told)? keep,
      Duration? delay,
    }) => DateHost(
      key: UniqueKey(),
      initial: initial,
      min: _min,
      max: last,
      granularity: granularity,
      keep: keep,
      delay: delay,
    );

    for (final frames in [true, false]) {
      testWidgets('gives back the value there was before it'
          '${frames ? '' : ', faster than a frame'}', (tester) async {
        for (final initial in [_value, null]) {
          await openDate(tester, host(initial: initial));
          await typeDate(tester, '07/2', frames: frames);
          final state = hostOf(tester);
          expect(state.value, DateTime(2026, 7, 2, initial == null ? 9 : 0));
          await typeKeys(tester, '5', frames: frames);
          expect(state.value, initial);
          await typeKeys(tester, '/2026', frames: frames);
          expect(state.value, initial);
          expect(state.reported, [
            if (initial == null)
              DateTime(2026, 7, 12, 9)
            else
              DateTime(2026, 7, 15),
            DateTime(2026, 7, 2, initial == null ? 9 : 0),
            initial,
          ]);
          // The text stays, to be corrected.
          expect(shownIn(tester), ['07', '25', '2026']);
          expect(messageOf(tester), startsWith('Enter a date from'));
          await typeDate(tester, '28', cell: 1, frames: frames);
          expect(state.value, initial);
          await typeDate(tester, '18', cell: 1, frames: frames);
          final corrected = DateTime(2026, 7, 18, initial == null ? 9 : 0);
          expect(state.value, corrected);
          expect(messageOf(tester), isNull);
          // By 2 July again.
          await typeDate(tester, '25', cell: 1, frames: frames);
          expect(state.value, corrected);
          expect(messageOf(tester), startsWith('Enter a date from'));
        }
      }, variant: desktop);
    }

    // The part typed in, the first, the middle or the last of its cells, and
    // what is typed in it: a day inside, then one that is not.
    for (final (locale, cell, inside, outside, kept) in [
      ('fr', 0, '18', '25', DateTime(2026, 6, 18)),
      ('ar', 0, '18', '25', DateTime(2026, 6, 18)),
      ('en', 1, '18', '25', DateTime(2026, 6, 18)),
      ('ja', 2, '18', '25', DateTime(2026, 6, 18)),
      ('ja', 2, '18', '2525', DateTime(2026, 6, 18)),
      ('ja', 2, '1119', '25', DateTime(2026, 6, 19)),
      ('ja', 1, '07', '08', DateTime(2026, 7, 15)),
      ('en', 2, '2026', '2027', _value),
    ]) {
      testWidgets('keeps $inside typed in cell $cell in $locale when $outside '
          'is typed over it', (tester) async {
        for (final again in [
          // Back in the cell, with a click.
          () => tester.tap(find.byType(EditableText).at(cell), kind: .mouse),
          // Straight on, in the last one.
          if (cell == 2) () async {},
        ]) {
          for (final frames in [true, false]) {
            await openDate(
              tester,
              DateHost(
                key: UniqueKey(),
                initial: _value,
                min: _min,
                max: inside == '07' ? last : _max,
                locale: locale,
              ),
            );
            await typeDate(tester, inside, cell: cell, frames: frames);
            expect(hostOf(tester).value, kept);
            await again();
            await tester.pump();
            await typeKeys(tester, outside, frames: frames);
            expect(hostOf(tester).value, kept);
          }
        }
      }, variant: desktop);
    }

    testWidgets('gives it back once pasted over a part of another', (
      tester,
    ) async {
      for (final initial in [_value, null]) {
        await openDate(tester, host(initial: initial));
        await typeDate(tester, '07/2');
        expect(hostOf(tester).value, isNot(initial));
        await pasteDate(tester, 'Jul 25, 2026', cell: 1);
        expect(hostOf(tester).value, initial);
        expect(shownIn(tester), ['07', '25', '2026']);
      }
    }, variant: desktop);

    testWidgets('gives it back over a year typed on another', (tester) async {
      for (final initial in [_value, null]) {
        await openDate(
          tester,
          DateHost(key: UniqueKey(), initial: initial, min: _min),
        );
        // Outside, then by 0252, 2520 and 5202.
        await typeDate(tester, '01/05/2025');
        await typeKeys(tester, '2026');
        final state = hostOf(tester);
        expect(state.reported.map((d) => d?.year), containsAll([2520, 5202]));
        expect(shownIn(tester), ['01', '05', '2026']);
        expect(state.value, initial);
        // One corrected is entered.
        await typeKeys(tester, '2027');
        final entered = DateTime(2027, 1, 5, initial == null ? 9 : 0);
        expect(state.value, entered);
        await typeDate(tester, '2026', cell: 2);
        expect(state.value, entered);
      }
    }, variant: desktop);

    testWidgets('gives back the time too', (tester) async {
      final initial = DateTime(2026, 6, 15, 14, 30);
      await openDate(
        tester,
        host(initial: initial, granularity: DateGranularity.dateTime),
      );
      await typeDate(tester, '07/25/2026');
      expect(hostOf(tester).value, initial);
      await typeDate(tester, '1645', cell: 3);
      expect(hostOf(tester).value, initial);
      expect(shownIn(tester), ['07', '25', '2026', '16', '45']);
      // Back on the day it had.
      await typeDate(tester, '06/15/2026');
      final corrected = DateTime(2026, 6, 15, 16, 45);
      expect(hostOf(tester).value, corrected);
      expect(messageOf(tester), isNull);
      // A time typed on a day inside is no part of the date typed next.
      await typeDate(tester, '1700', cell: 3);
      await typeDate(tester, '07/25/2026');
      expect(hostOf(tester).value, DateTime(2026, 6, 15, 17));
      expect(shownIn(tester), ['07', '25', '2026', '17', '00']);
    }, variant: desktop);

    testWidgets('takes the day of that value, outside too', (tester) async {
      final old = DateTime(2026, 3, 9);
      await openDate(tester, host(initial: old));
      await typeDate(tester, '07/18/2026');
      expect(hostOf(tester).value, DateTime(2026, 7, 18));
      for (final enter in [typeDate, pasteDate]) {
        await typeDate(tester, '07/18/2026');
        hostOf(tester).reported.clear();
        await enter(tester, '03/09/2026');
        expect(hostOf(tester).value, old);
        expect(messageOf(tester), isNull);
        // At once, not as the date given back.
        if (enter == pasteDate) expect(hostOf(tester).reported, [old]);
      }
      await typeDate(tester, '03/08/2026');
      expect(hostOf(tester).value, old);
      expect(messageOf(tester), isNotNull);
    }, variant: desktop);

    testWidgets('gives back the last value that was not typed', (tester) async {
      await openDate(tester, host(initial: _value));
      final state = hostOf(tester);
      await typeDate(tester, '07/25/2026');
      // Picked.
      await pickDay(tester, 'June 18');
      await typeDate(tester, '07/25/2026');
      expect(state.value, DateTime(2026, 6, 18));
      // Given by the host, over a date outside.
      state.put(DateTime(2026, 6, 17));
      await tester.pump();
      expect(shownIn(tester), ['06', '17', '2026']);
      expect(messageOf(tester), isNull);
      await typeDate(tester, '07/25/2026');
      expect(state.value, DateTime(2026, 6, 17));
      // None, once cleared with a year of two digits still in its cell.
      await typeDate(tester, '07/18/26');
      await tester.tap(find.bySemanticsLabel('Clear date').first, kind: .mouse);
      await tester.pumpAndSettle();
      expect(shownIn(tester), ['', '', '']);
      await typeDate(tester, '07/25/2026');
      expect(state.value, isNull);
      // What was typed, once the popover opens on it.
      await typeDate(tester, '07/18/2026');
      await openEditor(tester);
      await openEditor(tester);
      await typeDate(tester, '07/25/2026');
      expect(state.value, DateTime(2026, 7, 18, 9));
    }, variant: desktop);

    testWidgets('leaves a field that was emptied the day it had', (
      tester,
    ) async {
      final old = DateTime.utc(2026, 3, 9, 14, 30);
      await openDate(tester, host(initial: old));
      await tester.tap(find.bySemanticsLabel('Clear date'), kind: .mouse);
      await tester.pumpAndSettle();
      await typeDate(tester, '07/25/2026');
      expect(hostOf(tester).reported, hasLength(greaterThan(2)));
      expect(hostOf(tester).value, isNull);
      for (final reopened in [false, true]) {
        if (reopened) {
          await openEditor(tester);
          await openEditor(tester);
        }
        await typeDate(tester, '03/09/2026');
        expect(hostOf(tester).value, DateTime.utc(2026, 3, 9, 9));
        await tester.tap(find.bySemanticsLabel('Clear date'), kind: .mouse);
        await tester.pumpAndSettle();
        await typeDate(tester, '07/25/2026');
        expect(hostOf(tester).value, isNull);
      }
    }, variant: desktop);

    testWidgets('ends on that value with a host that keeps another date than '
        'it is told', (tester) async {
      for (final (keep, initial)
          in <(DateTime? Function(DateTime?), DateTime?)>[
            // None that is not in June.
            ((d) => d?.month == 6 ? d : _value, _value),
            // The day alone.
            (
              (d) => d == null ? null : DateUtils.dateOnly(d),
              DateTime(2026, 6, 15, 14, 30),
            ),
            ((d) => d == null ? null : DateUtils.dateOnly(d), null),
          ]) {
        await openDate(
          tester,
          host(
            initial: initial,
            granularity: DateGranularity.dateTime,
            keep: keep,
          ),
        );
        await typeDate(tester, '07/2');
        await pasteDate(tester, 'Jul 25, 2026 12:15');
        expect(hostOf(tester).value, keep(initial));
        expect(shownIn(tester), ['07', '25', '2026', '12', '15']);
        expect(messageOf(tester), isNotNull);
        // The one it kept of a date entered.
        final entered = DateTime(2026, 7, 18, 12, 15);
        await pasteDate(tester, 'Jul 18, 2026 12:15');
        expect(hostOf(tester).value, keep(entered));
        await pasteDate(tester, 'Jul 25, 2026 12:15');
        expect(hostOf(tester).value, keep(entered));
        expect(shownIn(tester), ['07', '25', '2026', '12', '15']);
        expect(messageOf(tester), isNotNull);
      }
    }, variant: desktop);

    testWidgets('gives it back to a host that takes a while to answer', (
      tester,
    ) async {
      await openDate(
        tester,
        host(initial: _value, delay: const Duration(milliseconds: 30)),
      );
      await selectCell(tester);
      for (final key in '07/25/2026'.split('')) {
        await typeKeys(tester, key);
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(hostOf(tester).value, _value);
      expect(shownIn(tester), ['07', '25', '2026']);
      expect(messageOf(tester), isNotNull);
      // A second one, typed before the answer to the first.
      await typeDate(tester, '07/2');
      await tester.pump(const Duration(milliseconds: 50));
      expect(hostOf(tester).value, DateTime(2026, 7, 2));
      await typeKeys(tester, '5/2026');
      await typeDate(tester, '28', cell: 1);
      await tester.pump(const Duration(milliseconds: 50));
      expect(hostOf(tester).value, _value);
    }, variant: desktop);
  });

  group('the cells say that a date is outside', () {
    testWidgets('not while what is still to come can bring it inside', (
      tester,
    ) async {
      for (final (locale, initial, min, max, text)
          in <(String, DateTime?, DateTime?, DateTime?, String)>[
            // 1 June, on the way to the 18th.
            ('en_US', _value, _min, _max, '06/18/2026'),
            // January, on the way to December.
            ('en_US', _value, _min, null, '12/18/2026'),
            // 19 June, and 31 June, which is the 30th.
            ('en_GB', _value, _july, _endOfJuly, '19/07/2026'),
            ('en_GB', _value, _july, _endOfJuly, '31/07/2026'),
            ('en_GB', _value, _endOfJuly, _endOfJuly, '31/07/2026'),
            // January, then 5 January, of this year.
            ('en_US', null, _min, null, '01/05/2027'),
            ('en_US', _value, _min, null, '1/5/2027'),
            ('en_US', _value, _min, DateTime(2027, 1, 5), '01/05/2027'),
            ('en_US', null, null, DateTime(2026, 6, 5), '06/18/2025'),
            // Other days of this year.
            ('ja', DateTime(2026, 12, 20), null, _endOfJuly, '2026/07/31'),
            ('ja', _value, DateTime(2027, 3, 5), null, '2027/03/05'),
          ]) {
        await openDate(
          tester,
          DateHost(
            key: UniqueKey(),
            initial: initial,
            min: min,
            max: max,
            locale: locale,
          ),
        );
        final calendar = tester.getTopLeft(find.byType(Calendar));
        await selectCell(tester);
        for (final (i, key) in text.split('').indexed) {
          await typeKeys(tester, key);
          final typed = '$locale ${text.substring(0, i + 1)}';
          expect(messageOf(tester), isNull, reason: typed);
          expect(tester.getTopLeft(find.byType(Calendar)), calendar);
        }
      }
    }, variant: desktop);

    testWidgets('not at Tab from a cell to the next either', (tester) async {
      await openDate(tester, DateHost(initial: _value, min: _min));
      await typeDate(tester, '1');
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(messageOf(tester), isNull);
      await typeKeys(tester, '2');
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(shownIn(tester), ['01', '02', '2026']);
      expect(messageOf(tester), isNull);
      await typeKeys(tester, '2027');
      expect(messageOf(tester), isNull);
      expect(hostOf(tester).value, DateTime(2027, 1, 2));
    }, variant: desktop);

    testWidgets('not on the way back to the day the field had', (tester) async {
      await openDate(
        tester,
        _host(DateEditorStyle.segmented, initial: DateTime(2020, 3, 9)),
      );
      await typeDate(tester, '06/18/2026');
      await selectCell(tester);
      for (final key in '03/09/2020'.split('')) {
        await typeKeys(tester, key);
        expect(messageOf(tester), isNull);
      }
      expect(hostOf(tester).value, DateTime(2020, 3, 9));
    }, variant: desktop);

    testWidgets('as soon as nothing can', (tester) async {
      final last = DateTime(2026, 7, 20);
      for (final (locale, min, max, text, said) in [
        // No January and no 25 July, whatever the year.
        ('en_US', _min, last, '01/05/2026', '01'),
        ('en_US', _min, last, '07/25/2026', '07/25'),
        ('en_GB', _min, last, '25/07/2026', '25/07'),
        ('ja', _min, last, '2027/07/18', '2027'),
        ('ja', _min, last, '2026/07/25', '2026/07/25'),
        // 31 June is the 30th, not 1 July.
        ('en_GB', _july, _endOfJuly, '31/06/2026', '31/06'),
        // With no last day, a year to come has them all.
        ('en_US', _min, null, '06/05/2026', '06/05/2026'),
      ]) {
        await openDate(
          tester,
          DateHost(
            key: UniqueKey(),
            initial: _value,
            min: min,
            max: max,
            locale: locale,
          ),
        );
        await selectCell(tester);
        for (final (i, key) in text.split('').indexed) {
          await typeKeys(tester, key);
          final typed = text.substring(0, i + 1);
          expect(
            messageOf(tester),
            typed.length < said.length ? isNull : isNotNull,
            reason: '$locale $typed',
          );
        }
        expect(hostOf(tester).value, _value);
      }
    }, variant: desktop);

    testWidgets('once nothing is to come: at Enter, or as the keyboard leaves '
        'them', (tester) async {
      for (final (how, leave) in <(String, Future<void> Function())>[
        (
          'Enter',
          () => tester.testTextInput.receiveAction(TextInputAction.done),
        ),
        ('no keyboard', () => leaveField(tester)),
        ('Tab', () => tester.sendKeyEvent(LogicalKeyboardKey.tab)),
      ]) {
        for (final (cell, typed) in [(1, '05'), (0, '1')]) {
          await openDate(
            tester,
            DateHost(key: UniqueKey(), initial: _value, min: _min),
          );
          // The day hands the keyboard on to the year, the last one. A month
          // of one digit keeps it.
          await typeDate(tester, typed, cell: cell);
          expect(messageOf(tester), isNull, reason: how);
          await leave();
          await tester.pumpAndSettle();
          final within = how == 'Tab' && cell == 0;
          expect(
            messageOf(tester),
            within ? isNull : 'Enter Jun 10, 2026 or later',
            reason: '$how after $typed',
          );
          expect(hostOf(tester).value, _value);
        }
      }
    }, variant: desktop);

    testWidgets('from then on, until the date is inside', (tester) async {
      await openDate(tester, _host(DateEditorStyle.segmented));
      await typeDate(tester, '06/2');
      expect(messageOf(tester), isNull);
      for (final key in '5/2026'.split('')) {
        await typeKeys(tester, key);
        expect(messageOf(tester), _message, reason: key);
      }
      await typeDate(tester, '1', cell: 1);
      expect(messageOf(tester), _message);
      await typeKeys(tester, '8');
      expect(messageOf(tester), isNull);
      // Another one is said of anew.
      await typeDate(tester, '2', cell: 1);
      expect(messageOf(tester), isNull);
      await typeKeys(tester, '5');
      expect(messageOf(tester), _message);
      await pickDay(tester, 'June 18');
      await typeDate(tester, '2', cell: 1);
      expect(messageOf(tester), isNull);
    }, variant: desktop);

    testWidgets('once a part is left as it is', (tester) async {
      for (final (how, leave) in <(String, Future<void> Function())>[
        ('Tab', () => tester.sendKeyEvent(LogicalKeyboardKey.tab)),
        (
          'Enter',
          () => tester.testTextInput.receiveAction(TextInputAction.done),
        ),
        ('a separator', () => typeKeys(tester, '/')),
        ('a click', () => selectCell(tester)),
        ('no keyboard', () => leaveField(tester)),
      ]) {
        await openDate(tester, _host(DateEditorStyle.segmented));
        await typeDate(tester, '06/1');
        expect(messageOf(tester), isNull, reason: how);
        await leave();
        await tester.pumpAndSettle();
        expect(messageOf(tester), _message, reason: how);
        expect(shownIn(tester), ['06', '01', '2026'], reason: how);
        expect(hostOf(tester).value, _value, reason: how);
      }
    }, variant: desktop);

    testWidgets('after a paste that is no date over a part of one', (
      tester,
    ) async {
      await openDate(tester, _host(DateEditorStyle.segmented));
      await typeDate(tester, '06/1');
      await pasteDate(tester, 'tomorrow', cell: 1);
      expect(messageOf(tester), 'Enter a date like 06/18/2026');
      await typeKeys(tester, 'x');
      await leaveField(tester);
      expect(messageOf(tester), _message);
    }, variant: desktop);
  });

  group('in a form', () {
    for (final (how, close) in <(String, Future<void> Function(WidgetTester))>[
      ('Escape', (t) => t.sendKeyEvent(LogicalKeyboardKey.escape)),
      (
        'Enter and Escape',
        (t) async {
          await t.testTextInput.receiveAction(TextInputAction.done);
          await t.sendKeyEvent(LogicalKeyboardKey.escape);
        },
      ),
      ('a click outside', (t) => t.tapAt(const Offset(780, 590), kind: .mouse)),
      (
        'Tab',
        (t) async {
          for (var i = 0; i < 12; i++) {
            await t.sendKeyEvent(LogicalKeyboardKey.tab);
            await t.pump();
          }
        },
      ),
    ]) {
      testWidgets('a date outside, then $how, is not saved', (tester) async {
        final year = (DateTime(2026), DateTime(2026, 12, 31));
        for (final ((min, max), typed) in [
          ((_min, DateTime(2026, 7, 20)), '07/25/2026'),
          ((_min, DateTime(2026, 7, 20)), '7/18/27'),
          (year, '01/20/2027'),
          (year, '07/04/2025'),
          (year, '07/04/25'),
        ]) {
          for (final initial in [_value, DateTime.utc(2026, 6, 15, 9), null]) {
            final starts = initial ?? _value;
            final saved = <(String, DateTime?, DateTime)>[];
            final form = ValueFormController<(String, DateTime?, DateTime)>(
              read: (s) => (
                s.text('name').value,
                s.dateOrNull('due').value,
                s.date('starts').value,
              ),
              write: (s, value) {
                s.text('name').set(value.$1);
                s.dateOrNull('due').set(value.$2);
                s.date('starts').set(value.$3);
              },
              initial: ('Order 1042', initial, starts),
              onSubmit: (value) async => saved.add(value),
            );
            await tester.pumpWidget(
              MaterialApp(
                key: UniqueKey(),
                theme: buildAppTheme(defaultTokens),
                home: Scaffold(
                  body: ValueForm(
                    controller: form,
                    child: Column(
                      children: [
                        OptionalDateField(
                          form.scope.dateOrNull('due'),
                          label: 'Due',
                          min: min,
                          max: max,
                        ),
                        DateField(
                          form.scope.date('starts'),
                          label: 'Starts',
                          min: min,
                          max: max,
                        ),
                        FormActions(controller: form),
                      ],
                    ),
                  ),
                ),
              ),
            );
            for (final field in [0, 1]) {
              await tester.tap(find.byType(DateBody).at(field), kind: .mouse);
              await tester.pumpAndSettle();
              await typeDate(tester, typed);
              await close(tester);
              await tester.pumpAndSettle();
              expect(find.byType(Calendar), findsNothing);
              expect(form.isDirty, isFalse, reason: '$typed over $initial');
            }
            form.scope.text('name').set('Order 1043');
            await tester.pumpAndSettle();
            await tester.tap(find.text('Save'), kind: .mouse);
            await tester.pumpAndSettle();
            expect(saved, [('Order 1043', initial, starts)]);
            await tester.pumpWidget(const SizedBox());
            form.dispose();
          }
        }
      }, variant: desktop);
    }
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
        'Datum vom 10. Juni 2026 bis zum 20. Juni 2026 eingeben',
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
      expect(messageOf(tester), startsWith('Datum vom'));
      expect(tester.takeException(), isNull, reason: theme.name);
    }
  });
}
