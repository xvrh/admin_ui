import 'dart:ui' show Tristate;

import 'package:admin_ui/admin_ui.dart';
import 'package:admin_ui/l10n/fr.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May'];

const _one = [
  ChartSeries('Revenue', [1200.5, 1900, 1400, 2300, 2100]),
];
const _two = [
  ChartSeries('This year', [1200, 1900, 1400, 2300, 2100]),
  ChartSeries('Last year', [900, 1100, double.nan, 1500]),
];

const _slices = [
  ChartSlice('Online', 50),
  ChartSlice('Shop', 45),
  ChartSlice('Phone', 5),
];

Widget _host(
  Widget child, {
  double width = 600,
  TextDirection direction = TextDirection.ltr,
}) => MaterialApp(
  theme: buildAppTheme(defaultTokens),
  home: Scaffold(
    body: Directionality(
      textDirection: direction,
      child: Align(
        alignment: Alignment.center,
        child: SizedBox(width: width, child: child),
      ),
    ),
  ),
);

/// Thirty days of June, one reading at each midnight.
LineChart _june({String Function(DateTime)? formatTime, int hour = 0}) =>
    LineChart.time(
      formatTime: formatTime,
      series: [
        ChartTimeSeries('Revenue', [
          for (var d = 1; d <= 30; d++) (DateTime(2026, 6, d, hour), d * 100.0),
        ]),
      ],
    );

Future<TestGesture> _mouse(WidgetTester tester) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: Offset.zero);
  addTearDown(mouse.removePointer);
  return mouse;
}

/// The texts of the card, top to bottom and start to end; none while it is
/// away.
List<String> _card(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(
      of: find.byType(IntrinsicWidth),
      matching: find.byType(Text),
    ),
  ))
    text.data!,
];

Rect _cardRect(WidgetTester tester) =>
    tester.getRect(find.byType(IntrinsicWidth));

/// Where the chart draws, its axes included.
Rect _drawn<T extends Widget>(WidgetTester tester) => tester.getRect(
  find.descendant(of: find.byType(T), matching: find.byType(CustomPaint)).first,
);

/// A point of the chart over the category named [label] on its axis.
Offset _over<T extends Widget>(WidgetTester tester, String label) => Offset(
  // The card may name it too.
  tester.getCenter(find.text(label).first).dx,
  _drawn<T>(tester).center.dy,
);

/// The point [turn] around the ring of a 160 wide donut, from its top.
Offset _onRing(WidgetTester tester, double turn) =>
    tester.getCenter(_ring) +
    Offset.fromDirection((turn - 0.25) * 2 * 3.14159265, 69);

final Finder _ring = find.byWidgetPredicate(
  (w) => w is SizedBox && w.width == 160 && w.height == 160,
);

/// What a screen reader is told of the chart, in its order.
List<String> _spoken<T extends Widget>(WidgetTester tester) {
  final labels = <String>[];
  void visit(SemanticsNode node) {
    if (node.label.isNotEmpty) labels.add(node.label);
    final children = node.debugListChildrenInOrder(
      DebugSemanticsDumpOrder.traversalOrder,
    );
    children.forEach(visit);
  }

  visit(
    tester.getSemantics(
      find
          .descendant(of: find.byType(T), matching: find.byType(CustomPaint))
          .first,
    ),
  );
  return labels;
}

Future<void> _key(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pump();
}

void main() {
  setUpAll(() => initializeDateFormatting());

  group('pointing', () {
    testWidgets('at a line shows the nearest point at once, and leaving puts '
        'it away', (tester) async {
      await tester.pumpWidget(
        _host(const LineChart(series: _one, labels: _months)),
      );
      final mouse = await _mouse(tester);
      expect(_card(tester), isEmpty);

      await mouse.moveTo(_over<LineChart>(tester, 'Jan'));
      await tester.pump();
      expect(_card(tester), ['Jan', '1,200.5']);

      final feb = _over<LineChart>(tester, 'Feb');
      final mar = _over<LineChart>(tester, 'Mar');
      await mouse.moveTo(Offset.lerp(feb, mar, 0.49)!);
      await tester.pump();
      expect(_card(tester), ['Feb', '1,900']);
      await mouse.moveTo(Offset.lerp(feb, mar, 0.51)!);
      await tester.pump();
      expect(_card(tester), ['Mar', '1,400']);

      await mouse.moveTo(Offset.zero);
      await tester.pump();
      expect(_card(tester), isEmpty);
      expect(tester.binding.transientCallbackCount, 0);
    });

    testWidgets('at several series names each, with a dash for no value', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(const LineChart(series: _two, labels: _months)),
      );
      final mouse = await _mouse(tester);
      await mouse.moveTo(_over<LineChart>(tester, 'Feb'));
      await tester.pump();
      expect(_card(tester), [
        'Feb',
        'This year',
        '1,900',
        'Last year',
        '1,100',
      ]);
      // One not finite, and one the shorter series does not have.
      for (final month in ['Mar', 'May']) {
        await mouse.moveTo(_over<LineChart>(tester, month));
        await tester.pump();
        expect(_card(tester).last, '—', reason: month);
      }
    });

    testWidgets('reads the names under the plot, not those beside it', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(const LineChart(series: _one, labels: _months)),
      );
      final mouse = await _mouse(tester);
      await mouse.moveTo(tester.getCenter(find.text('Apr')));
      await tester.pump();
      expect(_card(tester).first, 'Apr');
      await mouse.moveTo(tester.getCenter(find.text('2K')));
      await tester.pump();
      expect(_card(tester), isEmpty);
    });

    testWidgets('at a bar chart reads the whole column, an empty one too', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const BarChart(
            stacked: true,
            series: [
              ChartSeries('Web', [40, 0, 38]),
              ChartSeries('Shop', [30, 0, 42]),
            ],
            labels: ['Q1', 'Q2', 'Q3'],
          ),
        ),
      );
      final mouse = await _mouse(tester);
      final q2 = tester.getCenter(find.text('Q2'));
      await mouse.moveTo(Offset(q2.dx + 60, _drawn<BarChart>(tester).top + 10));
      await tester.pump();
      expect(_card(tester), ['Q2', 'Web', '0', 'Shop', '0']);
    });

    testWidgets('at a slice shows its value and its share, and its centre '
        'shows none', (tester) async {
      await tester.pumpWidget(_host(const DonutChart(slices: _slices)));
      final mouse = await _mouse(tester);
      for (final (turn, card) in [
        (0.25, ['Online', '50', '50%']),
        (0.75, ['Shop', '45', '45%']),
        (0.98, ['Phone', '5', '5.0%']),
      ]) {
        await mouse.moveTo(_onRing(tester, turn));
        await tester.pump();
        expect(_card(tester), card);
      }
      await mouse.moveTo(tester.getCenter(_ring));
      await tester.pump();
      expect(_card(tester), isEmpty);
    });

    testWidgets('a donut of nothing has no slice to point at', (tester) async {
      await tester.pumpWidget(
        _host(
          const DonutChart(
            slices: [ChartSlice('A', 0), ChartSlice('B', double.nan)],
          ),
        ),
      );
      final mouse = await _mouse(tester);
      await mouse.moveTo(_onRing(tester, 0.3));
      await tester.pump();
      expect(_card(tester), isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a page scrolled under a still pointer opens none', (
      tester,
    ) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpWidget(
        _host(
          ListView(
            controller: scroll,
            children: const [
              SizedBox(height: 700),
              LineChart(series: _one, labels: _months),
              SizedBox(height: 700),
            ],
          ),
        ),
      );
      final mouse = await _mouse(tester);
      await mouse.moveTo(const Offset(400, 300));
      await tester.pump();
      scroll.jumpTo(500);
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byType(LineChart)).contains(const Offset(400, 300)),
        isTrue,
      );
      expect(_card(tester), isEmpty);

      await mouse.moveTo(const Offset(402, 300));
      await tester.pump();
      expect(_card(tester), isNotEmpty);
      final before = _cardRect(tester);
      scroll.jumpTo(520);
      await tester.pumpAndSettle();
      expect(_cardRect(tester).top, before.top - 20, reason: 'it goes along');
      scroll.jumpTo(0);
      await tester.pumpAndSettle();
      expect(_card(tester), isEmpty);
    });

    testWidgets('new data is read in place, and none puts the card away', (
      tester,
    ) async {
      Future<void> pump(List<double> values) => tester.pumpWidget(
        _host(LineChart(series: [ChartSeries('A', values)], labels: _months)),
      );
      await pump([1, 2, 3, 4, 5]);
      final mouse = await _mouse(tester);
      await mouse.moveTo(_over<LineChart>(tester, 'May'));
      await tester.pump();
      expect(_card(tester), ['May', '5']);
      await pump([1, 2, 3, 4, 50]);
      await tester.pump();
      expect(_card(tester), ['May', '50']);
      await pump([1, 2, 3]);
      await tester.pump();
      expect(_card(tester), isEmpty);
      expect(tester.takeException(), isNull);
    });
  });

  group('the card', () {
    testWidgets('stands beside the point, on the side with room', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(600, 400)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _host(const LineChart(series: _one, labels: _months)),
      );
      final mouse = await _mouse(tester);
      final feb = _over<LineChart>(tester, 'Feb');
      await mouse.moveTo(feb);
      await tester.pump();
      expect(_cardRect(tester).left, greaterThan(feb.dx + 5));
      final may = _over<LineChart>(tester, 'May');
      await mouse.moveTo(may);
      await tester.pump();
      expect(_cardRect(tester).right, lessThan(may.dx - 5));
    });

    testWidgets('stands off the ring all the way around it', (tester) async {
      final mouse = await _mouse(tester);
      for (final direction in TextDirection.values) {
        await tester.pumpWidget(
          _host(
            DonutChart(
              showLegend: false,
              slices: [
                for (var i = 0; i < 24; i++) ChartSlice('Slice number $i', 1),
              ],
            ),
            direction: direction,
          ),
        );
        final ring = tester.getCenter(_ring);
        for (var i = 0; i < 24; i++) {
          await mouse.moveTo(_onRing(tester, (i + 0.5) / 24));
          await tester.pump();
          expect(_card(tester).first, 'Slice number $i');
          final card = _cardRect(tester);
          final nearest = Offset(
            ring.dx.clamp(card.left, card.right),
            ring.dy.clamp(card.top, card.bottom),
          );
          expect(
            (nearest - ring).distance,
            greaterThan(80),
            reason: '$direction, slice $i',
          );
        }
      }
    });

    testWidgets('lets the pointer through, and is no text of the page', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const SelectionArea(
            child: LineChart(series: _one, labels: _months),
          ),
        ),
      );
      final mouse = await _mouse(tester);
      await mouse.moveTo(_over<LineChart>(tester, 'Feb'));
      await tester.pump();
      await mouse.moveTo(_cardRect(tester).centerRight);
      await tester.pump();
      expect(_card(tester).first, 'Mar');
      final value = tester.renderObject<RenderBox>(
        find
            .descendant(
              of: find.byType(IntrinsicWidth),
              matching: find.byType(RichText),
            )
            .last,
      );
      expect((value as dynamic).registrar, isNull);
    });

    testWidgets('a long name is cut, never its value, at a large text size', (
      tester,
    ) async {
      final mouse = await _mouse(tester);
      for (final scale in [1.0, 2.0]) {
        await tester.pumpWidget(
          MediaQuery.withClampedTextScaling(
            minScaleFactor: scale,
            maxScaleFactor: scale,
            child: _host(
              DonutChart(
                showLegend: false,
                slices: [ChartSlice('A very long name ' * 8, 1234567.25)],
              ),
            ),
          ),
        );
        await mouse.moveTo(_onRing(tester, 0.25));
        await tester.pump();
        expect(tester.takeException(), isNull);
        final value = find.text('1,234,567.25');
        expect(tester.getRect(value).width, greaterThan(60));
        expect(
          tester.renderObject<RenderBox>(value).size.width,
          greaterThanOrEqualTo(
            tester
                .renderObject<RenderBox>(value)
                .getMaxIntrinsicWidth(double.infinity),
          ),
        );
        await mouse.moveTo(Offset.zero);
        await tester.pump();
      }
    });

    testWidgets('more series than the screen has room for are no error', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          LineChart(
            showLegend: false,
            series: [
              for (var i = 0; i < 60; i++) ChartSeries('Series $i', [1.0 + i]),
            ],
            labels: const ['Jan'],
          ),
        ),
      );
      final mouse = await _mouse(tester);
      await mouse.moveTo(_drawn<LineChart>(tester).center);
      await tester.pump();
      expect(_card(tester), contains('Series 0'));
      expect(tester.takeException(), isNull);
    });

    testWidgets('a chart outside any overlay or app shows none, and is no '
        'error', (tester) async {
      await tester.pumpWidget(
        Theme(
          data: buildAppTheme(defaultTokens),
          child: const Directionality(
            textDirection: TextDirection.ltr,
            child: MediaQuery(
              data: MediaQueryData(),
              child: LineChart(series: _one, labels: _months),
            ),
          ),
        ),
      );
      final mouse = await _mouse(tester);
      await mouse.moveTo(_drawn<LineChart>(tester).center);
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(_card(tester), isEmpty);
    });

    testWidgets('showReadout: false shows nothing and takes no Tab', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          const Column(
            children: [
              LineChart(showReadout: false, series: _one, labels: _months),
              DonutChart(showReadout: false, slices: _slices),
            ],
          ),
        ),
      );
      final mouse = await _mouse(tester);
      await mouse.moveTo(_over<LineChart>(tester, 'Feb'));
      await tester.pump();
      expect(_card(tester), isEmpty);
      await mouse.moveTo(_onRing(tester, 0.2));
      await tester.pump();
      expect(_card(tester), isEmpty);
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_card(tester), isEmpty);
      expect(_spoken<DonutChart>(tester).first, 'Online: 50, 50%');
      semantics.dispose();
    });
  });

  group('what it says', () {
    testWidgets('a day at midnight is a date; a reading in the day has its '
        'time, with seconds where minutes repeat', (tester) async {
      final mouse = await _mouse(tester);
      Future<String> title(LineChart chart) async {
        await tester.pumpWidget(_host(chart));
        await mouse.moveTo(Offset.zero);
        await tester.pump();
        await mouse.moveTo(
          _drawn<LineChart>(tester).topRight + const Offset(-1, 40),
        );
        await tester.pump();
        return _card(tester).first.replaceAll('\u202f', ' ');
      }

      expect(await title(_june()), 'Tue, Jun 30, 2026');
      expect(await title(_june(hour: 15)), 'Tue, Jun 30, 2026 3:00 PM');
      expect(
        await title(
          LineChart.time(
            series: [
              ChartTimeSeries('A', [
                for (var s = 0; s < 40; s += 10)
                  (DateTime(2026, 6, 30, 9, 5, s), 1.0 + s),
              ]),
            ],
          ),
        ),
        'Tue, Jun 30, 2026 9:05:30 AM',
      );
      expect(await title(_june(formatTime: (t) => 'Day ${t.day}')), 'Day 30');
    });

    testWidgets('an instant lists the series read then', (tester) async {
      await tester.pumpWidget(
        _host(
          LineChart.time(
            showLegend: false,
            series: [
              ChartTimeSeries('A', [
                // In any order.
                (DateTime(2026, 6, 30), 3),
                (DateTime(2026, 6), 1),
              ]),
              ChartTimeSeries('B', [
                (DateTime(2026, 6), 10),
                (DateTime(2026, 6, 15), 20),
              ]),
            ],
          ),
        ),
      );
      final chart = _drawn<LineChart>(tester);
      final mouse = await _mouse(tester);
      await mouse.moveTo(chart.centerRight - const Offset(2, 0));
      await tester.pump();
      expect(_card(tester), ['Tue, Jun 30, 2026', 'A', '3']);
      await mouse.moveTo(chart.center);
      await tester.pump();
      expect(_card(tester), ['Mon, Jun 15, 2026', 'B', '20']);
      await mouse.moveTo(chart.centerLeft + const Offset(40, 0));
      await tester.pump();
      expect(_card(tester), ['Mon, Jun 1, 2026', 'A', '1', 'B', '10']);
    });

    testWidgets('formatValue writes the value, formatY where it is not given, '
        'and small ones keep their digits', (tester) async {
      final mouse = await _mouse(tester);
      Future<String> value(Widget chart) async {
        await tester.pumpWidget(_host(chart));
        await mouse.moveTo(Offset.zero);
        await tester.pump();
        await mouse.moveTo(
          tester.getCenter(
            find
                .descendant(
                  of: find.byWidget(chart),
                  matching: find.byType(CustomPaint),
                )
                .first,
          ),
        );
        await tester.pump();
        return _card(tester).last;
      }

      const series = [
        ChartSeries('A', [1234.5]),
      ];
      String axis(double v) => '${v.round()} EUR';
      expect(
        await value(
          LineChart(
            series: series,
            labels: const ['Jan'],
            formatY: axis,
            formatValue: (v) => '$v euros',
          ),
        ),
        '1234.5 euros',
      );
      expect(
        await value(
          BarChart(series: series, labels: const ['Jan'], formatY: axis),
        ),
        '1235 EUR',
      );
      for (final (number, text) in [
        (0.000412, '0.000412'),
        (0.05, '0.05'),
        (-0.0123456, '-0.0123'),
        (0.1 + 0.2, '0.3'),
        (1234567.0, '1,234,567'),
        (0.0, '0'),
      ]) {
        expect(
          await value(
            LineChart(
              series: [
                ChartSeries('A', [number]),
              ],
              labels: const ['Jan'],
            ),
          ),
          text,
        );
      }
    });

    testWidgets('it follows the app’s language', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(defaultTokens),
          locale: const Locale('fr'),
          supportedLocales: const [Locale('fr')],
          localizationsDelegates: const AdminLanguages([adminFr]).delegates,
          home: Scaffold(body: _june()),
        ),
      );
      await tester.pumpAndSettle();
      final mouse = await _mouse(tester);
      await mouse.moveTo(
        _drawn<LineChart>(tester).topRight + const Offset(-1, 40),
      );
      await tester.pump();
      expect(_card(tester).first, 'mar. 30 juin 2026');
      expect(_card(tester).last.replaceAll('\u202f', ' '), '3 000');
    });
  });

  group('the keyboard', () {
    testWidgets('one Tab stop, the latest point; the arrows, Home and End '
        'read the others', (tester) async {
      await tester.pumpWidget(
        _host(
          Column(
            children: [
              const LineChart(series: _one, labels: _months),
              Button('Next', onPressed: () {}),
            ],
          ),
        ),
      );
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_card(tester).first, 'May');
      await _key(tester, LogicalKeyboardKey.arrowRight);
      expect(_card(tester).first, 'May');
      await _key(tester, LogicalKeyboardKey.arrowLeft);
      expect(_card(tester).first, 'Apr');
      await _key(tester, LogicalKeyboardKey.home);
      expect(_card(tester).first, 'Jan');
      await _key(tester, LogicalKeyboardKey.arrowRight);
      expect(_card(tester).first, 'Feb');
      await _key(tester, LogicalKeyboardKey.end);
      expect(_card(tester).first, 'May');
      await _key(tester, LogicalKeyboardKey.arrowLeft);
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_card(tester), isEmpty);
      // It comes back where it was.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await _key(tester, LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      expect(_card(tester).first, 'Apr');
    });

    testWidgets('right to left, the arrows and the pointer follow the chart', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const LineChart(series: _one, labels: _months),
          direction: TextDirection.rtl,
        ),
      );
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_card(tester).first, 'May');
      await _key(tester, LogicalKeyboardKey.arrowRight);
      expect(_card(tester).first, 'Apr');
      final apr = _over<LineChart>(tester, 'Apr');
      expect(_cardRect(tester).right, lessThan(apr.dx - 5));
      final mouse = await _mouse(tester);
      await mouse.moveTo(_over<LineChart>(tester, 'Feb'));
      await tester.pump();
      expect(_card(tester).first, 'Feb');
    });

    testWidgets('a slice at a time on a donut', (tester) async {
      await tester.pumpWidget(_host(const DonutChart(slices: _slices)));
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_card(tester).first, 'Phone');
      await _key(tester, LogicalKeyboardKey.arrowLeft);
      expect(_card(tester).first, 'Shop');
    });

    testWidgets('keys with a modifier, and up and down, are the page’s', (
      tester,
    ) async {
      final heard = <LogicalKeyboardKey>[];
      await tester.pumpWidget(
        _host(
          Focus(
            canRequestFocus: false,
            onKeyEvent: (_, event) {
              if (event is KeyDownEvent) heard.add(event.logicalKey);
              return KeyEventResult.ignored;
            },
            child: const LineChart(series: _one, labels: _months),
          ),
        ),
      );
      await _key(tester, LogicalKeyboardKey.tab);
      heard.clear();
      await _key(tester, LogicalKeyboardKey.arrowUp);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      await _key(tester, LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      await tester.pump();
      expect(heard, [
        LogicalKeyboardKey.arrowUp,
        LogicalKeyboardKey.altLeft,
        LogicalKeyboardKey.arrowLeft,
      ]);
      expect(_card(tester).first, 'May');
    });

    testWidgets('the last to move is read: the pointer, then the keys again', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(const LineChart(series: _one, labels: _months)),
      );
      await _key(tester, LogicalKeyboardKey.tab);
      final mouse = await _mouse(tester);
      await mouse.moveTo(_over<LineChart>(tester, 'Feb'));
      await tester.pump();
      expect(_card(tester).first, 'Feb');
      // From where it is read.
      await _key(tester, LogicalKeyboardKey.arrowRight);
      expect(_card(tester).first, 'Mar');
      await mouse.moveTo(_over<LineChart>(tester, 'Jan'));
      await tester.pump();
      await mouse.moveTo(Offset.zero);
      await tester.pump();
      expect(_card(tester).first, 'Mar');
    });

    testWidgets('Escape puts the card away and closes no dialog; the next one '
        'does', (tester) async {
      await tester.pumpWidget(
        _host(
          Builder(
            builder: (context) => Button(
              'Open',
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => const Dialog(
                  child: SizedBox(
                    width: 500,
                    child: LineChart(series: _one, labels: _months),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      final mouse = await _mouse(tester);
      final feb = _over<LineChart>(tester, 'Feb');
      await mouse.moveTo(feb);
      await tester.pump();
      expect(_card(tester), isNotEmpty);

      await _key(tester, LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(_card(tester), isEmpty);
      expect(find.byType(LineChart), findsOneWidget);
      // It stays away until the pointer has left.
      await mouse.moveTo(feb + const Offset(4, 0));
      await tester.pump();
      expect(_card(tester), isEmpty);
      await mouse.moveTo(Offset.zero);
      await tester.pump();
      await mouse.moveTo(feb);
      await tester.pump();
      expect(_card(tester), isNotEmpty);
      await mouse.moveTo(Offset.zero);
      await tester.pump();

      await _key(tester, LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(LineChart), findsNothing);
    });

    testWidgets('a chart gone while it is read leaves Escape to the page', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(const LineChart(series: _one, labels: _months)),
      );
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_card(tester), isNotEmpty);
      await tester.pumpWidget(_host(const SizedBox()));
      await _key(tester, LogicalKeyboardKey.escape);
      expect(tester.takeException(), isNull);
      expect(_card(tester), isEmpty);
    });
  });

  group('a finger', () {
    testWidgets('held down reads, moves on, and stays until the next touch', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        _host(
          GestureDetector(
            onTap: () => taps++,
            child: const LineChart(series: _one, labels: _months),
          ),
        ),
      );
      final feb = _over<LineChart>(tester, 'Feb');
      await tester.tapAt(feb);
      await tester.pump();
      expect(_card(tester), isEmpty);
      expect(taps, 1, reason: 'a tap is still what holds the chart’s');

      final finger = await tester.startGesture(feb);
      await tester.pump(kLongPressTimeout + kPressTimeout);
      expect(_card(tester).first, 'Feb');
      await finger.moveTo(_over<LineChart>(tester, 'Apr'));
      await tester.pump();
      expect(_card(tester).first, 'Apr');
      await finger.up();
      await tester.pump();
      expect(_card(tester).first, 'Apr');
      await tester.tapAt(const Offset(5, 5));
      await tester.pump();
      expect(_card(tester), isEmpty);
    });

    testWidgets('hovers in a browser once it is lifted, which reads nothing '
        'and keeps what it read until the next touch', (tester) async {
      await tester.pumpWidget(
        _host(const LineChart(series: _one, labels: _months)),
      );
      final feb = _over<LineChart>(tester, 'Feb');
      Future<void> hover() async {
        tester.binding.handlePointerEvent(
          PointerHoverEvent(kind: PointerDeviceKind.touch, position: feb),
        );
        await tester.pump();
      }

      await tester.tapAt(feb);
      await hover();
      expect(_card(tester), isEmpty);
      await tester.longPressAt(feb);
      await hover();
      expect(_card(tester).first, 'Feb');
      await tester.tapAt(const Offset(5, 5));
      await tester.pump();
      expect(_card(tester), isEmpty);
    });

    testWidgets('dragged scrolls the page', (tester) async {
      await tester.pumpWidget(
        _host(
          ListView(
            children: const [
              LineChart(series: _one, labels: _months),
              SizedBox(height: 900),
            ],
          ),
        ),
      );
      final at = tester.getCenter(find.byType(LineChart));
      await tester.dragFrom(at, const Offset(0, -80));
      await tester.pumpAndSettle();
      expect(tester.getCenter(find.byType(LineChart)).dy, lessThan(at.dy - 40));
      expect(_card(tester), isEmpty);
    });
  });

  group('a screen reader', () {
    testWidgets('is told each point with its values, not the axes', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(const LineChart(series: _one, labels: _months)),
      );
      expect(_spoken<LineChart>(tester), [
        'Jan: 1,200.5',
        'Feb: 1,900',
        'Mar: 1,400',
        'Apr: 2,300',
        'May: 2,100',
      ]);
      await tester.pumpWidget(
        _host(
          const LineChart(series: _two, labels: _months, showLegend: false),
        ),
      );
      expect(
        _spoken<LineChart>(tester)[2],
        'Mar: This year: 1,400, Last year: —',
      );
      semantics.dispose();
    });

    testWidgets('is told each slice once, in the order of the ring', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(const DonutChart(slices: _slices, center: Text('100 orders'))),
      );
      expect(
        _spoken<DonutChart>(tester),
        unorderedEquals([
          '100 orders',
          'Online: 50, 50%',
          'Shop: 45, 45%',
          'Phone: 5, 5.0%',
        ]),
      );
      expect(
        [
          for (final label in _spoken<DonutChart>(tester))
            if (label != '100 orders') label.split(':').first,
        ],
        ['Online', 'Shop', 'Phone'],
      );
      expect(find.semantics.byLabel('Shop'), findsNothing);
      semantics.dispose();
    });

    testWidgets('follows the keyboard, and takes it to a point', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(const LineChart(series: _one, labels: _months)),
      );
      SemanticsNode node(String label) =>
          find.semantics.byLabel(label).evaluate().single;
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.arrowLeft);
      expect(node('Apr: 2,300').flagsCollection.isFocused, Tristate.isTrue);
      expect(node('May: 2,100').flagsCollection.isFocused, Tristate.isFalse);
      tester.semantics.performAction(
        find.semantics.byLabel('Feb: 1,900'),
        SemanticsAction.focus,
      );
      await tester.pump();
      expect(_card(tester).first, 'Feb');
      semantics.dispose();
    });
  });
}
