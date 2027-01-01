import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// A donut chart's legend stands beside the ring where every label fits there
// whole, and under it where one does not. Under the ring a label longer than
// the chart is cut, and a height the chart is given goes to the legend first.
//
// With figures each row has the slice's value and its share, in two columns
// that end on one edge, and a chart with no room for them lists the labels as
// one without figures does. The tests up to "with figures" are of labels alone.

const _channels = [
  ChartSlice('Online store', 48),
  ChartSlice('Market stall', 21),
  ChartSlice('Wholesale', 14),
  ChartSlice('Phone', 6),
];

const _ringSize = 148.0;

/// Between the ring and the legend beside it, and under it.
const _beside = AdminSpacing.xxl;
const _under = AdminSpacing.lg;

Future<void> _pump(
  WidgetTester tester, {
  required double width,
  double? height,
  List<ChartSlice> slices = _channels,
  double textScale = 1,
  TextDirection direction = TextDirection.ltr,
  bool showLegend = true,
  bool showFigures = false,
  String Function(double)? formatValue,
  Widget Function(Widget chart)? wrap,
}) async {
  tester.view
    ..physicalSize = const Size(1600, 1200)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final chart = DonutChart(
    size: _ringSize,
    slices: slices,
    showLegend: showLegend,
    showFigures: showFigures,
    formatValue: formatValue,
  );
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(irisTheme.tokens),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: Directionality(textDirection: direction, child: child!),
      ),
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          // Loose: the chart is as wide as it asks to be, up to [width].
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: width,
              maxHeight: height ?? double.infinity,
            ),
            child: wrap == null ? chart : wrap(chart),
          ),
        ),
      ),
    ),
  );
}

final _chart = find.byType(DonutChart);
final _ring = find.descendant(of: _chart, matching: find.byType(CustomPaint));

/// The swatch and the name of the entry that reads [label].
Finder _entry(String label) =>
    find.ancestor(of: find.text(label), matching: find.byType(Row)).first;

Rect _rect(WidgetTester tester, Finder finder) => tester.getRect(finder);

/// Whether every render object from [text] up to [root] paints it.
bool _painted(RenderObject text, RenderObject root) {
  for (var child = text; child != root; child = child.parent!) {
    if (!child.parent!.paintsChild(child)) return false;
  }
  return true;
}

bool _isCut(WidgetTester tester, String label) =>
    tester.renderObject<RenderParagraph>(find.text(label)).didExceedMaxLines;

/// What the chart asks for with all the room it wants: its ring, the gap and
/// its widest entry.
Future<double> _naturalWidth(
  WidgetTester tester, {
  List<ChartSlice> slices = _channels,
  double textScale = 1,
}) async {
  await _pump(tester, width: 1200, slices: slices, textScale: textScale);
  return _rect(tester, _chart).width;
}

void main() {
  group('with room beside the ring', () {
    testWidgets('the entries are a column beside it', (tester) async {
      await _pump(tester, width: 600);
      expect(tester.takeException(), isNull);

      final chart = _rect(tester, _chart);
      final ring = _rect(tester, _ring);
      expect(ring.size, const Size.square(_ringSize));
      expect(ring.left, chart.left);

      final entries = [
        for (final s in _channels) _rect(tester, _entry(s.label)),
      ];
      for (final entry in entries) {
        expect(entry.left, ring.right + _beside);
      }
      for (var i = 1; i < entries.length; i++) {
        expect(entries[i].top, entries[i - 1].bottom + AdminSpacing.md);
      }
      // As wide as its ring, the gap and its widest entry, and no wider.
      final widest = entries
          .map((e) => e.width)
          .reduce((a, b) => a > b ? a : b);
      expect(chart.width, _ringSize + _beside + widest);
      expect(chart.height, _ringSize);
      for (final s in _channels) {
        expect(_isCut(tester, s.label), isFalse, reason: s.label);
      }
    });

    testWidgets('the ring and the legend are centred on each other, as the '
        'row they were', (tester) async {
      await _pump(tester, width: 600);
      final ring = _rect(tester, _ring);
      final first = _rect(tester, _entry(_channels.first.label));
      final last = _rect(tester, _entry(_channels.last.label));
      // The legend's block is its entries, each with the gap under it.
      final block = last.bottom + AdminSpacing.md - first.top;
      expect(first.top, closeTo(ring.top + (ring.height - block) / 2, 0.01));
    });

    testWidgets('a legend taller than the ring centres the ring', (
      tester,
    ) async {
      final many = [
        for (var i = 1; i <= 12; i++) ChartSlice('Region $i', 1.0 * i),
      ];
      await _pump(tester, width: 600, slices: many);
      expect(tester.takeException(), isNull);
      final chart = _rect(tester, _chart);
      final ring = _rect(tester, _ring);
      expect(chart.height, greaterThan(_ringSize));
      expect(ring.center.dy, closeTo(chart.center.dy, 0.01));
      expect(_rect(tester, _entry('Region 1')).top, chart.top);
    });

    testWidgets('right to left, the ring is at the right and the entries end '
        'at one edge', (tester) async {
      await _pump(tester, width: 600, direction: TextDirection.rtl);
      final chart = _rect(tester, _chart);
      final ring = _rect(tester, _ring);
      expect(ring.right, chart.right);
      for (final s in _channels) {
        expect(_rect(tester, _entry(s.label)).right, ring.left - _beside);
      }
    });

    testWidgets('it is beside at exactly the width it asks for, and under one '
        'pixel short of it', (tester) async {
      final natural = await _naturalWidth(tester);

      await _pump(tester, width: natural);
      expect(
        _rect(tester, _entry('Online store')).left,
        _rect(tester, _ring).right + _beside,
      );

      await _pump(tester, width: natural - 1);
      expect(tester.takeException(), isNull);
      expect(
        _rect(tester, _entry('Online store')).top,
        _rect(tester, _ring).bottom + _under,
      );
    });
  });

  group('without room beside the ring', () {
    testWidgets('the entries go under it, whole, and nothing overflows', (
      tester,
    ) async {
      // The card that found it: 148 of ring and a legend in 238.
      await _pump(tester, width: 238);
      expect(tester.takeException(), isNull);

      final chart = _rect(tester, _chart);
      final ring = _rect(tester, _ring);
      expect(ring.size, const Size.square(_ringSize));
      expect(ring.top, chart.top);
      expect(ring.center.dx, closeTo(chart.center.dx, 0.01));
      expect(chart.width, lessThanOrEqualTo(238));

      for (final s in _channels) {
        final entry = _rect(tester, _entry(s.label));
        expect(entry.top, greaterThanOrEqualTo(ring.bottom + _under));
        expect(entry.left, greaterThanOrEqualTo(chart.left));
        expect(entry.right, lessThanOrEqualTo(chart.right));
        expect(entry.bottom, lessThanOrEqualTo(chart.bottom));
        expect(_isCut(tester, s.label), isFalse, reason: s.label);
      }
    });

    testWidgets('they wrap in runs, each centred under the ring', (
      tester,
    ) async {
      await _pump(tester, width: 238);
      final chart = _rect(tester, _chart);
      final entries = [
        for (final s in _channels) _rect(tester, _entry(s.label)),
      ];

      final runs = <double, List<Rect>>{};
      for (final entry in entries) {
        runs.putIfAbsent(entry.center.dy, () => []).add(entry);
      }
      expect(runs.length, greaterThan(1));
      final tops = runs.values.map((r) => r.first.top).toList()..sort();
      for (final run in runs.values) {
        // In reading order, a gap apart, and centred.
        for (var i = 1; i < run.length; i++) {
          expect(run[i].left, run[i - 1].right + AdminSpacing.xl);
        }
        expect(
          (run.first.left + run.last.right) / 2,
          closeTo(chart.center.dx, 0.01),
        );
      }
      for (var i = 1; i < tops.length; i++) {
        expect(tops[i] - tops[i - 1], entries.first.height + AdminSpacing.md);
      }
      // No gap is left under the last run.
      expect(chart.bottom, entries.last.bottom);
    });

    testWidgets('right to left, a run reads from the right', (tester) async {
      await _pump(tester, width: 238, direction: TextDirection.rtl);
      expect(tester.takeException(), isNull);
      final first = _rect(tester, _entry(_channels[0].label));
      final second = _rect(tester, _entry(_channels[1].label));
      expect(second.center.dy, first.center.dy);
      expect(second.right, first.left - AdminSpacing.xl);
    });

    testWidgets('a label longer than the chart is cut, its swatch is not', (
      tester,
    ) async {
      const long = 'Wholesale partners in the northern and western regions';
      await _pump(
        tester,
        width: 238,
        slices: const [ChartSlice(long, 3), ChartSlice('Phone', 1)],
      );
      expect(tester.takeException(), isNull);

      final chart = _rect(tester, _chart);
      final entry = _rect(tester, _entry(long));
      expect(entry.left, chart.left);
      expect(entry.right, chart.right);
      expect(chart.width, 238);
      expect(_isCut(tester, long), isTrue);
      expect(_isCut(tester, 'Phone'), isFalse);

      final swatch = find.descendant(
        of: _entry(long),
        matching: find.byType(Container),
      );
      expect(tester.getSize(swatch), const Size.square(8));
      // The whole name is still what is read out.
      expect(find.text(long), findsOneWidget);
    });

    testWidgets('at twice the text size the legend that fitted goes under', (
      tester,
    ) async {
      final natural = await _naturalWidth(tester);
      await _pump(tester, width: natural, textScale: 2);
      expect(tester.takeException(), isNull);
      final ring = _rect(tester, _ring);
      for (final s in _channels) {
        expect(
          _rect(tester, _entry(s.label)).top,
          greaterThanOrEqualTo(ring.bottom + _under),
        );
        expect(_isCut(tester, s.label), isFalse, reason: s.label);
      }
    });

    testWidgets('a chart narrower than its ring draws a narrower ring', (
      tester,
    ) async {
      await _pump(tester, width: 100);
      expect(tester.takeException(), isNull);
      final chart = _rect(tester, _chart);
      expect(chart.width, lessThanOrEqualTo(100));
      expect(_rect(tester, _ring).width, 100);
    });
  });

  group('given a height', () {
    testWidgets('the legend under the ring takes its own, the ring the rest', (
      tester,
    ) async {
      await _pump(tester, width: 238);
      final free = _rect(tester, _chart);
      final legend = free.height - _ringSize - _under;

      await _pump(tester, width: 238, height: free.height - 40);
      expect(tester.takeException(), isNull);
      final chart = _rect(tester, _chart);
      final ring = _rect(tester, _ring);
      expect(chart.height, free.height - 40);
      expect(ring.height, _ringSize - 40);
      expect(_rect(tester, _entry(_channels.last.label)).bottom, chart.bottom);
      expect(chart.bottom - ring.bottom, _under + legend);
    });

    testWidgets('one the legend alone does not fit is reported', (
      tester,
    ) async {
      await _pump(tester, width: 238, height: 20);
      final error = tester.takeException();
      expect(error, isFlutterError);
      expect(error.toString(), contains('overflowed'));
    });

    testWidgets('a legend beside the ring taller than it is reported', (
      tester,
    ) async {
      final many = [
        for (var i = 1; i <= 12; i++) ChartSlice('Region $i', 1.0 * i),
      ];
      await _pump(tester, width: 600, height: 160, slices: many);
      final error = tester.takeException();
      expect(error, isFlutterError);
      expect(error.toString(), contains('overflowed'));
    });
  });

  group('where a parent asks what it needs', () {
    testWidgets('at its natural width it is as tall as its ring', (
      tester,
    ) async {
      await _pump(
        tester,
        width: 600,
        wrap: (chart) => IntrinsicWidth(child: IntrinsicHeight(child: chart)),
      );
      expect(tester.takeException(), isNull);
      final chart = _rect(tester, _chart);
      expect(chart.height, _ringSize);
      expect(
        _rect(tester, _entry('Online store')).left,
        _rect(tester, _ring).right + _beside,
      );
    });

    testWidgets('a row as tall as its tallest card counts the legend under '
        'the ring', (tester) async {
      const beside = Key('beside');
      await _pump(
        tester,
        width: 476 + AdminSpacing.md,
        wrap: (chart) => IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Expanded(
                child: ColoredBox(key: beside, color: Colors.teal),
              ),
              const Gap(AdminSpacing.md),
              Expanded(child: Center(child: chart)),
            ],
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final chart = _rect(tester, _chart);
      expect(chart.width, lessThanOrEqualTo(238));
      expect(chart.height, greaterThan(_ringSize + _under));
      expect(tester.getSize(find.byKey(beside)).height, chart.height);
    });
  });

  testWidgets('with no legend it is its ring', (tester) async {
    await _pump(tester, width: 238, showLegend: false);
    expect(tester.takeException(), isNull);
    expect(_rect(tester, _chart).size, const Size.square(_ringSize));
    expect(find.text('Online store'), findsNothing);
  });

  testWidgets('with no slices it draws its ring and throws nothing', (
    tester,
  ) async {
    await _pump(tester, width: 238, slices: const []);
    expect(tester.takeException(), isNull);
    expect(_rect(tester, _ring).size, const Size.square(_ringSize));
  });

  testWidgets('each name is in the tree once, beside the ring or under it', (
    tester,
  ) async {
    for (final width in [600.0, 238.0]) {
      await _pump(tester, width: width);
      for (final s in _channels) {
        expect(find.text(s.label), findsOneWidget, reason: '$width');
      }
    }
  });

  group('with figures', () {
    // Of 89: 54%, 24%, 16% and 6.7%.
    const figures = [
      ('Online store', '48', '54%'),
      ('Market stall', '21', '24%'),
      ('Wholesale', '14', '16%'),
      ('Phone', '6', '6.7%'),
    ];

    /// The entries and what is drawn of their figures, by what they read.
    Map<String, Rect> drawn(WidgetTester tester) {
      final chart = find.byType(DonutChart);
      final layout = find
          .ancestor(
            of: _entry('Phone'),
            matching: find.byType(ExcludeSemantics),
          )
          .evaluate()
          .first
          .renderObject!;
      return {
        for (final element
            in find
                .descendant(of: chart, matching: find.byType(RichText))
                .evaluate())
          if (element.renderObject! case final RenderParagraph text
              when _painted(text, layout.parent!))
            text.text.toPlainText():
                text.localToGlobal(Offset.zero) & text.size,
      };
    }

    testWidgets('each row has its value and its share, in columns', (
      tester,
    ) async {
      await _pump(tester, width: 600, showFigures: true);
      expect(tester.takeException(), isNull);
      final chart = _rect(tester, _chart);
      final ring = _rect(tester, _ring);
      final texts = drawn(tester);
      expect(
        texts.keys,
        unorderedEquals([
          for (final (name, value, share) in figures) ...[name, value, share],
        ]),
      );

      final labels = [
        for (final (name, _, _) in figures) _rect(tester, _entry(name)),
      ];
      final widest = labels.map((r) => r.right).reduce((a, b) => a > b ? a : b);
      final values = [for (final (_, value, _) in figures) texts[value]!];
      final shares = [for (final (_, _, share) in figures) texts[share]!];
      for (final (i, label) in labels.indexed) {
        expect(label.left, ring.right + _beside);
        expect(values[i].right, values.first.right);
        expect(shares[i].right, chart.right);
        expect(values[i].center.dy, closeTo(label.center.dy, 0.01));
        expect(shares[i].center.dy, closeTo(label.center.dy, 0.01));
        if (i > 0) expect(label.top, labels[i - 1].bottom + AdminSpacing.md);
      }
      // Each column as wide as its widest figure, and no wider.
      expect(
        values.map((r) => r.left).reduce((a, b) => a < b ? a : b),
        widest + AdminSpacing.lg,
      );
      expect(
        shares.map((r) => r.left).reduce((a, b) => a < b ? a : b),
        values.first.right + AdminSpacing.md,
      );
      expect(chart.height, _ringSize);
    });

    testWidgets('they are on by default', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(irisTheme.tokens),
          home: const Scaffold(body: DonutChart(slices: _channels)),
        ),
      );
      expect(drawn(tester).keys, containsAll(['48', '54%', '6.7%']));
    });

    testWidgets('right to left, the columns run the other way', (tester) async {
      await _pump(
        tester,
        width: 600,
        showFigures: true,
        direction: TextDirection.rtl,
      );
      expect(tester.takeException(), isNull);
      final chart = _rect(tester, _chart);
      final ring = _rect(tester, _ring);
      final texts = drawn(tester);
      expect(ring.right, chart.right);
      for (final (name, value, share) in figures) {
        expect(_rect(tester, _entry(name)).right, ring.left - _beside);
        expect(texts[value]!.left, texts['48']!.left);
        expect(texts[value]!.right, lessThan(texts[name]!.left));
        expect(texts[share]!.left, chart.left);
      }
    });

    testWidgets('they are beside the ring at exactly the width they ask for, '
        'and under it, centred, one pixel short of it', (tester) async {
      await _pump(tester, width: 1200, showFigures: true);
      final natural = _rect(tester, _chart).width;
      await _pump(tester, width: natural, showFigures: true);
      expect(
        _rect(tester, _entry('Phone')).left,
        _rect(tester, _ring).right + _beside,
      );

      for (final direction in TextDirection.values) {
        await _pump(
          tester,
          width: natural - 1,
          showFigures: true,
          direction: direction,
        );
        expect(tester.takeException(), isNull);
        final chart = _rect(tester, _chart);
        final ring = _rect(tester, _ring);
        final texts = drawn(tester);
        expect(ring.size, const Size.square(_ringSize));
        expect(texts, hasLength(12));
        final first = _rect(tester, _entry('Online store'));
        expect(first.top, ring.bottom + _under);
        final (start, end) = direction == TextDirection.ltr
            ? (first.left, texts['54%']!.right)
            : (first.right, texts['54%']!.left);
        expect((start + end) / 2, closeTo(ring.center.dx, 0.01));
        // One slice to a row, whatever would fit.
        for (final (i, (name, _, _)) in figures.indexed) {
          final entry = _rect(tester, _entry(name));
          expect(
            entry.top,
            first.top + i * (first.height + AdminSpacing.md),
            reason: name,
          );
          if (direction == TextDirection.ltr) expect(entry.left, first.left);
        }
        expect(chart.bottom, _rect(tester, _entry('Phone')).bottom);
      }
    });

    testWidgets('a long label is cut, its figures are not', (tester) async {
      const long = 'Wholesale partners in the northern and western regions';
      await _pump(
        tester,
        width: 238,
        showFigures: true,
        slices: const [ChartSlice(long, 3000), ChartSlice('Phone', 1000)],
      );
      expect(tester.takeException(), isNull);
      final chart = _rect(tester, _chart);
      final texts = drawn(tester);
      expect(chart.width, 238);
      expect(_isCut(tester, long), isTrue);
      expect(_entry(long), findsOneWidget);
      expect(_rect(tester, _entry(long)).left, chart.left);
      expect(
        _rect(tester, _entry(long)).right,
        texts['3,000']!.left - AdminSpacing.lg,
      );
      expect(texts['75%']!.right, chart.right);
      for (final text in ['3,000', '75%', 'Phone']) {
        expect(_isCut(tester, text), isFalse, reason: text);
      }
    });

    /// Where the ring and the labels stand, and no figure.
    Future<List<Rect>> labelsAlone(
      WidgetTester tester, {
      required double width,
      double? height,
      String Function(double)? formatValue,
      required bool showFigures,
    }) async {
      await _pump(
        tester,
        width: width,
        height: height,
        formatValue: formatValue,
        showFigures: showFigures,
      );
      expect(tester.takeException(), isNull);
      expect(drawn(tester), hasLength(4));
      return [
        _rect(tester, _chart),
        _rect(tester, _ring),
        for (final s in _channels) _rect(tester, _entry(s.label)),
      ];
    }

    testWidgets('a chart too narrow for them lists the labels as one without '
        'them', (tester) async {
      String format(double value) => '$value hours and 35 minutes';
      for (final width in [238.0, 260.0]) {
        expect(
          await labelsAlone(
            tester,
            width: width,
            formatValue: format,
            showFigures: true,
          ),
          await labelsAlone(tester, width: width, showFigures: false),
        );
      }
    });

    testWidgets('a height that would make the ring smaller for them lists the '
        'labels as one without them', (tester) async {
      await _pump(tester, width: 238, showFigures: true);
      final needed = _rect(tester, _chart).height;
      await _pump(tester, width: 238, height: needed, showFigures: true);
      expect(_rect(tester, _ring).height, _ringSize);
      expect(drawn(tester), hasLength(12));

      for (final height in [needed - 1, 200.0, 120.0]) {
        expect(
          await labelsAlone(
            tester,
            width: 238,
            height: height,
            showFigures: true,
          ),
          await labelsAlone(
            tester,
            width: 238,
            height: height,
            showFigures: false,
          ),
          reason: '$height',
        );
      }
      // Beside the ring they take no height.
      await _pump(tester, width: 600, height: 120, showFigures: true);
      expect(drawn(tester), hasLength(12));

      await _pump(tester, width: 238, height: needed, showFigures: true);
      expect(drawn(tester), hasLength(12));
    });

    testWidgets('a value is written by formatValue, a dash where there is '
        'none, and a slice with no share of the ring has none', (tester) async {
      await _pump(
        tester,
        width: 600,
        showFigures: true,
        formatValue: (v) => '${v.round()} kg',
        slices: const [
          ChartSlice('Apples', 30),
          ChartSlice('Pears', 10),
          ChartSlice('Plums', 0),
          ChartSlice('Phone', double.nan),
        ],
      );
      expect(tester.takeException(), isNull);
      expect(
        drawn(tester).keys,
        containsAll(['30 kg', '75%', '10 kg', '25%', '0 kg', '—']),
      );
      expect(find.textContaining('%'), findsNWidgets(2));
    });

    testWidgets('with no share at all, the values end the legend', (
      tester,
    ) async {
      await _pump(
        tester,
        width: 600,
        showFigures: true,
        slices: const [ChartSlice('Online', 0), ChartSlice('Phone', 0)],
      );
      expect(tester.takeException(), isNull);
      final zeros = find.text('0');
      expect(zeros, findsNWidgets(2));
      expect(tester.getRect(zeros.first).right, _rect(tester, _chart).right);
    });

    testWidgets('they follow the slices, and go and come', (tester) async {
      await _pump(tester, width: 600, showFigures: true);
      const two = [ChartSlice('Kiosk', 30), ChartSlice('Phone', 10)];
      await _pump(tester, width: 600, showFigures: true, slices: two);
      expect(
        drawn(tester).keys,
        unorderedEquals(['Kiosk', '30', '75%', 'Phone', '10', '25%']),
      );
      await _pump(tester, width: 600, slices: two);
      expect(drawn(tester).keys, unorderedEquals(['Kiosk', 'Phone']));
      await _pump(tester, width: 600, showFigures: true);
      expect(tester.takeException(), isNull);
      expect(drawn(tester), hasLength(12));
    });

    testWidgets('at twice the text size they line up and nothing overflows', (
      tester,
    ) async {
      for (final width in [238.0, 360.0, 600.0]) {
        await _pump(tester, width: width, showFigures: true, textScale: 2);
        expect(tester.takeException(), isNull, reason: '$width');
      }
      final texts = drawn(tester);
      expect(texts['6.7%']!.right, texts['54%']!.right);
    });

    testWidgets('a parent that asks for its size gives it that size', (
      tester,
    ) async {
      for (final width in [238.0, 600.0]) {
        await _pump(tester, width: width, showFigures: true);
        final free = _rect(tester, _chart);
        await _pump(
          tester,
          width: width,
          showFigures: true,
          wrap: (chart) => IntrinsicWidth(child: IntrinsicHeight(child: chart)),
        );
        expect(tester.takeException(), isNull);
        expect(drawn(tester), hasLength(12), reason: '$width');
        expect(_rect(tester, _chart).height, free.height);
      }
    });

    testWidgets('they are copied as the rows of a table, and only where they '
        'are drawn', (tester) async {
      final copied = <String>[];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text'] as String);
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      for (final height in [null, 200.0]) {
        await _pump(
          tester,
          width: 238,
          height: height,
          showFigures: true,
          wrap: (chart) => TextSelectionArea(
            focusNode: FocusNode()..requestFocus(),
            child: chart,
          ),
        );
        await tester.pump();
        final modifier = defaultTargetPlatform == .macOS
            ? LogicalKeyboardKey.metaLeft
            : LogicalKeyboardKey.controlLeft;
        await tester.sendKeyDownEvent(modifier);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
        await tester.sendKeyUpEvent(modifier);
        await tester.pump();
      }
      expect(copied, [
        'Online store\t48\t54%\n'
            'Market stall\t21\t24%\n'
            'Wholesale\t14\t16%\n'
            'Phone\t6\t6.7%',
        'Online store\nMarket stall\nWholesale\nPhone',
      ]);
    });
  });

  group('a line or bar chart\'s legend', () {
    const long = 'Returning customers who ordered again within thirty days';

    testWidgets('cuts a series name longer than the chart', (tester) async {
      await _pump(
        tester,
        width: 220,
        wrap: (_) => const LineChart(
          series: [
            ChartSeries(long, [3, 5, 4]),
            ChartSeries('New', [1, 2, 4]),
          ],
          labels: ['Jan', 'Feb', 'Mar'],
        ),
      );
      expect(tester.takeException(), isNull);
      final chart = _rect(tester, find.byType(LineChart));
      final entry = _rect(tester, _entry(long));
      expect(entry.left, chart.left);
      expect(entry.right, lessThanOrEqualTo(chart.right));
      expect(_isCut(tester, long), isTrue);
      expect(_isCut(tester, 'New'), isFalse);
    });

    testWidgets('with room, is a run of whole names', (tester) async {
      await _pump(
        tester,
        width: 900,
        wrap: (_) => const BarChart(
          series: [
            ChartSeries(long, [3, 5, 4]),
            ChartSeries('New', [1, 2, 4]),
          ],
          labels: ['Jan', 'Feb', 'Mar'],
        ),
      );
      expect(tester.takeException(), isNull);
      expect(_isCut(tester, long), isFalse);
      final first = _rect(tester, _entry(long));
      final second = _rect(tester, _entry('New'));
      expect(second.left, first.right + AdminSpacing.xl);
      expect(second.center.dy, first.center.dy);
    });
  });
}
