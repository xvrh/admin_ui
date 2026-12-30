import 'dart:math' as math;

import 'package:admin_ui/admin_ui.dart';
import 'package:admin_ui/src/common/ui/chart.dart' show chartSeriesColors;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import 'shipped_palettes.dart';

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun'];

Widget _host(
  Widget child, {
  AdminPalette palette = irisPalette,
  double width = 400,
  double textScale = 1,
}) => MaterialApp(
  theme: buildAppTheme(AdminTokens.from(palette: palette)),
  home: MediaQuery.withClampedTextScaling(
    minScaleFactor: textScale,
    maxScaleFactor: textScale,
    child: Scaffold(
      body: Center(
        child: SizedBox(width: width, child: child),
      ),
    ),
  ),
);

/// Every call [T]'s painter made on the canvas, as (method, arguments).
List<(Symbol, List<dynamic>)> _calls<T extends Widget>() {
  final calls = <(Symbol, List<dynamic>)>[];
  expect(
    find.descendant(of: find.byType(T), matching: find.byType(CustomPaint)),
    paints..everything((method, args) {
      calls.add((method, args));
      return true;
    }),
  );
  return calls;
}

/// The corner a bar's far end takes: the theme's small radius, within half
/// its width and its length.
double _cap(RRect bar) =>
    math.min(defaultRadii.radiusSmall, math.min(bar.width / 2, bar.height));

List<RRect> _rrects<T extends Widget>() => [
  for (final (method, args) in _calls<T>())
    if (method == #drawRRect) args[0] as RRect,
];

/// The rects of the category labels the chart shows, left to right.
List<Rect> _xLabels(WidgetTester tester, List<String> labels) {
  final rects = [
    for (final label in labels)
      if (find.text(label).evaluate().isNotEmpty)
        tester.getRect(find.text(label)),
  ];
  return rects..sort((a, b) => a.left.compareTo(b.left));
}

/// The names on the value axis of a chart given no category label, from its
/// bottom to its top.
List<String> _yLabels(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(find.byType(Text))) text.data!,
];

/// The paths [T] strokes: a line chart's lines, in the series' order.
List<Path> _strokes<T extends Widget>() => [
  for (final (method, args) in _calls<T>())
    if (method == #drawPath && (args[1] as Paint).style == PaintingStyle.stroke)
      args[0] as Path,
];

/// The centres of the dots [T] draws, each once.
List<Offset> _dots<T extends Widget>() => [
  for (final (method, args) in _calls<T>())
    if (method == #drawCircle && (args[2] as Paint).style == .fill)
      args[0] as Offset,
];

/// The painter of the only [T] on screen.
CustomPainter _painter<T extends Widget>(WidgetTester tester) => tester
    .widget<CustomPaint>(
      find.descendant(of: find.byType(T), matching: find.byType(CustomPaint)),
    )
    .painter!;

const _missing = [double.nan, double.infinity, double.negativeInfinity];

void main() {
  group('value axis', () {
    testWidgets('no two ticks read the same where the values move little', (
      tester,
    ) async {
      for (final (values, names) in [
        (
          const [12010.0, 12060.0, 12180.0],
          ['12K', '12.05K', '12.1K', '12.15K', '12.2K'],
        ),
        (
          const [1204.0, 1219.0],
          ['1.2K', '1.205K', '1.21K', '1.215K', '1.22K'],
        ),
        (
          const [99.91, 99.99],
          ['99.9', '99.92', '99.94', '99.96', '99.98', '100'],
        ),
        (const [1.0812, 1.0879], ['1.08', '1.082', '1.084', '1.086', '1.088']),
        // Past the turn from one unit to the next.
        (
          const [999000.0, 1001000.0],
          ['999K', '999.5K', '1M', '1.0005M', '1.001M'],
        ),
        (
          const [-12180.0, -12010.0],
          ['-12.2K', '-12.15K', '-12.1K', '-12.05K', '-12K'],
        ),
      ]) {
        await tester.pumpWidget(
          _host(
            LineChart(series: [ChartSeries('S', values)], labels: const []),
          ),
        );
        expect(_yLabels(tester), names, reason: '$values');

        await tester.pumpWidget(
          _host(
            LineChart.time(
              series: [
                ChartTimeSeries('S', [
                  for (final (i, v) in values.indexed)
                    (DateTime.utc(2026, 3, 1 + i), v),
                ]),
              ],
            ),
          ),
        );
        expect(_yLabels(tester).take(names.length), names, reason: '$values');
      }

      for (var level = 1.0; level < 10; level += 0.7) {
        for (final share in [0.05, 0.02, 0.01, 0.005, 0.0005]) {
          for (final unit in [0.01, 1.0, 1e3, 1e6]) {
            final low = level * unit;
            await tester.pumpWidget(
              _host(
                LineChart(
                  series: [
                    ChartSeries('S', [low, low * (1 + share)]),
                  ],
                  labels: const [],
                ),
              ),
            );
            final names = _yLabels(tester);
            expect(
              names.toSet(),
              hasLength(names.length),
              reason: '$low and ${share * 100}% more: $names',
            );
          }
        }
      }
    });

    testWidgets('ticks that already differ keep three digits', (tester) async {
      for (final (values, names) in [
        (const [0.0, 1200.0], ['0', '500', '1K', '1.5K']),
        (const [4.61, 4.68], ['4.6', '4.62', '4.64', '4.66', '4.68']),
        (const [48200.0, 49100.0], ['48.2K', '48.4K', '48.6K', '48.8K']),
      ]) {
        await tester.pumpWidget(
          _host(
            LineChart(series: [ChartSeries('S', values)], labels: const []),
          ),
        );
        expect(_yLabels(tester).take(names.length), names, reason: '$values');
      }
    });

    testWidgets('a bar chart of many ticks tells them apart too', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const BarChart(
            yTicks: 400,
            series: [
              ChartSeries('S', [1219]),
            ],
            labels: [],
          ),
        ),
      );
      final names = _yLabels(tester);
      expect(names, containsAll(['1.2K', '1.205K', '1.21K']));
      expect(names.toSet(), hasLength(names.length));
    });

    testWidgets('formatY names the ticks whatever it says', (tester) async {
      String format(double v) => '${(v / 1000).round()}k';
      for (final chart in [
        LineChart(
          formatY: format,
          series: const [
            ChartSeries('S', [12010, 12180]),
          ],
          labels: const [],
        ),
        BarChart(
          formatY: format,
          series: const [
            ChartSeries('S', [400]),
          ],
          labels: const [],
        ),
      ]) {
        await tester.pumpWidget(_host(chart));
        expect(_yLabels(tester).toSet(), isNot(hasLength(greaterThan(2))));
        expect(_yLabels(tester).length, greaterThan(2));
      }
    });
  });

  group('a point no line reaches', () {
    testWidgets('is a dot when it is the only one of its series', (
      tester,
    ) async {
      final day = DateTime.utc(2026, 3, 3);
      for (final chart in [
        const LineChart(
          series: [
            ChartSeries('Orders', [12]),
          ],
          labels: ['Mar'],
        ),
        for (final area in [false, true])
          LineChart.time(
            area: area,
            series: [
              ChartTimeSeries('Orders', [(day, 12)]),
            ],
          ),
      ]) {
        await tester.pumpWidget(_host(chart));
        final size = tester.getSize(find.byType(LineChart));
        final dot = _dots<LineChart>().single;
        expect(dot.dx, inExclusiveRange(0, size.width));
        expect(dot.dy, inExclusiveRange(0, size.height));
      }

      // Beside a series of several, which gets no dots.
      await tester.pumpWidget(
        _host(
          LineChart.time(
            series: [
              ChartTimeSeries('Orders', [(day, 12)]),
              ChartTimeSeries('Returns', [
                (day.subtract(const Duration(days: 2)), 4),
                (day.add(const Duration(days: 2)), 9),
              ]),
            ],
          ),
        ),
      );
      expect(_dots<LineChart>(), hasLength(1));
    });

    testWidgets('is a dot in a sparkline that marks no end', (tester) async {
      await tester.pumpWidget(_host(const Sparkline([5], showDot: false)));
      expect(_dots<Sparkline>(), hasLength(1));

      await tester.pumpWidget(_host(const Sparkline([5, 6], showDot: false)));
      expect(_dots<Sparkline>(), isEmpty);
    });
  });

  group('a value that is not finite', () {
    for (final gap in _missing) {
      testWidgets('$gap breaks the line and leaves the axis alone', (
        tester,
      ) async {
        for (final curved in [true, false]) {
          Widget chart(double third) => _host(
            LineChart(
              curved: curved,
              area: true,
              series: [
                ChartSeries('Average', [12, 14, third, 13, 15, 12]),
              ],
              labels: _months,
            ),
          );
          await tester.pumpWidget(chart(13));
          final names = _yLabels(tester);
          final whole = _strokes<LineChart>().single.getBounds();

          await tester.pumpWidget(chart(gap));
          expect(_yLabels(tester), names);
          final [before, after] = [
            for (final path in _strokes<LineChart>()) path.getBounds(),
          ];
          final step = whole.width / 5;
          expect(before.left, closeTo(whole.left, 0.01));
          expect(before.right, closeTo(whole.left + step, 0.01));
          expect(after.left, closeTo(whole.left + 3 * step, 0.01));
          expect(after.right, closeTo(whole.right, 0.01));
          expect(_dots<LineChart>(), isEmpty);

          // The fill breaks with the line.
          final fills = [
            for (final (method, args) in _calls<LineChart>())
              if (method == #drawPath && (args[1] as Paint).shader != null)
                (args[0] as Path).getBounds(),
          ];
          expect(fills, hasLength(2));
          expect(fills.first.right, closeTo(before.right, 0.01));
          expect(fills.last.left, closeTo(after.left, 0.01));
        }
      });

      testWidgets('$gap has no bar, alone, in a group or in a stack', (
        tester,
      ) async {
        await tester.pumpWidget(
          _host(
            BarChart(
              series: [
                ChartSeries('Average', [12, gap, 14]),
              ],
              labels: const ['Jan', 'Feb', 'Mar'],
            ),
          ),
        );
        for (final text in ['0', '5', '10', '15', 'Jan', 'Feb', 'Mar']) {
          expect(find.text(text), findsOneWidget, reason: text);
        }
        expect(_rrects<BarChart>(), hasLength(2));

        for (final stacked in [false, true]) {
          Widget chart(double middle) => _host(
            BarChart(
              stacked: stacked,
              series: [
                const ChartSeries('Direct', [4, 4]),
                ChartSeries('Referral', [3, middle]),
                const ChartSeries('Social', [2, 2]),
              ],
              labels: const ['Q1', 'Q2'],
            ),
          );
          await tester.pumpWidget(chart(0));
          final none = _rrects<BarChart>();
          expect(none, hasLength(5));
          await tester.pumpWidget(chart(gap));
          expect(_rrects<BarChart>(), none, reason: 'as a 0 draws');
        }
      });

      testWidgets('$gap breaks a sparkline and leaves out its bar', (
        tester,
      ) async {
        await tester.pumpWidget(_host(Sparkline([4, 7, gap, 5, 9, gap])));
        final size = tester.getSize(find.byType(Sparkline));
        final lines = _strokes<Sparkline>();
        expect(lines, hasLength(2));
        for (final line in lines) {
          expect(line.getBounds().isFinite, isTrue);
          expect((Offset.zero & size).contains(line.getBounds().center), true);
        }
        // The last value there is.
        expect(
          _dots<Sparkline>().single.dx,
          closeTo(lines.last.getBounds().right, 0.01),
        );

        // Two equal values with nothing between them are not joined.
        await tester.pumpWidget(_host(Sparkline([5, gap, 5], showDot: false)));
        expect(_strokes<Sparkline>(), isEmpty);
        expect(_dots<Sparkline>(), hasLength(2));

        await tester.pumpWidget(_host(const BarSparkline([4, 7, 5])));
        final bars = _rrects<BarSparkline>();
        await tester.pumpWidget(_host(BarSparkline([4, 7, gap])));
        expect(_rrects<BarSparkline>(), bars.take(2));

        // With no last value, no bar stands for "now".
        Future<List<Color>> colors(double last) async {
          await tester.pumpWidget(
            _host(BarSparkline([4, 7, last], highlightLast: true)),
          );
          return [
            for (final (method, args) in _calls<BarSparkline>())
              if (method == #drawRRect) (args[1] as Paint).color,
          ];
        }

        final [muted, _, now] = await colors(5);
        expect(now, isNot(muted));
        expect(await colors(gap), [muted, muted]);
      });

      testWidgets('$gap is no slice, no arc and a row without a bar', (
        tester,
      ) async {
        List<double> sweeps<T extends Widget>() => [
          for (final (method, args) in _calls<T>())
            if (method == #drawArc) args[2] as double,
        ];
        Widget donut(double middle) => _host(
          DonutChart(
            slices: [
              const ChartSlice('Online', 3),
              ChartSlice('Phone', middle),
              const ChartSlice('Shop', 1),
            ],
          ),
        );
        await tester.pumpWidget(donut(0));
        final two = sweeps<DonutChart>();
        expect(two, hasLength(2));
        await tester.pumpWidget(donut(gap));
        expect(sweeps<DonutChart>(), two);
        expect(find.text('Phone'), findsOneWidget);

        // Past its end, infinity is a full ring: a quota of 0 is exceeded by
        // any use of it.
        await tester.pumpWidget(_host(Center(child: ProgressRing(value: gap))));
        expect(
          sweeps<ProgressRing>().single,
          gap == double.infinity ? 2 * math.pi : 0,
        );

        await tester.pumpWidget(
          _host(
            BarList(
              items: [
                BarListItem('Phone', gap),
                const BarListItem('Shop', 1),
                const BarListItem('Online', 4),
              ],
              // Never asked for a value there is not.
              formatValue: (v) => '${v.toInt()}',
            ),
          ),
        );
        final rows = ['Online', 'Shop', 'Phone'];
        final tops = [
          for (final row in rows) tester.getTopLeft(find.text(row)).dy,
        ];
        expect(tops, [...tops]..sort());
        expect(find.text('—'), findsOneWidget);
        final bars = find.descendant(
          of: find.byType(BarList),
          matching: find.byType(Container),
        );
        final widths = [
          for (var i = 0; i < 3; i++) tester.getSize(bars.at(i)).width,
        ];
        expect(widths[1], closeTo(widths[0] / 4, 0.01));
        expect(widths[2], 0);
      });

      testWidgets('$gap throughout draws an empty chart', (tester) async {
        final values = [gap, gap];
        for (final chart in [
          LineChart(
            area: true,
            series: [ChartSeries('A', values)],
            labels: const ['Jan', 'Feb'],
          ),
          LineChart.time(
            series: [
              ChartTimeSeries('A', [
                for (final (i, v) in values.indexed)
                  (DateTime.utc(2026, 3, 1 + i), v),
              ]),
            ],
          ),
          for (final stacked in [false, true])
            BarChart(
              stacked: stacked,
              series: [ChartSeries('A', values)],
              labels: const ['Jan', 'Feb'],
            ),
        ]) {
          await tester.pumpWidget(_host(KeyedSubtree(child: chart)));
          expect(tester.takeException(), isNull);
          final body = find.byType(KeyedSubtree).last;
          final plot = find.descendant(
            of: body,
            matching: find.byType(SizedBox),
          );
          expect(tester.getSize(plot).height, 220);
          expect(find.byType(Text), findsNothing);
          expect(
            find.descendant(of: body, matching: find.byType(CustomPaint)),
            findsNothing,
          );
        }

        await tester.pumpWidget(_host(Sparkline(values)));
        expect(find.byType(Sparkline), paintsNothing);
        await tester.pumpWidget(_host(BarSparkline(values)));
        expect(find.byType(BarSparkline), paintsNothing);
      });
    }

    testWidgets('a lone reading between two gaps is a dot', (tester) async {
      await tester.pumpWidget(
        _host(
          const LineChart(
            series: [
              ChartSeries('Average', [12, 13, double.nan, 14, double.nan, 12]),
            ],
            labels: _months,
          ),
        ),
      );
      final dots = _dots<LineChart>();
      expect(dots, hasLength(2));
      final chart = tester.getTopLeft(find.byType(LineChart));
      for (final (i, month) in ['Apr', 'Jun'].indexed) {
        expect(
          chart.dx + dots[i].dx,
          closeTo(tester.getCenter(find.text(month)).dx, 0.5),
        );
      }
    });

    testWidgets('an instant without a value breaks a line over time, in any '
        'order, and still counts in its span', (tester) async {
      final day = DateTime.utc(2026, 3);
      LineChart chart(double fourth) => LineChart.time(
        series: [
          ChartTimeSeries('Score', [
            (day.add(const Duration(days: 4)), fourth),
            (day, 5),
            (day.add(const Duration(days: 2)), double.nan),
            (day.add(const Duration(days: 1)), 6),
            (day.add(const Duration(days: 3)), 7),
          ]),
        ],
      );
      await tester.pumpWidget(_host(chart(8)));
      expect(_strokes<LineChart>(), hasLength(2));
      final right = _strokes<LineChart>().last.getBounds().right;

      await tester.pumpWidget(_host(chart(double.nan)));
      final last = _dots<LineChart>().single.dx;
      final step = _strokes<LineChart>().first.getBounds().width;
      expect(last, closeTo(right - step, 0.5));
      expect(find.text('Mar 5'), findsOneWidget);
    });

    testWidgets('a chart with a gap paints once, however often it is built', (
      tester,
    ) async {
      const values = [12.0, double.nan, 14.0];
      const series = [ChartSeries('A', values)];
      const labels = ['Jan', 'Feb', 'Mar'];
      // One theme: a new one is animated to.
      final theme = buildAppTheme(defaultTokens);
      Future<CustomPainter> paint<T extends Widget>(Widget chart) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(body: Center(child: chart)),
          ),
        );
        await tester.pumpAndSettle();
        return _painter<T>(tester);
      }

      Future<void> check<T extends Widget>(T Function(Key key) build) async {
        final first = await paint<T>(build(const ValueKey('chart')));
        final again = await paint<T>(build(const ValueKey('chart')));
        expect(again, isNot(same(first)));
        expect(again.shouldRepaint(first), isFalse, reason: '$T');
      }

      await check((key) => LineChart(key: key, series: series, labels: labels));
      await check((key) => BarChart(key: key, series: series, labels: labels));
      await check((key) => Sparkline(values, key: key));
      await check((key) => BarSparkline(values, key: key));
      await check((key) => ProgressRing(key: key, value: double.nan));
    });

    testWidgets('a loading chart reads none', (tester) async {
      const series = [
        ChartSeries('A', [double.nan, double.nan]),
        ChartSeries('B', [1, double.infinity]),
      ];
      for (final chart in [
        const LineChart(loading: true, series: series, labels: []),
        const BarChart(loading: true, series: series, labels: []),
        const BarList(
          loading: true,
          items: [BarListItem('A', double.nan), BarListItem('B', 1)],
        ),
      ]) {
        await tester.pumpWidget(_host(chart));
        expect(tester.takeException(), isNull);
        expect(find.byType(Skeleton), findsWidgets);
        expect(find.text('—'), findsNothing);
      }
    });
  });

  group('LineChart axis', () {
    testWidgets('shows the first and last labels inside the chart', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const LineChart(
            series: [
              ChartSeries('Visits', [3, 5, 4, 6, 5, 7]),
            ],
            labels: _months,
          ),
        ),
      );

      final chart = tester.getRect(find.byType(LineChart));
      final jan = tester.getRect(find.text('Jan'));
      final jun = tester.getRect(find.text('Jun'));
      expect(jan.left, greaterThanOrEqualTo(chart.left));
      expect(jun.right, lessThanOrEqualTo(chart.right));

      // Each label stays centred on its point: the points are evenly spaced,
      // so the label centres are too.
      final centres = [for (final r in _xLabels(tester, _months)) r.center.dx];
      expect(centres, hasLength(6));
      final step = centres[1] - centres[0];
      for (var i = 1; i < centres.length; i++) {
        expect(centres[i] - centres[i - 1], closeTo(step, 0.01));
      }
    });

    testWidgets('keeps long end labels inside a narrow chart', (tester) async {
      const labels = [
        'Q1 2025 (actual)',
        'Q2 2025',
        'Q3 2025',
        'Q4 2025',
        'Q1 2026',
        'Q2 2026 (forecast)',
      ];
      await tester.pumpWidget(
        _host(
          width: 420,
          const LineChart(
            series: [
              ChartSeries('Visits', [3, 5, 4, 6, 5, 7]),
            ],
            labels: labels,
          ),
        ),
      );

      final chart = tester.getRect(find.byType(LineChart));
      final shown = _xLabels(tester, labels);
      expect(find.text(labels.last), findsOneWidget);
      expect(shown.first.left, greaterThanOrEqualTo(chart.left));
      expect(shown.last.right, lessThanOrEqualTo(chart.right));
      for (var i = 1; i < shown.length; i++) {
        expect(shown[i].left, greaterThanOrEqualTo(shown[i - 1].right));
      }
    });

    testWidgets('thins a crowded axis to every k-th label, from the last', (
      tester,
    ) async {
      final labels = [for (var i = 1; i <= 24; i++) 'W$i'];
      await tester.pumpWidget(
        _host(
          width: 300,
          LineChart(
            series: [
              ChartSeries('Visits', [for (var i = 0; i < 24; i++) i % 5.0]),
            ],
            labels: labels,
          ),
        ),
      );

      final shown = [
        for (final (i, label) in labels.indexed)
          if (find.text(label).evaluate().isNotEmpty) i,
      ];
      expect(shown.last, 23, reason: 'the latest point is named');
      expect(shown.length, inInclusiveRange(2, labels.length - 1));
      final stride = shown[1] - shown[0];
      for (var i = 1; i < shown.length; i++) {
        expect(shown[i] - shown[i - 1], stride, reason: 'evenly spaced');
      }
      final rects = _xLabels(tester, labels);
      for (var i = 1; i < rects.length; i++) {
        expect(rects[i].left, greaterThanOrEqualTo(rects[i - 1].right));
      }
    });

    testWidgets('an empty label is neither shown nor counted', (tester) async {
      // Every 14th of 90 days named, counted back from the last: blanks
      // between them must not crowd the names out.
      final labels = [
        for (var i = 0; i < 90; i++) (89 - i) % 14 == 0 ? 'Day ${i + 1}' : '',
      ];
      await tester.pumpWidget(
        _host(
          width: 600,
          LineChart(
            series: [
              ChartSeries('Visits', [for (var i = 0; i < 90; i++) i % 7.0]),
            ],
            labels: labels,
          ),
        ),
      );
      for (final label in labels.where((l) => l.isNotEmpty)) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
    });

    testWidgets('a curve stays between the two points it joins', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const LineChart(
            showDots: true,
            series: [
              ChartSeries('Score', [2, 8, 8, 3, 9, 1, 1.5]),
            ],
            labels: ['a', 'b', 'c', 'd', 'e', 'f', 'g'],
          ),
        ),
      );
      final calls = _calls<LineChart>();
      final points = [
        for (final (method, args) in calls)
          if (method == #drawCircle && (args[2] as Paint).style == .fill)
            args[0] as Offset,
      ];
      final line = [
        for (final (method, args) in calls)
          if (method == #drawPath) args[0] as Path,
      ].single;
      expect(points, hasLength(7));
      for (final metric in line.computeMetrics()) {
        for (var at = 0.0; at <= metric.length; at += 0.5) {
          final p = metric.getTangentForOffset(at)!.position;
          final k = points.lastIndexWhere((q) => q.dx <= p.dx + 1e-6);
          final a = points[k], b = points[math.min(k + 1, points.length - 1)];
          expect(
            p.dy,
            inInclusiveRange(
              math.min(a.dy, b.dy) - 0.01,
              math.max(a.dy, b.dy) + 0.01,
            ),
            reason: 'at x ${p.dx}, between $a and $b',
          );
        }
      }
    });

    testWidgets('minY and maxY fix the value axis whatever the data', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const LineChart(
            minY: 0,
            maxY: 10,
            series: [
              ChartSeries('Score', [6, 7.5, 8, 7]),
            ],
            labels: ['Q1', 'Q2', 'Q3', 'Q4'],
          ),
        ),
      );
      for (final tick in ['0', '2', '4', '6', '8', '10']) {
        expect(find.text(tick), findsOneWidget, reason: tick);
      }
      expect(find.text('12'), findsNothing);
      // The 10 line is the plot's top edge: its label centres on it.
      final ten = tester.getRect(find.text('10'));
      final grid = [
        for (final (method, args) in _calls<LineChart>())
          if (method == #drawLine) (args[0] as Offset).dy,
      ]..sort();
      expect(
        grid.first,
        closeTo(
          ten.center.dy - tester.getRect(find.byType(LineChart)).top,
          0.5,
        ),
      );
    });

    testWidgets('a value past a fixed range is cut at the plot', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const LineChart(
            maxY: 10,
            series: [
              ChartSeries('Score', [4, 14, 6]),
            ],
            labels: ['a', 'b', 'c'],
          ),
        ),
      );
      expect(find.text('10'), findsOneWidget);
      expect(find.text('14'), findsNothing);
      expect(
        find.descendant(
          of: find.byType(LineChart),
          matching: find.byType(CustomPaint),
        ),
        paints..clipRect(),
      );
    });

    testWidgets('an area closes on the zero line, not the axis floor', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const LineChart(
            area: true,
            curved: false,
            series: [
              ChartSeries('Net', [4, -3, 6]),
            ],
            labels: ['Jan', 'Feb', 'Mar'],
          ),
        ),
      );

      final calls = _calls<LineChart>();
      final floor = [
        for (final (method, args) in calls)
          if (method == #drawLine) (args[0] as Offset).dy,
      ].reduce((a, b) => a > b ? a : b);
      final fill = [
        for (final (method, args) in calls)
          if (method == #drawPath && (args[1] as Paint).shader != null)
            args[0] as Path,
      ].single;
      // The lowest point is -3, above the scale's -4 floor.
      expect(fill.getBounds().bottom, lessThan(floor - 1));
    });

    testWidgets('lays labels out with the ambient text direction', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const Directionality(
            textDirection: TextDirection.rtl,
            child: LineChart(
              series: [
                ChartSeries('Visits', [3, 5, 4]),
              ],
              labels: ['يناير', 'فبراير', 'مارس'],
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('يناير'), findsOneWidget);
    });
  });

  group('LineChart.time', () {
    /// A reading a day from [first], [days] of them, in UTC.
    List<(DateTime, double)> daily(DateTime first, int days) => [
      for (var i = 0; i < days; i++)
        (first.add(Duration(days: i)), (i * 7 % 10).toDouble()),
    ];

    testWidgets('places each reading at its instant, in any order', (
      tester,
    ) async {
      final start = DateTime.utc(2026, 3, 2, 9);
      await tester.pumpWidget(
        _host(
          width: 600,
          LineChart.time(
            showDots: true,
            series: [
              ChartTimeSeries('Score', [
                (start.add(const Duration(days: 7, hours: 1)), 5),
                (start, 6),
                (start.add(const Duration(hours: 1)), 7),
              ]),
            ],
          ),
        ),
      );
      final xs = [
        for (final (method, args) in _calls<LineChart>())
          if (method == #drawCircle && (args[2] as Paint).style == .fill)
            (args[0] as Offset).dx,
      ];
      expect(xs, hasLength(3));
      // An hour, then a week: 1 to 168.
      expect((xs[1] - xs[0]) * 168, closeTo(xs[2] - xs[1], 0.5));
    });

    testWidgets('ticks a month of days by the week, from its first day', (
      tester,
    ) async {
      // 1 March 2026 is a Sunday, where an American week starts.
      await tester.pumpWidget(
        _host(
          width: 600,
          LineChart.time(
            series: [
              ChartTimeSeries('Revenue', daily(DateTime.utc(2026, 3), 30)),
            ],
          ),
        ),
      );
      final ticks = ['Mar 1', 'Mar 8', 'Mar 15', 'Mar 22', 'Mar 29'];
      for (final tick in ticks) {
        expect(find.text(tick), findsOneWidget, reason: tick);
      }
      expect(find.text('Mar 2'), findsNothing);
      final centres = [
        for (final t in ticks) tester.getCenter(find.text(t)).dx,
      ];
      for (var i = 2; i < centres.length; i++) {
        expect(
          centres[i] - centres[i - 1],
          closeTo(centres[1] - centres[0], 0.5),
        );
      }
    });

    testWidgets('names months, and January by its year', (tester) async {
      await tester.pumpWidget(
        _host(
          width: 600,
          LineChart.time(
            series: [
              ChartTimeSeries('Visits', [
                for (var m = 10; m <= 16; m++)
                  (DateTime.utc(2025, m, 1), m.toDouble()),
              ]),
            ],
          ),
        ),
      );
      for (final tick in ['Oct', 'Nov', 'Dec', '2026', 'Feb', 'Mar', 'Apr']) {
        expect(find.text(tick), findsOneWidget, reason: tick);
      }
      expect(find.text('Jan'), findsNothing);
    });

    testWidgets('ticks hours of the day, and midnight by its date', (
      tester,
    ) async {
      final from = DateTime.utc(2026, 3, 2, 18);
      await tester.pumpWidget(
        _host(
          width: 600,
          LineChart.time(
            series: [
              ChartTimeSeries('Load', [
                (from, 3),
                (from.add(const Duration(hours: 5)), 4),
                (from.add(const Duration(hours: 12)), 2),
              ]),
            ],
          ),
        ),
      );
      final hour = DateFormat.j('en_US');
      for (final h in [18, 21, 27, 30]) {
        final tick = hour.format(DateTime.utc(2026, 3, 2, h));
        expect(find.text(tick), findsOneWidget, reason: tick);
      }
      expect(find.text('Mar 3'), findsOneWidget);
    });

    testWidgets('a single reading is named by its day', (tester) async {
      await tester.pumpWidget(
        _host(
          LineChart.time(
            series: [
              ChartTimeSeries('Score', [(DateTime.utc(2026, 3, 2, 9), 6)]),
            ],
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(find.text('Mar 2'), findsOneWidget);
    });

    testWidgets('no points draws an empty chart', (tester) async {
      await tester.pumpWidget(
        _host(const LineChart.time(series: [ChartTimeSeries('Score', [])])),
      );
      expect(tester.takeException(), isNull);
      expect(
        find.descendant(
          of: find.byType(LineChart),
          matching: find.byType(CustomPaint),
        ),
        findsNothing,
      );
    });
  });

  group('BarChart', () {
    testWidgets('rounds the top drawn segment when the last series is 0', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const BarChart(
            stacked: true,
            series: [
              ChartSeries('Direct', [4, 4]),
              ChartSeries('Referral', [3, 3]),
              ChartSeries('Social', [2, 0]),
            ],
            labels: ['Q1', 'Q2'],
          ),
        ),
      );

      final columns = <double, List<RRect>>{};
      for (final r in _rrects<BarChart>()) {
        columns.putIfAbsent(r.left, () => []).add(r);
      }
      expect(columns.values.map((c) => c.length), [3, 2]);
      for (final column in columns.values) {
        final top = column.reduce((a, b) => a.top < b.top ? a : b);
        for (final segment in column) {
          final rounded = segment == top;
          expect(segment.tlRadiusX, rounded ? _cap(segment) : 0);
          expect(segment.trRadiusX, rounded ? _cap(segment) : 0);
          expect(segment.blRadiusX, 0);
        }
      }
    });

    testWidgets('hangs negative bars down from the zero line', (tester) async {
      await tester.pumpWidget(
        _host(
          const BarChart(
            series: [
              ChartSeries('Net', [5, -5]),
            ],
            labels: ['Jan', 'Feb'],
          ),
        ),
      );

      final [up, down] = _rrects<BarChart>();
      expect(down.top, closeTo(up.bottom, 0.01));
      expect(down.bottom - down.top, closeTo(up.bottom - up.top, 0.01));
      expect(up.tlRadiusX, _cap(up));
      expect(up.blRadiusX, 0);
      expect(down.tlRadiusX, 0);
      expect(down.blRadiusX, _cap(down));
    });
  });

  group('loading', () {
    for (final scale in [1.0, 2.0]) {
      testWidgets('a bar list is as tall as it is loaded, text x$scale', (
        tester,
      ) async {
        await tester.pumpWidget(
          _host(
            const BarList(
              sort: false,
              items: [
                BarListItem('Signed up', 12),
                BarListItem('Paid', 5),
                BarListItem('Refunded', 1),
              ],
            ),
            textScale: scale,
          ),
        );
        final loaded = tester.getSize(find.byType(BarList)).height;

        final semantics = tester.ensureSemantics();
        await tester.pumpWidget(
          _host(
            const BarList(
              sort: false,
              loading: true,
              items: [
                BarListItem('Signed up', 0),
                BarListItem('Paid', 0),
                BarListItem('', 0),
              ],
            ),
            textScale: scale,
          ),
        );
        expect(tester.getSize(find.byType(BarList)).height, loaded);
        expect(find.text('Signed up'), findsOneWidget);
        expect(find.text('0'), findsNothing);
        expect(find.byType(SkeletonGroup), findsOneWidget);
        expect(find.bySemanticsLabel(RegExp('^Loading…')), findsOneWidget);
        semantics.dispose();
      });
    }

    testWidgets('a chart keeps its legend and its height', (tester) async {
      const series = [
        ChartSeries('This year', [12, 19, 14]),
        ChartSeries('Last year', [9, 11, 13]),
      ];
      final labels = _months.sublist(0, 3);
      for (final chart in [
        (bool loading) =>
            LineChart(series: series, labels: labels, loading: loading),
        (bool loading) =>
            BarChart(series: series, labels: labels, loading: loading),
      ]) {
        await tester.pumpWidget(_host(KeyedSubtree(child: chart(false))));
        final loaded = tester.getSize(find.byType(KeyedSubtree).last).height;

        await tester.pumpWidget(_host(KeyedSubtree(child: chart(true))));
        expect(tester.getSize(find.byType(KeyedSubtree).last).height, loaded);
        expect(find.text('This year'), findsOneWidget);
        expect(find.text('Jan'), findsNothing);
        expect(find.byType(Skeleton), findsWidgets);
      }
    });
  });

  group('BarList figures', () {
    const funnel = [
      BarListItem('Invited', 96, detail: '100%'),
      BarListItem('Signed up', 81, detail: '84%'),
      BarListItem('Joined a team', 64, detail: '67%'),
      BarListItem('Shared a document', 7, detail: '7%'),
    ];
    Rect rect(WidgetTester tester, String text) =>
        tester.getRect(find.text(text));

    testWidgets('a detail stands after its value, muted, in a column', (
      tester,
    ) async {
      await tester.pumpWidget(_host(const BarList(sort: false, items: funnel)));
      final list = tester.getRect(find.byType(BarList));
      final values = [
        for (final v in ['96', '81', '64', '7']) rect(tester, v),
      ];
      final details = [for (final item in funnel) rect(tester, item.detail!)];
      for (final column in [values, details]) {
        for (final cell in column) {
          expect(cell.left, column.first.left);
          expect(cell.right, column.first.right);
        }
      }
      expect(details.first.right, list.right);
      expect(details.first.left - values.first.right, AdminSpacing.md);
      final context = tester.element(find.byType(BarList));
      expect(
        tester.widget<Text>(find.text('84%')).style!.color,
        context.colors.foregroundMuted,
      );
    });

    testWidgets('every bar runs along the same track', (tester) async {
      // Both bars full: a short value no longer lends its row a longer one.
      await tester.pumpWidget(
        _host(
          const BarList(
            max: 10,
            items: [BarListItem('Many', 12000), BarListItem('Few', 10)],
          ),
        ),
      );
      final bars = find.descendant(
        of: find.byType(BarList),
        matching: find.byType(Container),
      );
      expect(bars, findsNWidgets(2));
      expect(tester.getSize(bars.first).width, tester.getSize(bars.last).width);
      expect(rect(tester, '10').left, rect(tester, '12K').left);
    });

    testWidgets('a row without a detail keeps the column for it', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const BarList(
            items: [
              BarListItem('Exported a report', 288, detail: '4,120 times'),
              BarListItem('Shared a link', 164),
            ],
          ),
        ),
      );
      expect(rect(tester, '164').right, rect(tester, '288').right);
      expect(
        rect(tester, '288').right,
        lessThan(rect(tester, '4,120 times').left),
      );
    });

    testWidgets('a list with no detail ends on its values', (tester) async {
      await tester.pumpWidget(
        _host(const BarList(items: [BarListItem('Signed up', 81)])),
      );
      expect(
        rect(tester, '81').right,
        tester.getRect(find.byType(BarList)).right,
      );
    });

    testWidgets('right to left, the details stand at the left', (tester) async {
      await tester.pumpWidget(
        _host(
          const Directionality(
            textDirection: TextDirection.rtl,
            child: BarList(sort: false, items: funnel),
          ),
        ),
      );
      final list = tester.getRect(find.byType(BarList));
      expect(rect(tester, '84%').left, list.left);
      expect(rect(tester, '84%').right, lessThan(rect(tester, '81').left));
    });

    for (final scale in [1.0, 2.0]) {
      testWidgets('loading, a detail is a pulsing bar, text x$scale', (
        tester,
      ) async {
        await tester.pumpWidget(
          _host(const BarList(sort: false, items: funnel), textScale: scale),
        );
        final loaded = tester.getSize(find.byType(BarList)).height;

        await tester.pumpWidget(
          _host(
            const BarList(
              sort: false,
              loading: true,
              items: [
                BarListItem('Invited', 0, detail: ''),
                BarListItem('Signed up', 0, detail: ''),
                BarListItem('', 0, detail: ''),
                BarListItem('', 0),
              ],
            ),
            textScale: scale,
          ),
        );
        expect(tester.takeException(), isNull);
        expect(tester.getSize(find.byType(BarList)).height, loaded);
        expect(find.text('100%'), findsNothing);
        // A value for each row and a detail for the three given one.
        expect(find.byType(SkeletonText), findsNWidgets(7));
      });
    }
  });

  group('series colours', () {
    for (final (name, palette) in [
      ('Iris Light', irisPalette),
      ('shadcn Dark', shadcnDarkPalette),
      ('Carbon Light', carbonPalette),
    ]) {
      testWidgets('$name series take the categorical ramp', (tester) async {
        await tester.pumpWidget(
          _host(
            palette: palette,
            const LineChart(
              series: [
                ChartSeries('A', [1, 2, 3]),
                ChartSeries('B', [2, 3, 1]),
                ChartSeries('C', [3, 1, 2]),
              ],
              labels: ['Jan', 'Feb', 'Mar'],
            ),
          ),
        );

        final strokes = [
          for (final (method, args) in _calls<LineChart>())
            if (method == #drawPath &&
                (args[1] as Paint).style == PaintingStyle.stroke)
              (args[1] as Paint).color.toARGB32(),
        ];
        expect(strokes, [for (final c in palette.chart.take(3)) c.toARGB32()]);
      });

      testWidgets('$name sparklines match the first chart colour', (
        tester,
      ) async {
        await tester.pumpWidget(
          _host(palette: palette, const Sparkline([1, 3, 2, 4], area: false)),
        );
        final stroke = [
          for (final (method, args) in _calls<Sparkline>())
            if (method == #drawPath) (args[1] as Paint).color.toARGB32(),
        ].single;
        expect(stroke, palette.chart.first.toARGB32());
      });
    }

    for (final MapEntry(key: name, value: palette) in shippedPalettes.entries) {
      testWidgets('$name muted sparkline bars hold 2:1 on the page', (
        tester,
      ) async {
        await tester.pumpWidget(
          _host(
            palette: palette,
            const BarSparkline([3, 5, 2, 6, 4], highlightLast: true),
          ),
        );
        final fills = [
          for (final (method, args) in _calls<BarSparkline>())
            if (method == #drawRRect) (args[1] as Paint).color,
        ];
        expect(fills, hasLength(5));
        expect(fills.last.toARGB32(), palette.chart.first.toARGB32());
        final muted = fills.first;
        expect(
          {for (final c in fills.take(4)) c.toARGB32()},
          {muted.toARGB32()},
        );
        for (final surface in [palette.surface, palette.background]) {
          expect(contrastRatio(muted, surface), greaterThanOrEqualTo(2));
        }
        expect(muted.toARGB32(), isNot(fills.last.toARGB32()));
      });
    }

    test('chartSeriesColors cycles the palette ramp', () {
      final ramp = irisPalette.chart;
      final colors = chartSeriesColors(irisPalette, ramp.length + 2);
      expect(colors.take(ramp.length), ramp);
      expect(colors.skip(ramp.length), ramp.take(2));
    });

    test('an empty ramp falls back to hues at 3:1 on surface', () {
      for (final palette in [irisPalette, shadcnDarkPalette, antPalette]) {
        final bare = palette.copyWith(chart: const []);
        for (final c in chartSeriesColors(bare, 8)) {
          expect(contrastRatio(c, bare.surface), greaterThanOrEqualTo(3));
        }
      }
    });
  });

  group('ChartCard header', () {
    const title = 'Active members';
    const subtitle = 'Signed in at least once in the last 30 days';
    const trailingKey = Key('trailing');

    Widget chartCard({
      String title = title,
      String? subtitle = subtitle,
      Widget trailing = const SizedBox(
        key: trailingKey,
        width: 320,
        height: 32,
      ),
      bool loading = false,
      bool isEmpty = false,
      TextDirection textDirection = TextDirection.ltr,
    }) => Directionality(
      textDirection: textDirection,
      child: ChartCard(
        title: title,
        subtitle: subtitle,
        trailing: trailing,
        loading: loading,
        isEmpty: isEmpty,
        bodyHeight: 120,
        chart: const SizedBox(height: 120),
      ),
    );

    Rect rect(WidgetTester tester, Finder finder) => tester.getRect(finder);
    final trailing = find.byKey(trailingKey);

    testWidgets('with room, the trailing widget sits beside the title', (
      tester,
    ) async {
      await tester.pumpWidget(_host(chartCard(), width: 900));
      final bounds = rect(tester, find.byType(ChartCard));
      final titleRect = rect(tester, find.text(title));
      expect(rect(tester, trailing).top, titleRect.top);
      expect(rect(tester, trailing).right, bounds.right - AdminSpacing.xl);
      expect(
        rect(tester, trailing).left - rect(tester, find.text(subtitle)).right,
        greaterThanOrEqualTo(AdminSpacing.lg),
      );
    });

    testWidgets('one that leaves the title under minTitleWidth goes under it', (
      tester,
    ) async {
      await tester.pumpWidget(_host(chartCard(), width: 900));
      final oneLine = rect(tester, find.text(subtitle)).height;

      await tester.pumpWidget(_host(chartCard(), width: 480));
      final titleRect = rect(tester, find.text(title));
      final subtitleRect = rect(tester, find.text(subtitle));
      // The subtitle keeps its one line.
      expect(subtitleRect.height, oneLine);
      expect(rect(tester, trailing).top, subtitleRect.bottom + AdminSpacing.lg);
      expect(rect(tester, trailing).left, titleRect.left);
    });

    testWidgets('a title shorter than minTitleWidth keeps it beside', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          chartCard(
            title: 'Sales',
            subtitle: null,
            trailing: const SizedBox(key: trailingKey, width: 150, height: 32),
          ),
          width: 300,
        ),
      );
      expect(rect(tester, trailing).top, rect(tester, find.text('Sales')).top);
    });

    testWidgets('under the title, one wider than the card takes its width', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          chartCard(
            trailing: Segmented(
              key: trailingKey,
              value: 0,
              onChanged: (_) {},
              segments: const [
                SegmentOption(0, 'Role'),
                SegmentOption(1, 'Organisation'),
                SegmentOption(2, 'Platform'),
                SegmentOption(3, 'Language'),
              ],
            ),
          ),
          width: 260,
        ),
      );
      expect(tester.takeException(), isNull);
      final bounds = rect(tester, find.byType(ChartCard));
      expect(rect(tester, trailing).left, bounds.left + AdminSpacing.xl);
      expect(
        rect(tester, trailing).right,
        lessThanOrEqualTo(bounds.right - AdminSpacing.xl),
      );
    });

    testWidgets('right to left, it sits at the start of either place', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(chartCard(textDirection: TextDirection.rtl), width: 900),
      );
      var bounds = rect(tester, find.byType(ChartCard));
      expect(rect(tester, trailing).left, bounds.left + AdminSpacing.xl);

      await tester.pumpWidget(
        _host(chartCard(textDirection: TextDirection.rtl), width: 480),
      );
      bounds = rect(tester, find.byType(ChartCard));
      expect(rect(tester, trailing).right, bounds.right - AdminSpacing.xl);
      expect(
        rect(tester, trailing).right,
        rect(tester, find.text(title)).right,
      );
    });

    for (final state in ['isEmpty', 'loading']) {
      testWidgets('it stays in the header, usable, while $state', (
        tester,
      ) async {
        int? picked;
        await tester.pumpWidget(
          _host(
            chartCard(
              isEmpty: state == 'isEmpty',
              loading: state == 'loading',
              trailing: Segmented(
                key: trailingKey,
                value: 3,
                onChanged: (value) => picked = value,
                segments: const [
                  SegmentOption(0, 'Role'),
                  SegmentOption(1, 'Organisation'),
                  SegmentOption(2, 'Platform'),
                  SegmentOption(3, 'Language'),
                ],
              ),
            ),
            width: 480,
          ),
        );
        expect(
          rect(tester, trailing).top,
          greaterThan(rect(tester, find.text(subtitle)).bottom),
        );
        if (state == 'isEmpty') expect(find.byType(EmptyState), findsOne);
        await tester.tap(find.text('Platform'));
        expect(picked, 2);
      });
    }
  });
}
