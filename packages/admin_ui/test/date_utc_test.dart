// A clock that skips an hour, and one ahead of or behind UTC, are what tells a
// date in UTC from a local one with the same digits. Run this file in such
// zones as well as the default one:
//
//   TZ=Europe/Paris fvm flutter test test/date_utc_test.dart
//   TZ=America/New_York fvm flutter test test/date_utc_test.dart
//   TZ=America/Santiago fvm flutter test test/date_utc_test.dart

import 'package:admin_ui/admin_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'date_field.dart';

// What a date field reports is on the clock of the date it holds: a date in
// UTC stays in UTC, whatever part of it changes and however. A DateTime in UTC
// never equals a local one, so these fail in any zone.

final _value = DateTime.utc(2026, 6, 18, 14, 30);

DateHost _host(
  DateEditorStyle editor, {
  DateTime? initial,
  DateGranularity granularity = DateGranularity.dateTime,
  String? locale,
}) => DateHost(
  key: UniqueKey(),
  initial: initial,
  editor: editor,
  granularity: granularity,
  locale: locale,
);

/// Types [hour] over the hour of a date and time that shows [date].
Future<void> _typeHour(WidgetTester tester, String date, String hour) async {
  if (hostOf(tester).widget.editor == DateEditorStyle.segmented) {
    final time = hostOf(tester).widget.granularity == DateGranularity.time;
    await typeDate(tester, hour, cell: time ? 0 : 3);
  } else {
    await typeDate(tester, '$date${hour}30');
  }
}

void main() {
  setUpAll(initializeDateFormatting);

  for (final editor in DateEditorStyle.values) {
    group('${editor.name}: a date in UTC', () {
      testWidgets('stays in it when typed over', (tester) async {
        await openDate(tester, _host(editor, initial: _value));
        await _typeHour(tester, '06/18/2026', '15');
        expect(hostOf(tester).value, DateTime.utc(2026, 6, 18, 15, 30));
        await typeDate(tester, '07/04/2026 0915');
        expect(hostOf(tester).value, DateTime.utc(2026, 7, 4, 9, 15));
        await leaveField(tester);
        expect(hostOf(tester).value, DateTime.utc(2026, 7, 4, 9, 15));
      }, variant: desktop);

      for (final (locale, typed, year) in [
        ('en_US', '7/4/2026', '7/4/26'),
        ('en_GB', '4/7/2026', '4/7/26'),
        ('de', '4.7.2026', '4.7.26'),
        ('ar', '4/7/2026', '4/7/26'),
        ('ja', '2026/7/4', '26/7/4'),
      ]) {
        testWidgets('stays in it as a day alone, in $locale', (tester) async {
          for (final text in [typed, year]) {
            // The mask of a year first takes its four digits.
            if (locale == 'ja' && text == year) continue;
            await openDate(
              tester,
              _host(
                editor,
                initial: DateTime.utc(2026, 6, 18),
                granularity: DateGranularity.date,
                locale: locale,
              ),
            );
            await typeDate(tester, text);
            await leaveField(tester);
            expect(hostOf(tester).value, DateTime.utc(2026, 7, 4));
            await pasteDate(tester, '2026-08-09');
            expect(hostOf(tester).value, DateTime.utc(2026, 8, 9));
          }
        }, variant: desktop);
      }

      testWidgets('stays in it when a date is pasted', (tester) async {
        await openDate(tester, _host(editor, initial: _value));
        await pasteDate(tester, 'Jul 4, 2026');
        expect(hostOf(tester).value, DateTime.utc(2026, 7, 4, 14, 30));
        await pasteDate(tester, 'Jul 5, 2026 9:15 AM');
        expect(hostOf(tester).value, DateTime.utc(2026, 7, 5, 9, 15));
        // A moment, wherever it was written.
        await pasteDate(tester, '2026-06-18T23:30:00-02:00');
        expect(hostOf(tester).value, DateTime.utc(2026, 6, 19, 1, 30));
      }, variant: desktop);

      testWidgets('stays in it when a day is picked', (tester) async {
        await openDate(tester, _host(editor, initial: _value));
        await openCalendar(tester);
        expect(
          tester.getSemantics(find.bySemanticsLabel(RegExp('June 18,'))),
          isSemantics(isSelected: true),
        );
        await pickDay(tester, 'June 23');
        expect(hostOf(tester).value, DateTime.utc(2026, 6, 23, 14, 30));
      }, variant: desktop);

      testWidgets('stays in it as a time alone', (tester) async {
        await openDate(
          tester,
          _host(editor, initial: _value, granularity: DateGranularity.time),
        );
        await _typeHour(tester, '', '15');
        expect(hostOf(tester).value, DateTime.utc(2026, 6, 18, 15, 30));
        await pasteDate(tester, '4:45 PM');
        expect(hostOf(tester).value, DateTime.utc(2026, 6, 18, 16, 45));
      }, variant: desktop);

      testWidgets('has the hour a local clock skips', (tester) async {
        // In Paris, New York and Santiago: 2 to 3, and midnight to 1.
        for (final day in [
          DateTime.utc(2026, 3, 29),
          DateTime.utc(2026, 3, 8),
          DateTime.utc(2026, 9, 6),
        ]) {
          final date =
              '${'${day.month}'.padLeft(2, '0')}/'
              '${'${day.day}'.padLeft(2, '0')}/2026';
          for (final hour in ['02', '00']) {
            await openDate(
              tester,
              _host(editor, initial: day.add(const Duration(hours: 9))),
            );
            await typeDate(tester, '$date ${hour}30');
            final expected = day.add(
              Duration(hours: int.parse(hour), minutes: 30),
            );
            expect(hostOf(tester).value, expected);
            await pasteDate(tester, '$date 08:00');
            await pasteDate(tester, '$date $hour:30');
            expect(hostOf(tester).value, expected);
          }
          // A day picked keeps the hour it does not have here.
          await openDate(
            tester,
            _host(
              editor,
              initial: day.add(const Duration(days: 1, hours: 2, minutes: 30)),
            ),
          );
          await pickDay(
            tester,
            '${day.month == 9 ? 'September' : 'March'} '
            '${day.day}',
          );
          expect(
            hostOf(tester).value,
            day.add(const Duration(hours: 2, minutes: 30)),
          );
        }
      }, variant: desktop);

      testWidgets('is the same date when it is typed again', (tester) async {
        await openDate(tester, _host(editor, initial: _value));
        await typeDate(tester, '06/18/2026 1430');
        await leaveField(tester);
        expect(hostOf(tester).value, _value);
        if (editor != DateEditorStyle.segmented) {
          expect(hostOf(tester).reported, isEmpty);
        }
        // As the value it still is, another one takes the place of the text.
        hostOf(tester).put(DateTime.utc(2026, 7, 4, 9, 15));
        await tester.pump();
        expect(shownIn(tester).first, startsWith('07'));
      }, variant: desktop);

      testWidgets('leaves its clock to the one entered once it is emptied', (
        tester,
      ) async {
        for (final entry in [
          () => typeDate(tester, '07/04/2026 0915'),
          () => pasteDate(tester, 'Jul 4, 2026 9:15 AM'),
          () => pickDay(tester, 'July 4'),
        ]) {
          await openDate(
            tester,
            _host(editor, initial: DateTime.utc(2026, 7, 18, 9, 15)),
          );
          if (editor == DateEditorStyle.segmented) {
            await tester.tap(find.bySemanticsLabel('Clear date'), kind: .mouse);
            await tester.pumpAndSettle();
          } else {
            await emptyText(tester);
          }
          expect(hostOf(tester).value, isNull);
          if (editor != DateEditorStyle.inline) {
            // The popover may close in between.
            await openEditor(tester);
            await openEditor(tester);
          }
          await entry();
          final value = hostOf(tester).value!;
          expect(value.isUtc, isTrue);
          expect(DateUtils.isSameDay(value, DateTime.utc(2026, 7, 4)), isTrue);
        }
      }, variant: desktop);
    });

    testWidgets('${editor.name}: a field that had no date reports local ones, '
        'and so does one with a local date', (tester) async {
      for (final initial in [null, DateTime(2026, 6, 2, 9, 15)]) {
        for (final entry in [
          () => typeDate(tester, '06/18/2026 0915'),
          () => pasteDate(tester, 'Jun 18, 2026 9:15 AM'),
        ]) {
          await openDate(tester, _host(editor, initial: initial));
          await entry();
          expect(hostOf(tester).value, DateTime(2026, 6, 18, 9, 15));
        }
        await openDate(tester, _host(editor, initial: initial));
        await pickDay(tester, 'June 18');
        expect(
          hostOf(tester).value,
          DateTime(2026, 6, 18, 9, initial == null ? 0 : 15),
        );
      }
    }, variant: desktop);

    testWidgets('${editor.name}: bounds are days on their own clocks', (
      tester,
    ) async {
      // The 10th in UTC, which is the 9th or the 11th in some zones.
      for (final (min, max) in [
        (DateTime.utc(2026, 6, 10, 23, 59), DateTime.utc(2026, 6, 12)),
        (DateTime(2026, 6, 10, 23, 59), DateTime(2026, 6, 12)),
      ]) {
        for (final initial in [
          DateTime.utc(2026, 6, 11, 14, 30),
          DateTime(2026, 6, 11, 14, 30),
        ]) {
          await openDate(
            tester,
            DateHost(
              key: UniqueKey(),
              initial: initial,
              min: min,
              max: max,
              editor: editor,
              granularity: DateGranularity.dateTime,
            ),
          );
          for (final (day, inside) in [
            (9, false),
            (10, true),
            (12, true),
            (13, false),
          ]) {
            await pasteDate(tester, 'Jun $day, 2026 00:05');
            expect(hostOf(tester).value!.day == day, inside, reason: '$day');
            expect(
              messageOf(tester),
              inside
                  ? isNull
                  : 'Enter a date from Jun 10, 2026 to Jun 12, 2026',
            );
            expect(hostOf(tester).value!.isUtc, initial.isUtc);
          }
        }
      }
    }, variant: desktop);
  }

  for (final editor in DateEditorStyle.values) {
    testWidgets('${editor.name}: a date typed keeps the time there was, by a '
        'day whose clock skips it', (tester) async {
      final time = editor == DateEditorStyle.segmented ? '' : '0230';
      for (final (initial, first, last, typed, expected)
          in <(DateTime, DateTime?, DateTime?, String, DateTime)>[
            // By 29 March in Paris, outside too.
            for (final last in [null, DateTime(2026, 3, 20)])
              (
                DateTime(2026, 1, 29, 2, 30),
                DateTime(2026),
                last,
                '03/12/2026',
                DateTime(2026, 3, 12, 2, 30),
              ),
            // By 8 March in New York.
            (
              DateTime(2026, 1, 8, 2, 30),
              null,
              null,
              '03/12/2026',
              DateTime(2026, 3, 12, 2, 30),
            ),
            // By 6 September in Santiago, which starts at 1.
            (
              DateTime(2026, 8, 6),
              null,
              null,
              '09/12/2026',
              DateTime(2026, 9, 12),
            ),
          ]) {
        final midnight = initial.hour == 0;
        await openDate(
          tester,
          DateHost(
            key: UniqueKey(),
            initial: initial,
            min: first,
            max: last,
            editor: editor,
            granularity: midnight
                ? DateGranularity.date
                : DateGranularity.dateTime,
          ),
        );
        await typeDate(tester, midnight ? typed : '$typed$time');
        expect(hostOf(tester).value, expected);
        // A date typed on that day finds it again too.
        if (midnight || last != null) continue;
        final skipped = initial.day == 29 ? '03/29/2026' : '03/08/2026';
        await typeDate(tester, '$skipped$time');
        await leaveField(tester);
        if (editor == DateEditorStyle.segmented) {
          await typeDate(tester, '03/12/2026');
          expect(hostOf(tester).value, expected);
        }
      }
    }, variant: desktop);
  }

  testWidgets('the cells take the time typed, on a day whose clock skips it '
      'too', (tester) async {
    for (final day in [29, 8]) {
      await openDate(
        tester,
        DateHost(
          key: UniqueKey(),
          initial: DateTime(2026, 3, day, 9),
          granularity: DateGranularity.dateTime,
        ),
      );
      await typeDate(tester, '0215', cell: 3);
      expect(hostOf(tester).value, DateTime(2026, 3, day, 2, 15));
      await typeDate(tester, '12', cell: 1);
      expect(hostOf(tester).value, DateTime(2026, 3, 12, 2, 15));
      // One the app gives is the one to start from.
      hostOf(tester).put(DateTime(2026, 3, day, 3, 15));
      await tester.pumpAndSettle();
      await typeDate(tester, '12', cell: 1);
      expect(hostOf(tester).value, DateTime(2026, 3, 12, 3, 15));
    }
  }, variant: desktop);

  testWidgets('the cells keep the clock of a date outside, with an app that '
      'keeps what it is told on another', (tester) async {
    for (final (initial, keep) in <(DateTime, DateTime? Function(DateTime?))>[
      (_value, (d) => d?.toLocal()),
      (DateTime(2026, 6, 18, 14, 30), (d) => d?.toUtc()),
    ]) {
      final date = initial.isUtc ? DateTime.utc : DateTime.new;
      for (final (correct, expected) in <(Future<void> Function(), DateTime)>[
        (() => typeDate(tester, '19', cell: 1), date(2026, 7, 19, 14, 30)),
        (() => pickDay(tester, 'June 19'), date(2026, 6, 19, 14, 30)),
      ]) {
        await openDate(
          tester,
          DateHost(
            key: UniqueKey(),
            initial: initial,
            min: DateTime(2026, 6, 10),
            max: DateTime(2026, 7, 20),
            granularity: DateGranularity.dateTime,
            keep: keep,
          ),
        );
        // July is told, and the date before it given back, within a frame.
        await typeDate(tester, '07/25', frames: false);
        expect(hostOf(tester).reported, hasLength(3));
        expect(hostOf(tester).value, keep(initial));
        expect(shownIn(tester), ['07', '25', '2026', '14', '30']);
        await correct();
        expect(hostOf(tester).value, keep(expected));
      }
    }
  }, variant: desktop);

  group('in a form', () {
    ValueFormController<(DateTime, DateTime?)> form(
      (DateTime, DateTime?) initial,
      List<(DateTime, DateTime?)> saved,
    ) => ValueFormController(
      read: (s) => (s.date('starts').value, s.dateOrNull('ends').value),
      write: (s, dates) {
        s.date('starts').set(dates.$1);
        s.dateOrNull('ends').set(dates.$2);
      },
      initial: initial,
      onSubmit: (dates) async => saved.add(dates),
    );

    Future<void> pump(
      WidgetTester tester,
      ValueFormController<(DateTime, DateTime?)> form,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(defaultTokens),
          home: Scaffold(
            body: ValueForm(
              controller: form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DateField(
                    form.scope.date('starts'),
                    label: 'Starts',
                    granularity: DateGranularity.dateTime,
                    min: DateTime(2026, 6, 10),
                    max: DateTime(2026, 6, 20),
                  ),
                  OptionalDateField(
                    form.scope.dateOrNull('ends'),
                    label: 'Ends',
                    granularity: DateGranularity.dateTime,
                    min: DateTime(2026, 6, 10),
                  ),
                  FormActions(controller: form),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    DateTime? ends(ValueFormController<(DateTime, DateTime?)> form) =>
        form.scope.dateOrNull('ends').value;

    Future<void> press(WidgetTester tester, Finder target) async {
      await tester.tap(target, kind: .mouse);
      await tester.pumpAndSettle();
    }

    testWidgets('what is saved is in UTC and inside the bounds', (
      tester,
    ) async {
      final saved = <(DateTime, DateTime?)>[];
      final controller = form((
        DateTime.utc(2026, 6, 15, 14, 30),
        DateTime.utc(2026, 6, 18, 14, 30),
      ), saved);
      addTearDown(controller.dispose);
      await pump(tester, controller);

      // Outside, there is nothing to save.
      await press(tester, find.byType(DateBody).first);
      await typeDate(tester, '06/25/2026 1530');
      expect(
        find.text('Enter a date from Jun 10, 2026 to Jun 20, 2026'),
        findsOneWidget,
      );
      expect(controller.isDirty, isFalse);
      await tester.tapAt(const Offset(400, 590), kind: .mouse);
      await tester.pumpAndSettle();
      expect(find.byType(Calendar), findsNothing);
      expect(controller.isDirty, isFalse);

      // The same date typed again is no change either.
      await press(tester, find.byType(DateBody).first);
      await typeDate(tester, '06/15/2026 1430');
      expect(controller.isDirty, isFalse);

      await typeDate(tester, '15', cell: 3);
      await tester.tapAt(const Offset(400, 590), kind: .mouse);
      await tester.pumpAndSettle();

      // Emptied and filled again.
      await press(tester, find.bySemanticsLabel('Clear date'));
      expect(ends(controller), isNull);
      await press(tester, find.byType(DateBody).last);
      await pasteDate(tester, 'Jun 9, 2026 12:00');
      expect(ends(controller), isNull);
      expect(find.text('Enter Jun 10, 2026 or later'), findsOneWidget);
      await pasteDate(tester, 'Jun 19, 2026 12:00');
      await tester.tapAt(const Offset(400, 590), kind: .mouse);
      await tester.pumpAndSettle();

      await press(tester, find.text('Save'));
      expect(saved, [
        (DateTime.utc(2026, 6, 15, 15, 30), DateTime.utc(2026, 6, 19, 12)),
      ]);
      expect(controller.isDirty, isFalse);
    }, variant: desktop);
  });
}
