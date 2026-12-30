import 'package:admin_ui/admin_ui.dart' show AdminLanguages, adminEn;
import 'package:admin_ui/l10n/ja.dart';
import 'package:admin_ui/src/common/ui/calendar.dart';
import 'package:admin_ui/src/common/ui/clear_button.dart';
import 'package:admin_ui/src/common/ui/date_range_picker.dart';
import 'package:admin_ui/src/common/ui/field_chrome.dart';
import 'package:admin_ui/src/common/ui/tappable.dart';
import 'package:admin_ui/src/theme/theme.dart';
import 'package:admin_ui/src/theme/themes/ant.dart';
import 'package:admin_ui/src/theme/tokens.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _languages = AdminLanguages([adminEn, adminJa]);

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(
    body: Center(child: SizedBox(width: 320, child: child)),
  ),
);

void main() {
  testWidgets('trigger shows the formatted span', (tester) async {
    await tester.pumpWidget(
      _host(
        DateRangePicker(
          today: DateTime(2026, 6, 12),
          value: DateTimeRange(
            start: DateTime(2026, 6, 8),
            end: DateTime(2026, 6, 14),
          ),
          onChanged: (_) {},
        ),
      ),
    );
    expect(find.text('Jun 8 – Jun 14'), findsOneWidget);
  });

  testWidgets('a span outside this year has the year on both days', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    Future<void> show(DateTime start, DateTime end, {String? locale}) =>
        tester.pumpWidget(
          MaterialApp(
            locale: locale == null ? null : Locale(locale),
            supportedLocales: _languages.locales,
            localizationsDelegates: _languages.delegates,
            home: Scaffold(
              body: DateRangePicker(
                today: DateTime(2026, 6, 12),
                value: DateTimeRange(start: start, end: end),
                onChanged: (_) {},
              ),
            ),
          ),
        );

    await show(DateTime(2026), DateTime(2026, 12, 31));
    expect(find.text('Jan 1 – Dec 31'), findsOneWidget);

    await show(DateTime(2025), DateTime(2025, 12, 31));
    expect(find.text('Jan 1, 2025 – Dec 31, 2025'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Date range\nJan 1, 2025 – Dec 31, 2025'),
      findsOneWidget,
    );

    // One end in this year is not enough to leave it out.
    await show(DateTime(2025, 12, 29), DateTime(2026, 1, 4));
    expect(find.text('Dec 29, 2025 – Jan 4, 2026'), findsOneWidget);
    await show(DateTime(2026, 12, 28), DateTime(2027, 1, 3));
    expect(find.text('Dec 28, 2026 – Jan 3, 2027'), findsOneWidget);

    await show(DateTime(2025, 6, 8), DateTime(2025, 6, 8));
    expect(find.text('Jun 8, 2025'), findsOneWidget);

    await show(DateTime(2025), DateTime(2025, 12, 31), locale: 'ja');
    await tester.pump();
    expect(find.text('2025年1月1日〜2025年12月31日'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('without a today, this year is the clock\'s', (tester) async {
    final year = DateTime.now().year;
    Future<void> show(int year) => tester.pumpWidget(
      _host(
        DateRangePicker(
          value: DateTimeRange(
            start: DateTime(year, 6, 8),
            end: DateTime(year, 6, 14),
          ),
        ),
      ),
    );
    await show(year);
    expect(find.text('Jun 8 – Jun 14'), findsOneWidget);
    await show(year - 1);
    expect(
      find.text('Jun 8, ${year - 1} – Jun 14, ${year - 1}'),
      findsOneWidget,
    );
  });

  group('a text that does not fit', () {
    const text = 'Dec 17, 2025 – Jan 15, 2026';
    final span = DateTimeRange(
      start: DateTime(2025, 12, 17),
      end: DateTime(2026, 1, 15),
    );

    Widget host({required double width, bool readOnly = false}) => MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: width,
            child: DateRangePicker(
              today: DateTime(2026, 1, 15),
              value: span,
              onChanged: readOnly ? null : (_) {},
            ),
          ),
        ),
      ),
    );

    /// The picker's own text is one; a tip with it, when [shown], another.
    void expectWhole(bool shown) =>
        expect(find.text(text), findsNWidgets(shown ? 2 : 1));

    Future<void> hover(
      WidgetTester tester,
      TestGesture mouse,
      Finder over,
    ) async {
      await mouse.moveTo(tester.getCenter(over));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
    }

    testWidgets(
      'is whole in a tip under the mouse, which a text that fits has not',
      (tester) async {
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        final picker = find.byType(DateRangePicker);

        for (final readOnly in [false, true]) {
          await tester.pumpWidget(host(width: 600, readOnly: readOnly));
          await hover(tester, mouse, picker);
          expectWhole(false);

          // As the room goes and comes back.
          await tester.pumpWidget(host(width: 260, readOnly: readOnly));
          await hover(tester, mouse, picker);
          expectWhole(true);
          await tester.pumpWidget(host(width: 600, readOnly: readOnly));
          await tester.pumpAndSettle();
          expectWhole(false);
          await mouse.moveTo(Offset.zero);
          await tester.pumpAndSettle();
        }

        // The × has its own tip, and that one alone.
        await tester.pumpWidget(host(width: 260));
        await hover(tester, mouse, find.byType(ClearButton));
        expect(find.text('Clear dates'), findsOneWidget);
        expectWhole(false);
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.macOS,
        TargetPlatform.windows,
      }),
    );

    testWidgets(
      'is whole in a tip while the keyboard focus is on it',
      (tester) async {
        Future<void> tab() async {
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          await tester.pumpAndSettle();
        }

        await tester.pumpWidget(host(width: 260));
        await tester.pumpAndSettle();
        expectWhole(false);
        await tab();
        expectWhole(true);

        await tab();
        expect(find.text('Clear dates'), findsOneWidget);
        expectWhole(false);

        // Back on the text, then into the calendar and out of it.
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shift);
        await tab();
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shift);
        expect(find.text('Clear dates'), findsNothing);
        expectWhole(true);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(find.byType(Calendar), findsOneWidget);
        expectWhole(false);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.byType(Calendar), findsNothing);
        expectWhole(true);
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.macOS,
        TargetPlatform.windows,
      }),
    );

    testWidgets(
      'has no tip once it is read-only and fits, nor after a click '
      'closes the calendar',
      (tester) async {
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        Future<void> click(Offset at) async {
          await mouse.moveTo(at);
          await mouse.down(at);
          await mouse.up();
          await tester.pumpAndSettle();
        }

        await tester.pumpWidget(host(width: 420));
        await click(tester.getCenter(find.text(text)));
        expect(find.byType(Calendar), findsOneWidget);
        await click(const Offset(780, 580));
        expect(find.byType(Calendar), findsNothing);
        expectWhole(false);

        // The room its × and its chevron leave is enough for the text.
        await tester.pumpWidget(host(width: 420, readOnly: true));
        await tester.pumpAndSettle();
        await hover(tester, mouse, find.byType(DateRangePicker));
        expectWhole(false);
      },
      variant: const TargetPlatformVariant({
        TargetPlatform.macOS,
        TargetPlatform.windows,
      }),
    );

    testWidgets('is read once, and keeps the focus as it is cut', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(host(width: 600));
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      final focus = FocusManager.instance.primaryFocus;
      expect(
        focus!.context!.findAncestorWidgetOfExactType<FieldTrigger>(),
        isNotNull,
      );

      await tester.pumpWidget(host(width: 260));
      await tester.pumpAndSettle();
      expect(FocusManager.instance.primaryFocus, same(focus));
      expect(
        tester.getSemantics(find.bySemanticsLabel('Date range\n$text')),
        isSemantics(isFocused: true, tooltip: ''),
      );
      semantics.dispose();
    });

    testWidgets('has a natural width, which holds it', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: IntrinsicWidth(
                child: DateRangePicker(
                  today: DateTime(2026, 1, 15),
                  value: span,
                  onChanged: (_) {},
                ),
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expectWhole(false);
    });
  });

  testWidgets('placeholder when empty', (tester) async {
    await tester.pumpWidget(
      _host(DateRangePicker(onChanged: (_) {}, hint: 'Pick…')),
    );
    expect(find.text('Pick…'), findsOneWidget);
  });

  testWidgets('a preset selects a relative span and closes', (tester) async {
    DateTimeRange? picked;
    await tester.pumpWidget(
      _host(
        DateRangePicker(
          today: DateTime(2026, 6, 12),
          onChanged: (r) => picked = r,
        ),
      ),
    );

    await tester.tap(find.byType(DateRangePicker));
    await tester.pumpAndSettle();
    expect(find.text('Last 7 days'), findsOneWidget);

    await tester.tap(find.text('Last 7 days'));
    await tester.pumpAndSettle();

    expect(picked, isNotNull);
    expect(picked!.start, DateTime(2026, 6, 6));
    expect(picked!.end, DateTime(2026, 6, 12));
    // Popover dismissed.
    expect(find.text('Last 7 days'), findsNothing);
  });

  testWidgets('clear affordance resets to null', (tester) async {
    DateTimeRange? value = DateTimeRange(
      start: DateTime(2026, 6, 8),
      end: DateTime(2026, 6, 14),
    );
    bool? clearedToNull;
    await tester.pumpWidget(
      _host(
        DateRangePicker(
          value: value,
          onChanged: (r) => clearedToNull = r == null,
        ),
      ),
    );
    await tester.tap(find.byIcon(Icons.close_rounded));
    expect(clearedToNull, isTrue);
  });

  testWidgets('read-only (null onChanged) does not open', (tester) async {
    await tester.pumpWidget(
      _host(
        DateRangePicker(
          value: DateTimeRange(
            start: DateTime(2026, 6, 8),
            end: DateTime(2026, 6, 14),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(DateRangePicker));
    await tester.pumpAndSettle();
    expect(find.text('Last 7 days'), findsNothing);
  });

  testWidgets('selected preset and empty label use the text-safe roles', (
    tester,
  ) async {
    const palette = antPalette;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(AdminTokens.from(palette: palette)),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 320,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DateRangePicker(onChanged: (_) {}, hint: 'Pick…'),
                  DateRangePicker(
                    today: DateTime(2026, 6, 12),
                    value: DateTimeRange(
                      start: DateTime(2026, 6, 6),
                      end: DateTime(2026, 6, 12),
                    ),
                    onChanged: (_) {},
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    Color color(String text) =>
        tester.widget<Text>(find.text(text)).style!.color!;
    expect(color('Pick…'), palette.placeholder);

    await tester.tap(find.text('Jun 6 – Jun 12'));
    await tester.pumpAndSettle();
    expect(color('Last 7 days'), palette.primaryText);
    final tile = tester.widget<Container>(
      find
          .ancestor(
            of: find.text('Last 7 days'),
            matching: find.byType(Container),
          )
          .first,
    );
    expect((tile.decoration! as BoxDecoration).color, palette.primarySubtle);
  });

  group('keyboard', () {
    final week = DateTimeRange(
      start: DateTime(2026, 6, 6),
      end: DateTime(2026, 6, 12),
    );

    Widget host(
      ValueChanged<DateTimeRange?> onChanged, {
      DateTimeRange? value,
    }) => MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 320,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextButton(onPressed: () {}, child: const Text('Before')),
                DateRangePicker(
                  today: DateTime(2026, 6, 12),
                  value: value,
                  onChanged: onChanged,
                ),
              ],
            ),
          ),
        ),
      ),
    );

    bool focused(WidgetTester tester, String text) =>
        Focus.of(tester.element(find.text(text))).hasPrimaryFocus;

    Future<void> key(WidgetTester tester, LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
    }

    /// The calendar day holding keyboard focus, by its spoken date.
    String? focusedDay(WidgetTester tester) => tester
        .widgetList<Tappable>(
          find.descendant(
            of: find.byType(Calendar),
            matching: find.byType(Tappable),
          ),
        )
        .where((t) => t.focusNode?.hasPrimaryFocus ?? false)
        .firstOrNull
        ?.semanticLabel;

    testWidgets('Tab reaches the trigger; Enter opens it on the calendar, '
        'the preset still marked', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(host((_) {}, value: week));
      await key(tester, LogicalKeyboardKey.tab); // Before
      await key(tester, LogicalKeyboardKey.tab);
      final trigger = find
          .descendant(
            of: find.byType(DateRangePicker),
            matching: find.byType(GestureDetector),
          )
          .first;
      expect(
        tester.getSemantics(trigger),
        isSemantics(
          label: 'Date range\nJun 6 – Jun 12',
          isButton: true,
          isFocused: true,
          hasExpandedState: true,
          isExpanded: false,
        ),
      );

      await key(tester, LogicalKeyboardKey.enter);
      expect(find.text('Today'), findsOneWidget);
      expect(focusedDay(tester), 'Start date Saturday, June 6, 2026');
      expect(
        tester.getSemantics(find.text('Last 7 days')),
        isSemantics(isSelected: true, isButton: true),
      );
      semantics.dispose();
    });

    testWidgets('↓ opens it; Shift+Tab reaches the presets, where the '
        'arrows, Home and End walk them and Enter picks one', (tester) async {
      DateTimeRange? picked;
      await tester.pumpWidget(host((r) => picked = r));
      await key(tester, LogicalKeyboardKey.tab);
      await key(tester, LogicalKeyboardKey.tab);
      await key(tester, LogicalKeyboardKey.arrowDown);
      expect(focusedDay(tester), 'Friday, June 12, 2026, Today');

      // Back past the next- and previous-month buttons.
      for (var i = 0; i < 3; i++) {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shift);
        await key(tester, LogicalKeyboardKey.tab);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shift);
      }
      expect(focused(tester, 'Today'), isTrue, reason: 'none selected');

      await key(tester, LogicalKeyboardKey.arrowDown);
      expect(focused(tester, 'Last 7 days'), isTrue);
      await key(tester, LogicalKeyboardKey.end);
      expect(focused(tester, 'Year to date'), isTrue);
      await key(tester, LogicalKeyboardKey.home);
      expect(focused(tester, 'Today'), isTrue);
      await key(tester, LogicalKeyboardKey.arrowDown);
      await key(tester, LogicalKeyboardKey.enter);

      expect(picked, week);
      expect(find.text('Today'), findsNothing);
      expect(
        focused(tester, 'Select range'),
        isTrue,
        reason: 'focus back on the trigger',
      );
    });

    testWidgets('a day picked from the keyboard closes it and returns focus', (
      tester,
    ) async {
      DateTimeRange? picked;
      await tester.pumpWidget(host((r) => picked = r));
      await key(tester, LogicalKeyboardKey.tab);
      await key(tester, LogicalKeyboardKey.tab);
      await key(tester, LogicalKeyboardKey.enter); // opens on today, the 12th
      await key(tester, LogicalKeyboardKey.enter); // start
      await key(tester, LogicalKeyboardKey.arrowRight);
      await key(tester, LogicalKeyboardKey.arrowRight);
      await key(tester, LogicalKeyboardKey.enter); // end

      expect(
        picked,
        DateTimeRange(start: DateTime(2026, 6, 12), end: DateTime(2026, 6, 14)),
      );
      expect(find.byType(Calendar), findsNothing);
      expect(focused(tester, 'Select range'), isTrue);
    });

    testWidgets('Tab past the calendar closes it', (tester) async {
      await tester.pumpWidget(host((_) {}, value: week));
      await key(tester, LogicalKeyboardKey.tab);
      await key(tester, LogicalKeyboardKey.tab);
      await key(tester, LogicalKeyboardKey.enter);
      expect(find.byType(Calendar), findsOneWidget);
      await key(tester, LogicalKeyboardKey.tab);
      expect(find.byType(Calendar), findsNothing);
    });

    testWidgets('Escape closes it after a tap and returns focus', (
      tester,
    ) async {
      await tester.pumpWidget(host((_) {}, value: week));
      await tester.tap(find.text('Jun 6 – Jun 12'));
      await tester.pumpAndSettle();
      expect(find.text('Today'), findsOneWidget);

      await key(tester, LogicalKeyboardKey.escape);
      expect(find.text('Today'), findsNothing);
      expect(focused(tester, 'Jun 6 – Jun 12'), isTrue);
    });

    testWidgets('the clear is its own Tab stop and keeps the trigger height', (
      tester,
    ) async {
      await tester.pumpWidget(host((_) {}));
      final empty = tester.getSize(find.byType(FieldChrome)).height;

      DateTimeRange? cleared = week;
      await tester.pumpWidget(host((r) => cleared = r, value: week));
      expect(tester.getSize(find.byType(FieldChrome)).height, empty);

      await key(tester, LogicalKeyboardKey.tab); // Before
      await key(tester, LogicalKeyboardKey.tab); // the trigger
      await key(tester, LogicalKeyboardKey.tab); // the clear
      await key(tester, LogicalKeyboardKey.enter);
      expect(cleared, isNull);
      expect(
        find.text('Today'),
        findsNothing,
        reason: 'the popover stays shut',
      );
    });

    testWidgets('the clear control is a labelled 24px target', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(host((_) {}, value: week));
      final clear = find.descendant(
        of: find.byType(ClearButton),
        matching: find.byType(GestureDetector),
      );
      expect(tester.getSize(clear), const Size(24, 24));
      expect(
        tester.getSemantics(clear),
        isSemantics(label: 'Clear dates', isButton: true),
      );
      semantics.dispose();
    });
  });
}
