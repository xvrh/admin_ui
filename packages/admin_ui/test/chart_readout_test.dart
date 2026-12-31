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

/// What draws the chart and its marks, and not what draws the card's edge.
Finder _drawing(Finder chart) => find.descendant(
  of: chart,
  matching: find.byWidgetPredicate(
    (w) => w is CustomPaint && w.painter != null && w.foregroundPainter != null,
  ),
);

/// Where the chart draws, its axes included.
Rect _drawn<T extends Widget>(WidgetTester tester) =>
    tester.getRect(_drawing(find.byType(T)));

/// A point of the chart over the category named [label] on its axis, not in
/// the card.
Offset _over<T extends Widget>(WidgetTester tester, String label) {
  final named = find.byElementPredicate(
    (e) =>
        e.widget is Text &&
        (e.widget as Text).data == label &&
        e.findAncestorWidgetOfExactType<IntrinsicWidth>() == null,
  );
  return Offset(tester.getCenter(named).dx, _drawn<T>(tester).center.dy);
}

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

  visit(tester.getSemantics(_drawing(find.byType(T))));
  return labels;
}

/// The nodes of a screen reader with a name, on the whole page.
List<SemanticsNode> _named() => [
  ...find.semantics.byPredicate((node) => node.label.isNotEmpty).evaluate(),
];

/// Where a screen reader finds what it says as [label].
Rect _rectOf(WidgetTester tester, String label) {
  final node = find.semantics.byLabel(label).evaluate().single;
  var rect = node.rect;
  for (SemanticsNode? at = node; at != null; at = at.parent) {
    if (at.transform case final transform?) {
      rect = MatrixUtils.transformRect(transform, rect);
    }
  }
  // In the screen's own pixels.
  final ratio = tester.view.devicePixelRatio;
  return rect.topLeft / ratio & rect.size / ratio;
}

/// What marks the place being read over the chart.
List<(Symbol, List<dynamic>)> _marks<T extends Widget>() {
  final calls = <(Symbol, List<dynamic>)>[];
  expect(
    _drawing(find.byType(T)),
    paints..everything((method, args) {
      calls.add((method, args));
      return true;
    }),
  );
  // Each painter draws between a save and a restore, the marks' last.
  return calls.sublist(
    calls.lastIndexWhere((c) => c.$1 == #save) + 1,
    calls.length - 1,
  );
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

    testWidgets('a pointer at rest reads what comes under it, as the chart is '
        'scrolled sideways or has more points', (tester) async {
      final along = ScrollController();
      addTearDown(along.dispose);
      await tester.pumpWidget(
        _host(
          SingleChildScrollView(
            controller: along,
            scrollDirection: Axis.horizontal,
            child: const SizedBox(
              width: 2000,
              child: LineChart(series: _one, labels: _months),
            ),
          ),
          width: 400,
        ),
      );
      final mouse = await _mouse(tester);
      await mouse.moveTo(Offset(300, _drawn<LineChart>(tester).center.dy));
      await tester.pump();
      expect(_card(tester).first, 'Jan');
      for (final (offset, month) in [
        (300.0, 'Feb'),
        (700.0, 'Mar'),
        (0.0, 'Jan'),
      ]) {
        along.jumpTo(offset);
        await tester.pump();
        await tester.pump();
        expect(_card(tester).first, month);
      }
      expect(tester.binding.hasScheduledFrame, isFalse);

      Widget points(int n) => _host(
        LineChart(
          series: [
            ChartSeries('Load', [for (var i = 0; i < n; i++) i + 1.0]),
          ],
          labels: [for (var i = 0; i < n; i++) 'P$i'],
        ),
      );
      await tester.pumpWidget(points(7));
      final at = _over<LineChart>(tester, 'P3');
      await mouse.moveTo(at);
      await tester.pump();
      expect(_card(tester).first, 'P3');
      await tester.pumpWidget(points(31));
      await tester.pump();
      expect(_card(tester).first, 'P15');
      await mouse.moveTo(Offset.zero);
      await tester.pump();

      // A finger is no longer there to go by.
      await tester.pumpWidget(points(7));
      await tester.longPressAt(at);
      await tester.pump();
      expect(_card(tester).first, 'P3');
      await tester.pumpWidget(points(31));
      await tester.pump();
      expect(_card(tester).first, 'P3');
    });

    testWidgets('new data is read in place, and none puts the card away', (
      tester,
    ) async {
      final heard = <LogicalKeyboardKey>[];
      Future<void> pump(List<double> values) => tester.pumpWidget(
        _host(
          Focus(
            autofocus: true,
            onKeyEvent: (_, event) {
              if (event is KeyDownEvent) heard.add(event.logicalKey);
              return KeyEventResult.ignored;
            },
            child: LineChart(
              series: [ChartSeries('A', values)],
              labels: _months,
            ),
          ),
        ),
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
      await _key(tester, LogicalKeyboardKey.escape);
      expect(heard, [
        LogicalKeyboardKey.escape,
      ], reason: 'with no card, Escape is for the page');
    });
  });

  group('marks', () {
    testWidgets('nothing of a chart too narrow for its names is drawn beside '
        'it', (tester) async {
      Clip clip() => tester
          .widget<Stack>(
            find
                .ancestor(
                  of: _drawing(find.byType(BarChart)),
                  matching: find.byType(Stack),
                )
                .first,
          )
          .clipBehavior;
      for (final (width, label, expected) in [
        (400.0, 'Shop', Clip.none),
        (20.0, 'Shop', Clip.hardEdge),
        (200.0, 'Online store, all countries', Clip.hardEdge),
      ]) {
        await tester.pumpWidget(
          _host(
            BarChart(series: _one, labels: ['', '', '', '', label]),
            width: width,
          ),
        );
        expect(clip(), expected, reason: '$width $label');
      }
      // Too low for a plot over the names.
      await tester.pumpWidget(
        _host(const BarChart(series: _one, labels: _months, height: 10)),
      );
      expect(clip(), Clip.hardEdge);
    });

    testWidgets('a line with a rule through the point and a dot on each '
        'series, in either direction', (tester) async {
      final mouse = await _mouse(tester);
      for (final direction in TextDirection.values) {
        await tester.pumpWidget(
          _host(
            const LineChart(series: _two, labels: _months),
            direction: direction,
          ),
        );
        for (final (month, dots) in [('Feb', 2), ('Mar', 1)]) {
          final at = _over<LineChart>(tester, month);
          await mouse.moveTo(at);
          await tester.pump();
          final marks = _marks<LineChart>();
          final flipped = marks.any((c) => c.$1 == #scale);
          expect(flipped, direction == TextDirection.rtl);
          final box = _drawn<LineChart>(tester);
          double shown(double x) => flipped ? box.right - x : box.left + x;
          final rule = marks.singleWhere((c) => c.$1 == #drawLine).$2;
          expect(shown((rule[0] as Offset).dx), moreOrLessEquals(at.dx));
          expect((rule[1] as Offset).dy, greaterThan((rule[0] as Offset).dy));
          // Each on a ring that keeps it off its line.
          final circles = marks.where((c) => c.$1 == #drawCircle).toList();
          expect(circles, hasLength(2 * dots), reason: month);
          for (var i = 0; i < circles.length; i += 2) {
            expect(
              circles[i].$2[1] as double,
              greaterThan(circles[i + 1].$2[1] as double),
            );
          }
          for (final circle in circles) {
            expect(shown((circle.$2[0] as Offset).dx), moreOrLessEquals(at.dx));
          }
        }
        await mouse.moveTo(Offset.zero);
        await tester.pump();
        expect(_marks<LineChart>(), isEmpty);
      }
    });

    testWidgets('the whole column of a category of bars', (tester) async {
      await tester.pumpWidget(
        _host(const BarChart(series: _one, labels: _months)),
      );
      final mouse = await _mouse(tester);
      final feb = _over<BarChart>(tester, 'Feb');
      await mouse.moveTo(feb);
      await tester.pump();
      final band = _marks<BarChart>().singleWhere((c) => c.$1 == #drawRect);
      final rect = (band.$2[0] as Rect).shift(_drawn<BarChart>(tester).topLeft);
      expect(rect.center.dx, moreOrLessEquals(feb.dx));
      final mar = _over<BarChart>(tester, 'Mar');
      expect(rect.width, moreOrLessEquals(mar.dx - feb.dx));
      expect(_cardRect(tester).left, greaterThan(rect.right));
    });

    testWidgets('a slice, thicker than it was', (tester) async {
      await tester.pumpWidget(_host(const DonutChart(slices: _slices)));
      final mouse = await _mouse(tester);
      await mouse.moveTo(_onRing(tester, 0.75));
      await tester.pump();
      final marks = _marks<DonutChart>();
      final [_, start as double, sweep as double, _, paint as Paint] = marks
          .singleWhere((c) => c.$1 == #drawArc)
          .$2;
      // The shop's 45% after the half of the online store.
      expect(start / (2 * 3.14159265) + 0.25, closeTo(0.5, 0.01));
      expect(sweep / (2 * 3.14159265), closeTo(0.45, 0.01));
      expect(paint.strokeWidth, greaterThan(22));
    });
  });

  group('the card', () {
    testWidgets('of a slice never lies over the ring, at either edge of a '
        'narrow screen', (tester) async {
      tester.view
        ..physicalSize = const Size(360, 700)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final mouse = await _mouse(tester);
      for (final alignment in [
        Alignment.centerLeft,
        Alignment.center,
        Alignment.centerRight,
      ]) {
        await tester.pumpWidget(
          _host(
            Align(
              alignment: alignment,
              child: DonutChart(
                showLegend: false,
                slices: [
                  for (var i = 0; i < 12; i++)
                    ChartSlice('Slice number $i', 1000),
                ],
              ),
            ),
            width: 360,
          ),
        );
        final ring = tester.getCenter(_ring);
        for (var i = 0; i < 12; i++) {
          await mouse.moveTo(_onRing(tester, (i + 0.5) / 12));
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
            reason: '$alignment, slice $i',
          );
        }
      }
    });

    testWidgets('goes over the chart where neither side has room', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(320, 700)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _host(
          const LineChart(
            showLegend: false,
            series: [
              ChartSeries('Orders of the online store', [1, 2, 3]),
              ChartSeries('Orders of the market stall', [3, 2, 1]),
            ],
            labels: ['Jan', 'Feb', 'Mar'],
          ),
          width: 300,
        ),
      );
      // Lower on the screen than the top, for a card to stand over it.
      final mouse = await _mouse(tester);
      await mouse.moveTo(_over<LineChart>(tester, 'Feb'));
      await tester.pump();
      final chart = _drawn<LineChart>(tester);
      final card = _cardRect(tester);
      expect(
        card.bottom <= chart.top || card.top >= chart.bottom,
        isTrue,
        reason: '$card over $chart',
      );
    });

    testWidgets('a value too long to stand after a name goes under it', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(375, 700)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final mouse = await _mouse(tester);
      Future<(Rect, Rect)> name(String value) async {
        await tester.pumpWidget(
          _host(
            DonutChart(
              showLegend: false,
              slices: _slices,
              formatValue: (_) => value,
            ),
            width: 375,
          ),
        );
        await mouse.moveTo(_onRing(tester, 0.25));
        await tester.pump();
        expect(tester.takeException(), isNull);
        return (
          tester.getRect(find.text('Online')),
          tester.getRect(find.text(value)),
        );
      }

      final (short, beside) = await name('1,234');
      expect(beside.top, lessThan(short.bottom));
      expect(beside.left, greaterThan(short.right));
      for (final value in [
        '1,234 hours 35 minutes',
        '1,234 hours 35 minutes, 12 seconds and a half of one',
      ]) {
        final (above, under) = await name(value);
        expect(under.top, greaterThanOrEqualTo(above.bottom));
      }
    });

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
        await mouse.moveTo(tester.getCenter(_drawing(find.byWidget(chart))));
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
      expect(
        await value(
          LineChart(series: series, labels: const ['Jan'], formatY: axis),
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
        (-0.0, '0'),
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

    testWidgets('writes what a sum of zero left as zero, and as many decimals '
        'as the axis', (tester) async {
      for (final (chart, told) in [
        (
          const BarChart(
            series: [
              ChartSeries('Net', [
                1234.10 - 1000 - 234.10,
                930.2,
                59.97 - 19.99 - 39.98,
                0.3 - 0.1 - 0.2,
              ]),
            ],
            labels: ['Mon', 'Tue', 'Wed', 'Thu'],
          ),
          ['Mon: 0', 'Tue: 930.2', 'Wed: 0', 'Thu: 0'],
        ),
        (
          const LineChart(
            series: [
              ChartSeries('Rate', [1.0834, 1.0836, 1.0839]),
            ],
            labels: ['Mon', 'Tue', 'Wed'],
          ),
          ['Mon: 1.0834', 'Tue: 1.0836', 'Wed: 1.0839'],
        ),
        (
          const DonutChart(
            slices: [
              ChartSlice('Online', 50),
              ChartSlice('Phone', 100.3 - 50.1 - 50.2),
            ],
          ),
          ['Online: 50, 100%', 'Phone: 0'],
        ),
      ]) {
        await tester.pumpWidget(_host(chart));
        expect(_named().map((n) => n.label), told);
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
    testWidgets('its ring clears the names on the axes and the last dot, and '
        'is a circle around a donut that had to shrink', (tester) async {
      for (final tokens in [defaultTokens, carbonTheme.tokens]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: buildAppTheme(tokens),
            home: Scaffold(
              body: Column(
                children: [
                  _june(),
                  const SizedBox(
                    width: 200,
                    height: 150,
                    child: DonutChart(slices: _slices),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final line = tester.getRect(
          find.descendant(
            of: find.byType(LineChart),
            matching: find.byType(FocusRing),
          ),
        );
        // The ring is drawn from [FocusRing.reachOf] outside its box inward.
        final inset = tokens.focus.offset < 0 ? 3.0 : 0.0;
        expect(
          line.deflate(inset).right - _drawn<LineChart>(tester).right,
          greaterThanOrEqualTo(5),
        );
        expect(
          _drawn<LineChart>(tester).left - line.deflate(inset).left,
          greaterThanOrEqualTo(5),
        );
        final donut = tester.getSize(
          find.descendant(
            of: find.byType(DonutChart),
            matching: find.byType(FocusRing),
          ),
        );
        expect(donut.height, lessThan(160));
        expect(donut.width, donut.height);
      }
    });

    testWidgets('scrolls the point it reads into view', (tester) async {
      Future<void> tab({bool back = false}) async {
        if (back) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await _key(tester, LogicalKeyboardKey.tab);
        if (back) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pumpAndSettle();
      }

      for (final direction in TextDirection.values) {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          _host(
            Column(
              children: [
                const SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: 2000,
                    child: LineChart(series: _one, labels: _months),
                  ),
                ),
                Button('Next', onPressed: () {}),
              ],
            ),
            direction: direction,
          ),
        );
        void expectRead(String month) {
          expect(_card(tester).first, month);
          expect(
            _over<LineChart>(tester, month).dx,
            inInclusiveRange(100, 700),
            reason: '$month, $direction',
          );
          expect(_cardRect(tester).left, greaterThanOrEqualTo(0));
          expect(_cardRect(tester).right, lessThanOrEqualTo(800));
        }

        // As Tab comes to it, from either side, and as a key moves on.
        await tab();
        expectRead('May');
        await _key(tester, LogicalKeyboardKey.home);
        await tester.pumpAndSettle();
        expectRead('Jan');
        await tab();
        expect(_card(tester), isEmpty);
        await tab(back: true);
        expectRead('Jan');
      }
    });

    testWidgets(
      'another window and back scrolls no page, and shows no card that Escape '
      'put away',
      (tester) async {
        final page = ScrollController();
        addTearDown(page.dispose);
        await tester.pumpWidget(
          _host(
            SingleChildScrollView(
              controller: page,
              child: Column(
                children: [
                  const LineChart(series: _one, labels: _months),
                  Button('Next', onPressed: () {}),
                  const SizedBox(height: 3000),
                ],
              ),
            ),
          ),
        );
        Future<void> leaveAndReturn() async {
          for (final state in [
            AppLifecycleState.inactive,
            AppLifecycleState.resumed,
          ]) {
            tester.binding.handleAppLifecycleStateChanged(state);
            await tester.pumpAndSettle();
          }
        }

        // A browser may never tell of the release.
        await tester.sendKeyDownEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        page.jumpTo(1500);
        await tester.pump();
        await leaveAndReturn();
        expect(page.offset, 1500);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.tab);
        page.jumpTo(0);
        await tester.pump();
        expect(_card(tester).first, 'May');

        await _key(tester, LogicalKeyboardKey.escape);
        await leaveAndReturn();
        expect(_card(tester), isEmpty);
        await _key(tester, LogicalKeyboardKey.tab);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await _key(tester, LogicalKeyboardKey.tab);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        expect(_card(tester).first, 'May');
      },
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    );

    testWidgets('is left to a button in the centre of a donut', (tester) async {
      final heard = <LogicalKeyboardKey>[];
      await tester.pumpWidget(
        _host(
          Focus(
            canRequestFocus: false,
            onKeyEvent: (_, event) {
              if (event is KeyDownEvent) heard.add(event.logicalKey);
              return KeyEventResult.ignored;
            },
            child: DonutChart(
              slices: _slices,
              center: Button('All', onPressed: () {}),
            ),
          ),
        ),
      );
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_card(tester).first, 'Phone');
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_card(tester), isEmpty);
      expect(
        [
          for (final ring in tester.widgetList<FocusRing>(
            find.byType(FocusRing),
          ))
            ring.focused,
        ].where((focused) => focused),
        hasLength(1),
      );
      heard.clear();
      await _key(tester, LogicalKeyboardKey.arrowLeft);
      expect(heard, [LogicalKeyboardKey.arrowLeft]);
    });

    testWidgets('passes over a donut with no slice', (tester) async {
      await tester.pumpWidget(
        _host(
          Column(
            children: [
              const DonutChart(slices: []),
              Button('Next', onPressed: () {}),
            ],
          ),
        ),
      );
      await _key(tester, LogicalKeyboardKey.tab);
      expect(
        tester
            .widget<FocusRing>(
              find.descendant(
                of: find.byType(DonutChart),
                matching: find.byType(FocusRing),
              ),
            )
            .focused,
        isFalse,
      );
      expect(FocusManager.instance.primaryFocus!.debugLabel, isNot('Chart'));
    });

    testWidgets('stops on a chart inside a clickable card and on the card, '
        'which still opens', (tester) async {
      var opened = 0;
      await tester.pumpWidget(
        _host(
          Tappable(
            onTap: () => opened++,
            // The chart takes most of it.
            child: const SizedBox(
              height: 260,
              child: Panel(
                child: LineChart(series: _one, labels: _months),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.tapAt(_over<LineChart>(tester, 'Feb'));
      expect(opened, 1);
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_card(tester), isEmpty);
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_card(tester).first, 'May');
    });

    testWidgets('after Escape, the pointer reads as it comes and shows '
        'nothing as it goes', (tester) async {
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
      final mouse = await _mouse(tester);
      final feb = _over<LineChart>(tester, 'Feb');
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.escape);
      expect(_card(tester), isEmpty);
      await mouse.moveTo(feb);
      await tester.pump();
      expect(_card(tester).first, 'Feb');
      await mouse.moveTo(Offset.zero);
      await tester.pump();
      expect(_card(tester), isEmpty);
      await _key(tester, LogicalKeyboardKey.arrowLeft);
      expect(_card(tester).first, 'Apr');

      // Put away under a pointer at rest, it stays so as the focus leaves.
      await mouse.moveTo(feb);
      await tester.pump();
      await _key(tester, LogicalKeyboardKey.escape);
      expect(_card(tester), isEmpty);
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_card(tester), isEmpty);
    });

    testWidgets('an arrow held down goes on from point to point', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(const LineChart(series: _one, labels: _months)),
      );
      await _key(tester, LogicalKeyboardKey.tab);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowLeft);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(_card(tester).first, 'Feb');
    });

    testWidgets('fewer points leave it on the last, and none leaves Escape to '
        'the page', (tester) async {
      final heard = <LogicalKeyboardKey>[];
      Future<void> pump(List<double> values) async {
        await tester.pumpWidget(
          _host(
            Focus(
              autofocus: true,
              onKeyEvent: (_, event) {
                if (event is KeyDownEvent) heard.add(event.logicalKey);
                return KeyEventResult.ignored;
              },
              child: DonutChart(
                slices: [
                  for (final (i, value) in values.indexed)
                    ChartSlice('Slice $i', value),
                ],
              ),
            ),
          ),
        );
        await tester.pump();
      }

      await pump([1, 2, 3, 4]);
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.home);
      await _key(tester, LogicalKeyboardKey.end);
      expect(_card(tester).first, 'Slice 3');
      await pump([1, 2]);
      expect(_card(tester).first, 'Slice 1');
      await pump([]);
      expect(_card(tester), isEmpty);
      heard.clear();
      await _key(tester, LogicalKeyboardKey.escape);
      expect(heard, [LogicalKeyboardKey.escape]);
    });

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

      // Held down, it is still the one press.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.escape);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.escape);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.escape);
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

    testWidgets('Escape is the dialog’s where the chart has a focus that does '
        'not show', (tester) async {
      await tester.pumpWidget(
        _host(
          Builder(
            builder: (context) => Button(
              'Open',
              onPressed: () => showModal<void>(
                context,
                builder: (_) => const Modal(
                  title: 'Sales',
                  body: LineChart(series: _one, labels: _months),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      for (var i = 0; i < 5 && _card(tester).isEmpty; i++) {
        await _key(tester, LogicalKeyboardKey.tab);
      }
      expect(_card(tester).first, 'May');
      // A press hides the focus that the chart keeps.
      await tester.tap(find.text('Sales'));
      await tester.pumpAndSettle();
      expect(_card(tester), isEmpty);
      expect(FocusManager.instance.primaryFocus!.debugLabel, 'Chart');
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

      await tester.longPressAt(feb);
      await tester.pump();
      expect(_card(tester).first, 'Feb');
      await tester.tapAt(_over<LineChart>(tester, 'Apr'));
      await tester.pump();
      expect(_card(tester), isEmpty, reason: 'touched on the chart itself');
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
      expect(_named(), hasLength(5), reason: 'the names on the axes');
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

    testWidgets('finds each point and slice where it is drawn', (tester) async {
      final semantics = tester.ensureSemantics();
      for (final direction in TextDirection.values) {
        await tester.pumpWidget(
          _host(
            const LineChart(series: _one, labels: _months),
            direction: direction,
          ),
        );
        for (final (month, label) in [
          ('Feb', 'Feb: 1,900'),
          ('Apr', 'Apr: 2,300'),
        ]) {
          expect(
            _rectOf(tester, label).center.dx,
            moreOrLessEquals(_over<LineChart>(tester, month).dx),
          );
        }
      }
      await tester.pumpWidget(
        _host(
          const DonutChart(
            showLegend: false,
            slices: [
              ChartSlice('A', 50),
              ChartSlice('None', 0),
              ChartSlice('Unknown', double.nan),
              ChartSlice('B', 50),
            ],
          ),
        ),
      );
      final ring = tester.getRect(_ring);
      expect(
        _rectOf(tester, 'A: 50, 50%').left,
        greaterThan(ring.center.dx - 12),
      );
      expect(
        _rectOf(tester, 'B: 50, 50%').right,
        lessThan(ring.center.dx + 12),
      );
      for (final label in ['None: 0', 'Unknown: —']) {
        expect(
          _rectOf(tester, label).center,
          offsetMoreOrLessEquals(_onRing(tester, 0.5), epsilon: 1),
        );
      }
      semantics.dispose();
    });

    testWidgets('is told of thousands of readings a few hundred at most, the '
        'last and the one the keyboard is on among them', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          LineChart.time(
            series: [
              ChartTimeSeries('Load', [
                for (var i = 0; i < 20000; i++)
                  (DateTime.utc(2026, 6).add(Duration(minutes: i)), 1.0 + i),
              ]),
            ],
          ),
        ),
      );
      expect(_named().length, inInclusiveRange(200, 300));
      expect(_named().map((n) => n.label), contains(endsWith(': 20,000')));
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.arrowLeft);
      expect(_card(tester).last, '19,999');
      expect(_named().map((n) => n.label), contains(endsWith(': 19,999')));
      semantics.dispose();
    });

    testWidgets('keeps its place in a long series that gets one point more', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      Future<Map<String, int>> nodes(int n) async {
        await tester.pumpWidget(
          _host(
            LineChart(
              series: [
                ChartSeries('Load', [for (var i = 0; i < n; i++) i + 1.0]),
              ],
              labels: [for (var i = 0; i < n; i++) 'P$i'],
            ),
          ),
        );
        return {for (final node in _named()) node.label: node.id};
      }

      final before = await nodes(400);
      final after = await nodes(401);
      expect(before, hasLength(201));
      expect(after, containsPair('P400: 401', anything));
      // All but the last, which is told only as the last.
      before.remove('P399: 400');
      for (final MapEntry(:key, :value) in before.entries) {
        expect(after[key], value, reason: key);
      }
      semantics.dispose();
    });

    testWidgets('a chart with no room for its plot is no error', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      for (final width in [1.0, 20.0, 40.0, 80.0]) {
        await tester.pumpWidget(
          _host(
            const Column(
              children: [
                LineChart(series: _one, labels: _months),
                BarChart(series: _one, labels: _months),
              ],
            ),
            width: width,
          ),
        );
        expect(tester.takeException(), isNull, reason: '$width wide');
      }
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
