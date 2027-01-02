/// @docImport 'segmented.dart';
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:intl/intl.dart' show DateFormat, NumberFormat;
import 'package:material_ui/material_ui.dart';

import '../../l10n/admin_ui_localizations.dart';
import '../../l10n/date_locale.dart';
import '../../l10n/formats.dart';
import '../../theme/palette.dart';
import '../../theme/spacing.dart';
import '../../theme/tokens.dart';
import '../text_metrics.dart';
import 'chart_readout.dart';
import 'empty_state.dart';
import 'error_state.dart';
import 'error_text.dart';
import 'panel.dart';
import 'popover.dart' show PopoverAlign, PopoverSide;
import 'skeleton.dart';
import 'sparkline.dart' show lineRuns;

/// One named data series for [LineChart] / [BarChart]. [values] line up with the
/// chart's category labels by index. A null [color] is filled from the theme's
/// categorical ramp ([AdminPalette.chart]) in series order.
class const ChartSeries(
  final String label,

  /// One that is not finite, such as the average of a day with no order
  /// (`0 / 0`), is no value: it does not count in the axis' range, a line
  /// breaks there and a bar is left out. A chart with no other draws as an
  /// empty one.
  final List<double> values, {
  final Color? color,
});

/// One slice for a [DonutChart]. A null [color] takes the next colour of the
/// theme's categorical ramp, which says nothing about the slice: a slice with
/// a meaning of its own (a neutral "Pending", a failed share) passes its own,
/// since any ramp colour may be a red.
class const ChartSlice(
  final String label,

  /// One that is not finite is no value: the legend names the slice, and the
  /// ring leaves it out.
  final double value, {
  final Color? color,
});

/// One named series for [LineChart.time]: readings at the instants they were
/// taken, in any order. A null [color] is filled from the theme's categorical
/// ramp ([AdminPalette.chart]) in series order, as a [ChartSeries]' is.
class const ChartTimeSeries(
  final String label,

  /// A reading that is not finite is no value, as in [ChartSeries.values]:
  /// the line breaks at its instant, which the time axis still reaches.
  final List<(DateTime, double)> points, {
  final Color? color,
});

/// [n] series colours: the palette's categorical [AdminPalette.chart] ramp,
/// cycled — what every chart here gives a series or slice without its own
/// colour. Only a palette authored with an empty ramp falls back to rotating
/// the primary's hue, each step lifted to 3:1 on `surface`.
List<Color> chartSeriesColors(AdminPalette palette, int n) {
  final ramp = palette.chart;
  if (ramp.isNotEmpty) {
    return [for (var i = 0; i < n; i++) ramp[i % ramp.length]];
  }
  final base = HSLColor.fromColor(palette.primary);
  final dark = palette.brightness == Brightness.dark;
  final sat = base.saturation.clamp(0.45, 0.78);
  final light = dark ? 0.62 : 0.50;
  return [
    for (var i = 0; i < n; i++)
      palette.readableOn(
        HSLColor.fromAHSL(1, (base.hue + i * 47) % 360, sat, light).toColor(),
        surfaces: [palette.surface],
        minContrast: 3,
      ),
  ];
}

/// Each series' own colour, or the ramp's in series order.
List<Color> _resolve(List<Color?> own, AdminPalette palette) {
  final ramp = chartSeriesColors(palette, own.length);
  return [for (var i = 0; i < own.length; i++) own[i] ?? ramp[i]];
}

/// A multi-series line chart with value/category axes and an optional legend.
/// [curved] smooths the line; [area] fills beneath it (single series reads
/// best filled).
///
/// **Reading a value.** Pointing at the chart opens a card beside the nearest
/// point, with its category or its date and the value of each series there,
/// which it marks on the lines. The chart is one Tab stop, the latest point:
/// the left and right arrows go from point to point, Home and End to the
/// first and the last, and Escape puts the card away. A finger held on the
/// chart reads it too. A screen reader is told each point as its name and its
/// values, in place of the names on the axes; of more than 300 points, evenly
/// spread ones. [formatValue] writes the values; [showReadout] turns the card
/// and the Tab stop off.
///
/// This constructor spaces the points evenly, one per category label: months,
/// quarters, one value a day. Readings taken at irregular times go to
/// [LineChart.time], which places each at its instant, so two readings an
/// hour apart sit closer than two a week apart.
///
/// A category axis too crowded to name every point names every second, third
/// or further one, counted back from the last so the latest point is named;
/// the labels shown are evenly spaced. An empty label is not shown and not
/// counted, and its point is read without a name: name every category, and the
/// axis leaves out those it has no room for.
///
/// The value axis fits the data in round steps; [minY] and [maxY] fix either
/// end instead, as for a score out of 10 that reads against 10 when no value
/// reaches it. Marks outside a fixed range are cut at the plot's edge.
///
/// While [loading], the plot is a skeleton as tall as [height] under the
/// series' legend, so the chart is as tall as it is loaded and nothing moves
/// when the values land. The series' values are not read.
///
/// Right to left, the chart mirrors: the categories (or time) run from the
/// right, and the value axis stands on the right. Values default to the app's
/// locale in compact form ('1.2K', '1,2 k' in French), with as many digits as
/// tell one from the next ('12K', '12.05K'); [formatY] overrides that.
class LineChart extends StatelessWidget {
  /// The series of a category chart; empty on a [LineChart.time].
  final List<ChartSeries> series;
  final List<String> labels;

  /// The series of a [LineChart.time]; empty on a category chart.
  final List<ChartTimeSeries> timeSeries;
  final double height;
  final bool area;

  /// Smooths the line with a monotone cubic: between two points the curve
  /// never rises above or dips below both, so it draws no peak or dip the
  /// data does not have. False joins the points with straight segments.
  final bool curved;

  /// Marks every point. Without it a point no line reaches, a series' only
  /// one or one between two missing values, is still marked.
  final bool showDots;
  final bool showLegend;
  final int yTicks;

  /// Names a tick of the value axis; null writes it in compact form.
  final String Function(double)? formatY;

  /// Writes a value where the chart is read, exact where the axis is short:
  /// '€1,234.50' beside a tick of '€1.2K'. Null takes [formatY], or without
  /// it the value in the app's locale ('1,234.5').
  final String Function(double)? formatValue;

  /// Names an instant of a [LineChart.time] where the chart is read, such as
  /// 'June 2026' for the total of a month. Null writes its date, and its time
  /// of day where the readings have one.
  final String Function(DateTime)? formatTime;

  /// Whether pointing at the chart, or the keyboard, shows its values; see
  /// [LineChart]. A screen reader is told of them all the same.
  final bool showReadout;

  /// Anchor the y-axis at zero rather than auto-scaling to the data range.
  /// Defaults to [area] — a filled chart reads better off a zero baseline,
  /// while a plain line auto-scales so small movements stay visible. A
  /// [minY] takes its place.
  final bool? startAtZero;

  /// The bottom of the value axis whatever the data; null fits the data.
  final double? minY;

  /// The top of the value axis whatever the data; null fits the data.
  final double? maxY;

  /// Draws the plot as a skeleton; see [LineChart].
  final bool loading;

  final bool _time;

  const LineChart({
    super.key,
    required this.series,
    required this.labels,
    this.height = 220,
    this.area = false,
    this.curved = true,
    this.showDots = false,
    this.showLegend = true,
    this.yTicks = 4,
    this.formatY,
    this.formatValue,
    this.showReadout = true,
    this.startAtZero,
    this.minY,
    this.maxY,
    this.loading = false,
  }) : timeSeries = const [],
       formatTime = null,
       _time = false,
       assert(minY == null || maxY == null || minY < maxY);

  /// A line chart over time: each point of [series] at its instant, on an
  /// axis running from the earliest point to the latest.
  ///
  /// The axis is ticked on the calendar, as many ticks as fit: hours,
  /// midnights, the first day of the locale's week, months, years. Each is
  /// named in the app's locale ('Mar 2', '2 mars'; a month's tick by its
  /// name, January's by its year).
  const LineChart.time({
    super.key,
    required List<ChartTimeSeries> series,
    this.height = 220,
    this.area = false,
    this.curved = true,
    this.showDots = false,
    this.showLegend = true,
    this.yTicks = 4,
    this.formatY,
    this.formatValue,
    this.formatTime,
    this.showReadout = true,
    this.startAtZero,
    this.minY,
    this.maxY,
    this.loading = false,
  }) : timeSeries = series,
       series = const [],
       labels = const [],
       _time = true,
       assert(minY == null || maxY == null || minY < maxY);

  @override
  Widget build(BuildContext context) {
    final palette = context.colors;
    final colors = _resolve([
      for (final s in series) s.color,
      for (final s in timeSeries) s.color,
    ], palette);
    final names = [
      for (final s in series) s.label,
      for (final s in timeSeries) s.label,
    ];
    if (loading) {
      return _LoadingChart(
        legend: showLegend && names.length > 1
            ? [for (var i = 0; i < names.length; i++) (names[i], colors[i])]
            : const [],
        height: height,
      );
    }
    var lo = double.infinity, hi = -double.infinity;
    void reach(double v) {
      if (!v.isFinite) return;
      lo = math.min(lo, v);
      hi = math.max(hi, v);
    }

    for (final s in series) {
      s.values.forEach(reach);
    }
    DateTime? from, to;
    for (final s in timeSeries) {
      for (final (t, v) in s.points) {
        reach(v);
        if (from == null || t.isBefore(from)) from = t;
        if (to == null || t.isAfter(to)) to = t;
      }
    }
    if (startAtZero ?? area) lo = math.min(lo, 0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showLegend && names.length > 1) ...[
          _Legend(
            entries: [
              for (var i = 0; i < names.length; i++) (names[i], colors[i]),
            ],
          ),
          const Gap(AdminSpacing.lg),
        ],
        if (!hi.isFinite)
          SizedBox(height: height, width: double.infinity)
        else
          _AxisChart(
            height: height,
            dataMin: lo,
            dataMax: hi,
            minY: minY,
            maxY: maxY,
            yTicks: yTicks,
            formatY: formatY,
            x: _time
                ? _TimeAxis.of(context, from!, to!)
                : _Categories(
                    labels,
                    count: series.first.values.length,
                    points: true,
                  ),
            showReadout: showReadout,
            places: (layout) => _AxisPlaces(
              layout,
              _time
                  ? _InstantReadings(
                      timeSeries,
                      name: formatTime,
                      formats: context.adminFormats,
                    )
                  : _CategoryReadings(series, labels),
              names: names,
              colors: colors,
              format:
                  formatValue ??
                  formatY ??
                  _exact(
                    context.adminFormats,
                    reach: layout.scale.reach,
                    step: layout.scale.step,
                  ),
              surface: palette.surface,
              rule: palette.controlBorder,
            ),
            painter: (layout) => _LineChartPainter(
              layout: layout,
              series: series,
              timeSeries: timeSeries,
              colors: colors,
              area: area,
              curved: curved,
              showDots: showDots,
              grid: palette.border,
              dotFill: palette.surface,
            ),
          ),
      ],
    );
  }
}

/// A categorical bar chart. One series → plain bars; multiple → grouped bars,
/// or [stacked] segments. Negative values hang down from the zero line (and
/// stack downward). Pairs with a [LineChart] on the same dashboard, mirrors
/// right to left the same way and names its values the same.
///
/// It is read as a [LineChart] is, a category at a time: pointing anywhere
/// over or under a bar, the arrow keys and a screen reader give the category
/// and the value of each series there.
///
/// While [loading], the plot is a skeleton as tall as [height] under the
/// series' legend, as a [LineChart]'s is.
class const BarChart({
  super.key,
  required final List<ChartSeries> series,
  required final List<String> labels,
  final double height = 220,
  final bool stacked = false,
  final bool showLegend = true,
  final int yTicks = 4,

  /// Names a tick of the value axis; null writes it in compact form.
  final String Function(double)? formatY,

  /// Writes a value where the chart is read, as [LineChart.formatValue] does.
  final String Function(double)? formatValue,

  /// Whether pointing at the chart, or the keyboard, shows its values, as on
  /// a [LineChart].
  final bool showReadout = true,

  /// Draws the plot as a skeleton; see [BarChart].
  final bool loading = false,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final palette = context.colors;
    final colors = _resolve([for (final s in series) s.color], palette);
    if (loading) {
      return _LoadingChart(
        legend: showLegend && series.length > 1
            ? [
                for (var i = 0; i < series.length; i++)
                  (series[i].label, colors[i]),
              ]
            : const [],
        height: height,
      );
    }
    final count = series.isEmpty ? 0 : series.first.values.length;
    var lo = 0.0, hi = 0.0;
    for (var i = 0; i < count; i++) {
      var up = 0.0, down = 0.0;
      for (final s in series) {
        final v = _valueAt(s, i);
        if (stacked) {
          if (v > 0) up += v;
          if (v < 0) down += v;
        } else {
          up = math.max(up, v);
          down = math.min(down, v);
        }
      }
      hi = math.max(hi, up);
      lo = math.min(lo, down);
    }
    final empty = !series.any(
      (s) => s.values.take(count).any((v) => v.isFinite),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showLegend && series.length > 1) ...[
          _Legend(
            entries: [
              for (var i = 0; i < series.length; i++)
                (series[i].label, colors[i]),
            ],
          ),
          const Gap(AdminSpacing.lg),
        ],
        if (empty)
          SizedBox(height: height, width: double.infinity)
        else
          _AxisChart(
            height: height,
            dataMin: lo,
            dataMax: hi,
            yTicks: yTicks,
            formatY: formatY,
            x: _Categories(labels, count: count, points: false),
            showReadout: showReadout,
            places: (layout) => _AxisPlaces(
              layout,
              _CategoryReadings(series, labels),
              names: [for (final s in series) s.label],
              colors: colors,
              format:
                  formatValue ??
                  formatY ??
                  _exact(
                    context.adminFormats,
                    reach: layout.scale.reach,
                    step: layout.scale.step,
                  ),
              band: palette.tableRowHover,
            ),
            painter: (layout) => _BarChartPainter(
              layout: layout,
              series: series,
              colors: colors,
              stacked: stacked,
              grid: palette.border,
              radius: context.radii.radiusSmall,
            ),
          ),
      ],
    );
  }
}

/// The value of [s] in category [i], 0 where it has none: no bar.
double _valueAt(ChartSeries s, int i) =>
    i < s.values.length && s.values[i].isFinite ? s.values[i] : 0;

/// A donut (ring) chart for part-of-whole breakdowns, with an optional [center]
/// widget (a total, a percentage) and a legend listing each slice with its
/// value and its share of the whole. For a single progress value use
/// [ProgressRing] instead.
///
/// The legend stands beside the ring where every row fits there whole, and
/// under it, centred, where one does not. The values and the shares line up in
/// two columns, and a label too long for the chart is cut, never its figures.
/// A chart too narrow for them, or given a height where the ring would be
/// smaller for them, lists the labels alone. So does one without
/// [showFigures]: beside the ring, or wrapping under it. Given a height, those
/// take what they need and the ring draws in the rest.
///
/// Pointing at a slice opens a card beside it with its name, its value and its
/// share of the whole. The ring is one Tab stop, the last slice, whose arrow
/// keys go from slice to slice as on a [LineChart], and a screen reader is
/// told each slice as its name, its value and its share.
class const DonutChart({
  super.key,
  required final List<ChartSlice> slices,
  final double size = 160,
  final double thickness = 22,
  final Widget? center,
  final bool showLegend = true,

  /// Whether the legend writes each slice's value and its share after its
  /// label. Turn it off for labels that hold them already.
  final bool showFigures = true,

  /// Writes a slice's value in the legend and where the chart is read; null
  /// writes it in the app's locale ('1,234.5').
  final String Function(double)? formatValue,

  /// Whether pointing at a slice, or the keyboard, shows its value, as on a
  /// [LineChart].
  final bool showReadout = true,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ramp = chartSeriesColors(context.colors, slices.length);
    final colors = [
      for (var i = 0; i < slices.length; i++) slices[i].color ?? ramp[i],
    ];
    final places = _DonutPlaces(
      slices,
      colors: colors,
      thickness: thickness,
      formats: context.adminFormats,
      format:
          formatValue ??
          _exact(
            context.adminFormats,
            reach: slices.fold(
              0,
              (most, s) =>
                  s.value.isFinite ? math.max(most, s.value.abs()) : most,
            ),
          ),
      textDirection: Directionality.of(context),
    );
    final ring = SizedBox(
      width: size,
      height: size,
      // Square where the ring has to shrink too, for the focus ring around it.
      child: Center(
        child: AspectRatio(
          aspectRatio: 1,
          child: ChartReadout(
            enabled: showReadout,
            places: places,
            builder: (marks) => CustomPaint(
              painter: _DonutPainter(
                slices: slices,
                colors: colors,
                thickness: thickness,
                track: context.colors.border,
              ),
              foregroundPainter: marks,
              child: center == null ? null : Center(child: center),
            ),
          ),
        ),
      ),
    );

    if (!showLegend) return ring;
    // The columns are measured from their text, which a late font load changes;
    // a paragraph's intrinsic width can keep the fallback font's.
    return ListenableBuilder(
      listenable: PaintingBinding.instance.systemFonts,
      builder: (context, _) =>
          _DonutLegend(ring: ring, places: places, showFigures: showFigures),
    );
  }
}

/// A [DonutChart]'s ring with its legend.
class const _DonutLegend({
  required final Widget ring,
  required final _DonutPlaces places,
  required final bool showFigures,
}) extends StatefulWidget {
  @override
  State<_DonutLegend> createState() => _DonutLegendState();
}

class _DonutLegendState extends State<_DonutLegend> {
  /// Whether the chart has room for the figures, as it was last laid out.
  bool _shown = false;

  /// Whether the figures are text of the page, for a drag or a select-all to
  /// take: once they are shown.
  bool _selectable = false;

  void _onLayout(bool shown) {
    _shown = shown;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _selectable != _shown) {
        setState(() => _selectable = _shown);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final _DonutLegend(:ring, :places, :showFigures) = widget;
    final type = context.type;
    final labelStyle = _LegendEntry.styleOf(context);
    final shareStyle = labelStyle.copyWith(
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final valueStyle = shareStyle.copyWith(color: context.colors.foreground);
    final bold = MediaQuery.boldTextOf(context);
    double widthOf(String text, TextStyle style) => textWidthOf(
      context,
      text,
      bold ? type.weighted(style, FontWeight.bold) : style,
      exact: true,
    );
    Widget figure(String text, TextStyle style) {
      final figure = Text(
        text,
        style: style,
        // Physical: a number's own order, as [_number] says.
        textDirection: _number.hasMatch(text) ? TextDirection.ltr : null,
        maxLines: 1,
        softWrap: false,
        // Given no width, none of it is drawn.
        overflow: TextOverflow.clip,
      );
      return _selectable ? figure : SelectionContainer.disabled(child: figure);
    }

    var label = 0.0;
    var value = 0.0;
    var share = 0.0;
    final cells = <Widget>[];
    for (final (i, slice) in places.slices.indexed) {
      label = math.max(
        label,
        ChartSwatch.side + AdminSpacing.sm + widthOf(slice.label, labelStyle),
      );
      cells.add(_LegendEntry(slice.label, places.colors[i]));
      if (!showFigures) continue;
      final read = places.read(i).figures.single;
      final shareText = read.share ?? '';
      value = math.max(value, widthOf(read.value, valueStyle));
      share = math.max(share, widthOf(shareText, shareStyle));
      cells
        ..add(figure(read.value, valueStyle))
        ..add(figure(shareText, shareStyle));
    }
    return _DonutLayout(
      textDirection: Directionality.of(context),
      figures: showFigures,
      widths: (
        label: label,
        minLabel: math.min(
          label,
          MediaQuery.textScalerOf(context).scale(_minLabel),
        ),
        value: value,
        share: share,
      ),
      onLayout: _onLayout,
      ring: ring,
      // A screen reader hears the labels with their figures, on the ring.
      cells: [for (final cell in cells) ExcludeSemantics(child: cell)],
    );
  }

  /// A number with nothing but a percent or a currency sign against it, which
  /// runs left to right in a page that reads the other way too. Said so, or a
  /// drag across it there selects nothing of what it passes. A sign, a space
  /// or a unit stands where the page's direction puts it.
  static final _number = RegExp(
    r'^(?:[0-9۰-۹.,٫٬%٪\p{Sc}\u200E\u202F]+|[٠-٩٫٬]+(?:٪\u061C)?)$',
    unicode: true,
  );

  /// The least of a label, swatch included, to stand before its figures, at
  /// the normal text size.
  static const _minLabel = 64.0;
}

/// How wide the columns of a donut's legend are: its widest label, swatch
/// included, what has to be left of it beside the figures, and its widest
/// value and share, 0 where there is none.
typedef _DonutWidths = ({
  double label,
  double minLabel,
  double value,
  double share,
});

/// A [DonutChart]'s ring and its legend: a table of the labels and their
/// [figures], or the labels alone without them or where they have no room.
/// Beside the ring while each row fits there at its own width, otherwise
/// centred under it, the labels alone in runs.
class _DonutLayout extends MultiChildRenderObjectWidget {
  final TextDirection textDirection;
  final bool figures;
  final _DonutWidths widths;

  /// Told whether the figures have room, as they come to have some or none.
  final ValueChanged<bool> onLayout;

  /// [cells] has the label of each slice, each with its value and its share
  /// after it where there are [figures].
  _DonutLayout({
    required Widget ring,
    required List<Widget> cells,
    required this.textDirection,
    required this.figures,
    required this.widths,
    required this.onLayout,
  }) : super(children: [ring, ...cells]);

  @override
  _RenderDonutLayout createRenderObject(BuildContext context) =>
      _RenderDonutLayout(textDirection, figures, widths, onLayout);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderDonutLayout renderObject,
  ) => renderObject
    ..textDirection = textDirection
    ..figures = figures
    ..widths = widths
    ..onLayout = onLayout;
}

class _DonutParentData extends ContainerBoxParentData<RenderBox> {}

/// A line of the legend: its children, each with its size and how far from
/// the start of the line it stands.
typedef _DonutLine = ({
  List<(RenderBox, Size, double)> children,
  double width,
  double height,
});

typedef _DonutPlan = ({
  Size size,

  /// What the children take, which is more than [size] where the chart was
  /// given less room than it needs.
  Size content,

  List<(RenderBox, Offset)> offsets,
});

class _RenderDonutLayout(
  var TextDirection _textDirection,
  var bool _figures,
  var _DonutWidths _widths,
  var ValueChanged<bool> onLayout,
) extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _DonutParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _DonutParentData>,
        DebugOverflowIndicatorMixin {
  /// Between the ring and the legend beside it.
  static const _beside = AdminSpacing.xxl;

  /// Between the ring and the legend under it, as a line chart's legend
  /// stands off its plot.
  static const _under = AdminSpacing.lg;

  /// Between two entries of a run, and between two runs or two rows: a
  /// chart's legend above its plot wraps on the same two.
  static const _entryGap = AdminSpacing.xl;
  static const _rowGap = AdminSpacing.md;

  /// Before a value and before its share: what a copy takes for the next
  /// column of a table, in a [TextSelectionArea].
  static const _figureGap = AdminSpacing.xl;

  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  set figures(bool value) {
    if (value == _figures) return;
    _figures = value;
    markNeedsLayout();
  }

  set widths(_DonutWidths value) {
    if (value == _widths) return;
    _widths = value;
    markNeedsLayout();
  }

  Size _content = Size.zero;

  /// What [onLayout] was last told.
  bool _shown = false;

  RenderBox get _ring => firstChild!;

  /// The cells of each slice: its label, then its value and its share where
  /// there are figures.
  List<List<RenderBox>> get _slices {
    final slices = <List<RenderBox>>[];
    for (
      var child = childAfter(_ring);
      child != null;
      child = childAfter(child)
    ) {
      if (slices.isEmpty || slices.last.length == (_figures ? 3 : 1)) {
        slices.add([]);
      }
      slices.last.add(child);
    }
    return slices;
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _DonutParentData) {
      child.parentData = _DonutParentData();
    }
  }

  /// What the two columns of figures take after the labels.
  double get _figuresWidth => [_widths.value, _widths.share].fold(
    0,
    (width, column) => column > 0 ? width + _figureGap + column : width,
  );

  @override
  double computeMinIntrinsicWidth(double height) {
    var width = _ring.getMinIntrinsicWidth(height);
    for (final [label, ...] in _slices) {
      width = math.max(width, label.getMinIntrinsicWidth(double.infinity));
    }
    return width;
  }

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _ring.getMaxIntrinsicWidth(height) +
      _beside +
      _widths.label +
      _figuresWidth;

  @override
  double computeMinIntrinsicHeight(double width) => _plan(
    BoxConstraints(maxWidth: width),
    ChildLayoutHelper.dryLayoutChild,
  ).size.height;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);

  // A chart has no baseline.
  @override
  double? computeDryBaseline(
    covariant BoxConstraints constraints,
    TextBaseline baseline,
  ) => null;

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      _plan(constraints, ChildLayoutHelper.dryLayoutChild).size;

  @override
  void performLayout() {
    final plan = _plan(constraints, ChildLayoutHelper.layoutChild);
    size = plan.size;
    _content = plan.content;
    for (final (child, offset) in plan.offsets) {
      (child.parentData! as _DonutParentData).offset = offset;
    }
    final shown =
        _figures && _slices.any((cells) => cells.last.constraints.maxWidth > 0);
    if (shown != _shown) onLayout(_shown = shown);
  }

  _DonutPlan _plan(BoxConstraints constraints, ChildLayouter layoutChild) {
    final ring = _ring;
    final slices = _slices;
    final maxWidth = constraints.maxWidth;
    final label = _widths.label;
    final labelsBeside =
        ring.getMaxIntrinsicWidth(double.infinity) + _beside + label;

    if (_figures) {
      final figures = _figuresWidth;
      if (labelsBeside + figures <= maxWidth) {
        return _planBeside(constraints, layoutChild, ring, [
          for (final cells in slices)
            _row(layoutChild, cells, label, double.infinity),
        ]);
      }
      final room = maxWidth - figures;
      if (_widths.minLabel <= room) {
        final rows = [
          for (final cells in slices)
            _row(layoutChild, cells, math.min(label, room), room),
        ];
        final height = _heightOf(rows);
        bool fitsIn(double most) => height <= most + precisionErrorTolerance;
        // The ring is no smaller for them: all of it has room over them, or
        // the labels alone would be under it too, and as tall.
        final side = math.min(
          maxWidth,
          ring.getMaxIntrinsicHeight(double.infinity),
        );
        if (fitsIn(constraints.maxHeight - _under - side) ||
            labelsBeside > maxWidth &&
                fitsIn(
                  _heightOf(
                    _labels(
                      ChildLayoutHelper.dryLayoutChild,
                      slices,
                      maxWidth,
                      wrap: true,
                    ),
                  ),
                )) {
          return _planUnder(constraints, layoutChild, ring, rows);
        }
      }
    }

    return labelsBeside <= maxWidth
        ? _planBeside(
            constraints,
            layoutChild,
            ring,
            _labels(layoutChild, slices, double.infinity, wrap: false),
          )
        : _planUnder(
            constraints,
            layoutChild,
            ring,
            _labels(layoutChild, slices, maxWidth, wrap: true),
          );
  }

  static double _heightOf(List<_DonutLine> lines) => lines.fold(
    0,
    (height, line) => height + (height == 0 ? 0 : _rowGap) + line.height,
  );

  /// A row of the table: the label at the start of its column, [labelWidth]
  /// wide, cut where it is longer than its [room], and each figure at the end
  /// of its own.
  _DonutLine _row(
    ChildLayouter layoutChild,
    List<RenderBox> cells,
    double labelWidth,
    double room,
  ) {
    final [label, value, share] = cells;
    final labelSize = layoutChild(label, BoxConstraints(maxWidth: room));
    final children = [(label, labelSize, 0.0)];
    var width = labelWidth;
    var height = labelSize.height;
    for (final (figure, column) in [
      (value, _widths.value),
      (share, _widths.share),
    ]) {
      if (column > 0) width += _figureGap + column;
      final size = layoutChild(figure, const BoxConstraints());
      children.add((figure, size, width - size.width));
      height = math.max(height, size.height);
    }
    return (children: children, width: width, height: height);
  }

  /// The labels alone, each on a line of its own, or as many to a line as
  /// [maxWidth] holds where they [wrap].
  List<_DonutLine> _labels(
    ChildLayouter layoutChild,
    List<List<RenderBox>> slices,
    double maxWidth, {
    required bool wrap,
  }) {
    final lines = <_DonutLine>[];
    for (final [label, ...figures] in slices) {
      final size = layoutChild(label, BoxConstraints(maxWidth: maxWidth));
      final last = wrap ? lines.lastOrNull : null;
      final joins =
          last != null && last.width + _entryGap + size.width <= maxWidth;
      final start = joins ? last.width + _entryGap : 0.0;
      final width = start + size.width;
      final children = [
        (label, size, start),
        // Given no width, none of a figure is drawn.
        for (final figure in figures)
          (
            figure,
            layoutChild(figure, const BoxConstraints(maxWidth: 0)),
            width,
          ),
      ];
      if (joins) {
        lines.last = (
          children: [...last.children, ...children],
          width: width,
          height: math.max(last.height, size.height),
        );
      } else {
        lines.add((children: children, width: width, height: size.height));
      }
    }
    return lines;
  }

  /// The ring, then the lines in a column, each centred on the taller of the
  /// two: what a row of a ring and a column drew.
  _DonutPlan _planBeside(
    BoxConstraints constraints,
    ChildLayouter layoutChild,
    RenderBox ring,
    List<_DonutLine> lines,
  ) {
    final ringSize = layoutChild(
      ring,
      BoxConstraints(maxHeight: constraints.maxHeight),
    );
    final legendWidth = lines.fold(0.0, (w, line) => math.max(w, line.width));
    // Each line keeps the gap under it, the last one too, as the column this
    // layout replaced did: no chart that fitted moves.
    final legendHeight = _heightOf(lines) + (lines.isEmpty ? 0 : _rowGap);

    final content = Size(
      ringSize.width + _beside + legendWidth,
      math.max(ringSize.height, legendHeight),
    );
    final size = constraints.constrain(content);
    return (
      size: size,
      content: content,
      offsets: [
        (
          ring,
          Offset(
            _textDirection == TextDirection.rtl
                ? size.width - ringSize.width
                : 0,
            (size.height - ringSize.height) / 2,
          ),
        ),
        ..._placeLines(
          size,
          lines,
          (_) => ringSize.width + _beside,
          (size.height - legendHeight) / 2,
        ),
      ],
    );
  }

  /// The ring over the lines, each centred. The lines are laid out first, and
  /// the ring in the height they leave.
  _DonutPlan _planUnder(
    BoxConstraints constraints,
    ChildLayouter layoutChild,
    RenderBox ring,
    List<_DonutLine> lines,
  ) {
    final under = lines.isEmpty ? 0.0 : _under + _heightOf(lines);
    final ringSize = layoutChild(
      ring,
      BoxConstraints(
        maxWidth: constraints.maxWidth,
        maxHeight: math.max(0, constraints.maxHeight - under),
      ),
    );
    final content = Size(
      lines.fold(ringSize.width, (w, line) => math.max(w, line.width)),
      ringSize.height + under,
    );
    final size = constraints.constrain(content);
    return (
      size: size,
      content: content,
      offsets: [
        (ring, Offset((size.width - ringSize.width) / 2, 0)),
        ..._placeLines(
          size,
          lines,
          (line) => (size.width - line.width) / 2,
          ringSize.height + _under,
        ),
      ],
    );
  }

  /// Where the children of [lines] stand in a chart of [size]: each line from
  /// [start] in from the leading edge, the first at [top].
  Iterable<(RenderBox, Offset)> _placeLines(
    Size size,
    List<_DonutLine> lines,
    double Function(_DonutLine line) start,
    double top,
  ) sync* {
    final rtl = _textDirection == TextDirection.rtl;
    var y = top;
    for (final line in lines) {
      for (final (child, childSize, at) in line.children) {
        final x = start(line) + at;
        yield (
          child,
          Offset(
            rtl ? size.width - x - childSize.width : x,
            y + (line.height - childSize.height) / 2,
          ),
        );
      }
      y += line.height + _rowGap;
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    defaultPaint(context, offset);
    // A chart given less height than its legend needs says so, as the row
    // and column this layout replaced did.
    assert(() {
      if (_content.width > size.width + precisionErrorTolerance ||
          _content.height > size.height + precisionErrorTolerance) {
        paintOverflowIndicator(
          context,
          offset,
          Offset.zero & size,
          Offset.zero & _content,
        );
      }
      return true;
    }());
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

/// A single-value progress ring (0..1) — a gauge for completion, usage, or
/// quota. For a multi-slice breakdown use [DonutChart].
class const ProgressRing({
  super.key,

  /// 0 and below is an empty ring, 1 and above a full one, infinity too: 5
  /// used of a quota of 0 is over it. [double.nan], such as 0 used of 0, is
  /// no value: the ring stays empty.
  required final double value,
  final double size = 120,
  final double thickness = 12,
  final Color? color,
  final Widget? center,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _ProgressRingPainter(
          value: value.isNaN ? 0 : value.clamp(0.0, 1.0),
          color: color ?? context.colors.primary,
          track: context.colors.border,
          thickness: thickness,
        ),
        child: center == null ? null : Center(child: center),
      ),
    );
  }
}

/// One row of a [BarList].
class const BarListItem(
  final String label,

  /// One that is not finite is no value: the row has no bar, a dash for its
  /// figure, and stands last in a sorted list.
  final double value, {
  final Color? color,
  final Widget? leading,

  /// A second figure after the value, muted, as the app formats it: a funnel
  /// step's share of the first ('84%'), or a second count ('4,120 times').
  /// The list lines the details up in a column of their own, as it does the
  /// values, so they read down the rows and never cut into the label.
  final String? detail,
});

/// A ranked horizontal-bar list — the "top N" dashboard pattern (top pages,
/// referrers, products): each row is a label on a proportional bar with its
/// value trailing. Bars scale to [max] (defaults to the largest value), grow
/// from the start edge, and take the first chart colour unless an item has
/// its own. Sorted descending unless [sort] is false; capped at [maxItems] if
/// set. Values default to the app's locale in compact form.
///
/// The values stand in a column at the end, each at its end edge, and a
/// [BarListItem.detail] in a muted column after them, so every row's bar
/// runs along the same track and a bar's length compares with every other.
/// A narrow list cuts its labels, never its figures.
///
/// While [loading], each row's bar and value are pulsing bars, and the list
/// is exactly as tall as it is loaded, so nothing moves when the values land.
/// A row's [BarListItem.label] still shows, so the list names what is coming;
/// for rows not known yet, give as many items as are expected with empty
/// labels. The values are ignored and the rows keep their order. A row given
/// a [BarListItem.detail], whatever its text, shows a pulsing bar in its
/// place too.
class const BarList({
  super.key,
  required final List<BarListItem> items,
  final double? max,
  final bool sort = true,
  final int? maxItems,
  final double barHeight = 30,
  final String Function(double)? formatValue,

  /// Draws the bars and values as skeletons; see [BarList].
  final bool loading = false,
}) extends StatelessWidget {
  /// The share of the width each loading row's bar takes, one per row and
  /// the last for the rest: falling, as a ranked list does.
  static const _loadingBars = [0.92, 0.74, 0.6, 0.48, 0.38, 0.3];

  /// The width of a loading value's bar, and of a loading detail's, at the
  /// normal text size.
  static const _loadingValueWidth = 40.0;
  static const _loadingDetailWidth = 32.0;

  @override
  Widget build(BuildContext context) {
    // The figures' columns are measured from their text, which a late font
    // load changes.
    final list = ListenableBuilder(
      listenable: PaintingBinding.instance.systemFonts,
      builder: (context, _) => _list(context),
    );
    if (!loading) return list;
    return Semantics(
      container: true,
      label: context.adminL10n.loading,
      child: SkeletonGroup(child: list),
    );
  }

  Widget _list(BuildContext context) {
    final colors = context.colors;
    final format = formatValue ?? context.adminFormats.compact;
    String figureOf(BarListItem item) =>
        item.value.isFinite ? format(item.value) : '—';
    // Under every value, for a row without one.
    double rank(BarListItem item) =>
        item.value.isFinite ? item.value : double.negativeInfinity;

    var rows = items;
    if (sort && !loading) {
      rows = [...items]..sort((a, b) => rank(b).compareTo(rank(a)));
    }
    if (maxItems != null && rows.length > maxItems!) {
      rows = rows.sublist(0, maxItems!);
    }
    final top = max ?? rows.fold<double>(0, (m, i) => math.max(m, rank(i)));
    final scale = top <= 0 ? 1.0 : top;
    // Taller by as much as the labels grow at a large text size.
    final barHeight = this.barHeight + textGrowthOf(context, context.type.body);
    final radius = BorderRadius.circular(context.radii.radiusSmall);
    final valueStyle = context.type.bodyStrong.copyWith(
      color: colors.foregroundSecondary,
    );
    final detailStyle = context.type.body.copyWith(
      color: colors.foregroundMuted,
    );
    final scaler = MediaQuery.textScalerOf(context);

    // Each figure column is as wide as its widest figure, so the figures end
    // on one edge and every bar runs along the same track.
    var valueWidth = 0.0;
    var detailWidth = 0.0;
    var details = false;
    for (final item in rows) {
      valueWidth = math.max(
        valueWidth,
        loading
            ? scaler.scale(_loadingValueWidth)
            : textWidthOf(context, figureOf(item), valueStyle),
      );
      final detail = item.detail;
      if (detail == null) continue;
      details = true;
      detailWidth = math.max(
        detailWidth,
        loading
            ? scaler.scale(_loadingDetailWidth)
            : textWidthOf(context, detail, detailStyle),
      );
    }

    Widget bar(int index, BarListItem item) {
      if (loading) {
        return FractionallySizedBox(
          alignment: AlignmentDirectional.centerStart,
          widthFactor: _loadingBars[math.min(index, _loadingBars.length - 1)],
          child: Skeleton(height: barHeight, borderRadius: radius),
        );
      }
      return FractionallySizedBox(
        alignment: AlignmentDirectional.centerStart,
        widthFactor: (rank(item) / scale).clamp(0.0, 1.0),
        child: Container(
          height: barHeight,
          decoration: BoxDecoration(
            color: (item.color ?? colors.chart.first)
                // token-literal: a bar's wash under its value
                .withValues(alpha: 0.16),
            borderRadius: radius,
          ),
        ),
      );
    }

    // A figure in its column: its text at the column's end edge, or a
    // pulsing bar while the list loads.
    Widget figure(String text, TextStyle style, double width) => SizedBox(
      width: width,
      child: loading
          ? SkeletonText(style: style, width: width)
          : Text(
              text,
              style: style,
              textAlign: TextAlign.end,
              maxLines: 1,
              softWrap: false,
            ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (index, item) in rows.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: AdminSpacing.sm),
            child: Row(
              children: [
                Expanded(
                  child: Stack(
                    children: [
                      bar(index, item),
                      SizedBox(
                        height: barHeight,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AdminSpacing.md,
                          ),
                          child: Row(
                            children: [
                              ?item.leading,
                              if (item.leading != null)
                                const Gap(AdminSpacing.md),
                              Expanded(
                                child: Text(
                                  item.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.type.body.copyWith(
                                    color: colors.foreground,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Gap(AdminSpacing.lg),
                figure(loading ? '' : figureOf(item), valueStyle, valueWidth),
                if (details) ...[
                  const Gap(AdminSpacing.md),
                  if (item.detail case final detail?)
                    figure(detail, detailStyle, detailWidth)
                  else
                    SizedBox(width: detailWidth),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

/// A dashboard tile that frames any chart: a [Panel] with a [title]/[subtitle]
/// header, an optional [trailing] slot (e.g. a period selector), and built-in
/// [loading], [error] and [isEmpty] states so a chart drops in without each
/// caller re-implementing them.
///
/// The states take the chart's place in that order: a card that is
/// [loading] shows its skeleton whatever else is set, so a retry in flight
/// hides the [error] it retries; an [error] shows over [isEmpty], since a
/// load that failed has no data to call empty.
///
/// [trailing] sits at the header's end while the title keeps at least
/// [minTitleWidth] beside it (or, when shorter, the one-line width of its
/// title and subtitle); otherwise it goes under the title, at the start,
/// above the chart. So a control too wide to share a narrow card, such as a
/// four-option [Segmented] on a card in a column of two, leaves the title its
/// lines rather than a sliver; given less than its own width there, it is
/// laid out at the card's.
///
/// [trailing] belongs to the header in every state: [loading], [error] and
/// [isEmpty] replace the chart alone, so a control that picks what the chart
/// shows stays where it is, and usable, while its data loads, when the load
/// failed or when the selection it picked has none.
class const ChartCard({
  super.key,
  required final String title,
  required final Widget chart,
  final String? subtitle,

  /// A control at the header's end, or under the title when the card is too
  /// narrow for both; see [ChartCard].
  final Widget? trailing,
  final bool loading = false,

  /// What this card's load failed with, or null. It is shown in the chart's
  /// place as an [ErrorState]: the localized "Couldn't load" over the error
  /// in words ([ErrorTextScope.describe]), never its raw text. For a
  /// dashboard whose cards load apart; one whose cards share a load shows
  /// one [ErrorState] for the page.
  final Object? error,

  /// Loads again. With an [error], the card shows a Retry button that calls
  /// it; null shows none.
  final VoidCallback? onRetry,

  /// The key of the Retry button, to find it by in a test.
  final Key? retryKey,
  final bool isEmpty = false,

  /// Shown when [isEmpty]; the localized "No data for this period" when null.
  final String? emptyMessage,
  final double bodyHeight = 220,
}) extends StatelessWidget {
  /// The narrowest the title gets before [trailing] goes under it.
  static const minTitleWidth = 200.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final titleStyle = context.type.bodyStrong.copyWith(
      color: colors.foreground,
    );
    final subtitleStyle = context.type.caption.copyWith(
      color: colors.foregroundMuted,
    );
    final Widget body;
    if (loading) {
      body = SizedBox(height: bodyHeight, child: const _ChartSkeleton());
    } else if (error case final error?) {
      body = ErrorState(
        title: context.adminL10n.couldNotLoad,
        message: ErrorTextScope.describe(context, error),
        onRetry: onRetry,
        retryKey: retryKey,
        minHeight: bodyHeight,
      );
    } else if (isEmpty) {
      body = EmptyState(
        icon: context.icons.chart,
        title: emptyMessage ?? context.adminL10n.display.chartEmpty,
        minHeight: bodyHeight,
      );
    } else {
      body = chart;
    }

    return Panel(
      padding: EdgeInsets.all(context.cardStyle.padding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // The title's width is measured from its text, which a late font
          // load changes; a paragraph's intrinsic width can keep the
          // fallback font's.
          ListenableBuilder(
            listenable: PaintingBinding.instance.systemFonts,
            builder: (context, _) => _CardHeader(
              textDirection: Directionality.of(context),
              titleWidth: trailing == null
                  ? 0
                  : math.min(
                      minTitleWidth,
                      math.max(
                        textWidthOf(context, title, titleStyle),
                        subtitle == null
                            ? 0.0
                            : textWidthOf(context, subtitle!, subtitleStyle),
                      ),
                    ),
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, style: titleStyle),
                  if (subtitle != null) ...[
                    const Gap(AdminSpacing.xxs),
                    Text(subtitle!, style: subtitleStyle),
                  ],
                ],
              ),
              trailing: trailing,
            ),
          ),
          const Gap(AdminSpacing.xl),
          body,
        ],
      ),
    );
  }
}

enum _CardHeaderSlot { title, trailing }

/// A [ChartCard]'s title block and its trailing widget. Side by side, both
/// at the top and the trailing widget at the end, while the title keeps
/// [titleWidth]; otherwise the trailing widget goes under the title, at the
/// start.
class const _CardHeader({
  required final Widget title,
  required final Widget? trailing,

  /// The least the title keeps beside the trailing widget.
  required final double titleWidth,
  required final TextDirection textDirection,
}) extends SlottedMultiChildRenderObjectWidget<_CardHeaderSlot, RenderBox> {
  @override
  Iterable<_CardHeaderSlot> get slots => _CardHeaderSlot.values;

  @override
  Widget? childForSlot(_CardHeaderSlot slot) => switch (slot) {
    _CardHeaderSlot.title => title,
    _CardHeaderSlot.trailing => trailing,
  };

  @override
  _RenderCardHeader createRenderObject(BuildContext context) =>
      _RenderCardHeader(titleWidth: titleWidth, textDirection: textDirection);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderCardHeader renderObject,
  ) {
    renderObject
      ..titleWidth = titleWidth
      ..textDirection = textDirection;
  }
}

class _RenderCardHeader({
  required var double _titleWidth,
  required var TextDirection _textDirection,
}) extends RenderBox
    with SlottedContainerRenderObjectMixin<_CardHeaderSlot, RenderBox> {
  /// Between the title and the trailing widget beside it, or under it.
  static const _gap = AdminSpacing.lg;
  set titleWidth(double value) {
    if (value == _titleWidth) return;
    _titleWidth = value;
    markNeedsLayout();
  }

  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  RenderBox get _title => childForSlot(_CardHeaderSlot.title)!;
  RenderBox? get _trailing => childForSlot(_CardHeaderSlot.trailing);

  @override
  double computeMinIntrinsicWidth(double height) => math.max(
    _title.getMinIntrinsicWidth(height),
    _trailing?.getMinIntrinsicWidth(height) ?? 0,
  );

  @override
  double computeMaxIntrinsicWidth(double height) {
    final trailing = _trailing?.getMaxIntrinsicWidth(height);
    return _title.getMaxIntrinsicWidth(height) +
        (trailing == null ? 0 : _gap + trailing);
  }

  @override
  double computeMinIntrinsicHeight(double width) => _plan(
    BoxConstraints(maxWidth: width),
    ChildLayoutHelper.dryLayoutChild,
  ).size.height;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      computeMinIntrinsicHeight(width);

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      _plan(constraints, ChildLayoutHelper.dryLayoutChild).size;

  @override
  void performLayout() {
    final plan = _plan(constraints, ChildLayoutHelper.layoutChild);
    size = plan.size;
    for (final (child, offset) in plan.offsets) {
      (child.parentData! as BoxParentData).offset = offset;
    }
  }

  ({Size size, List<(RenderBox, Offset)> offsets}) _plan(
    BoxConstraints constraints,
    ChildLayouter layoutChild,
  ) {
    final width = constraints.hasBoundedWidth
        ? constraints.maxWidth
        : computeMaxIntrinsicWidth(double.infinity);
    final rtl = _textDirection == TextDirection.rtl;
    // The x of a box [w] wide starting [start] in from the leading edge.
    double x(double start, double w) => rtl ? width - start - w : start;

    final title = _title;
    final trailing = _trailing;
    if (trailing == null) {
      final titleSize = layoutChild(
        title,
        BoxConstraints.tightFor(width: width),
      );
      return (
        size: constraints.constrain(Size(width, titleSize.height)),
        offsets: [(title, Offset.zero)],
      );
    }

    // At its own width, as a row lays out a child it does not stretch.
    var trailingSize = layoutChild(trailing, const BoxConstraints());
    final beside = width - trailingSize.width - _gap;
    final inline = beside >= _titleWidth;
    if (!inline && trailingSize.width > width) {
      trailingSize = layoutChild(trailing, BoxConstraints(maxWidth: width));
    }
    final titleSize = layoutChild(
      title,
      BoxConstraints.tightFor(width: math.max(0, inline ? beside : width)),
    );

    final Offset trailingOffset;
    final double height;
    if (inline) {
      trailingOffset = Offset(
        x(width - trailingSize.width, trailingSize.width),
        0,
      );
      height = math.max(titleSize.height, trailingSize.height);
    } else {
      trailingOffset = Offset(
        x(0, trailingSize.width),
        titleSize.height + _gap,
      );
      height = titleSize.height + _gap + trailingSize.height;
    }
    return (
      size: constraints.constrain(Size(width, height)),
      offsets: [
        (title, Offset(x(0, titleSize.width), 0)),
        (trailing, trailingOffset),
      ],
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final child in children) {
      context.paintChild(
        child,
        offset + (child.parentData! as BoxParentData).offset,
      );
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final child in children.toList().reversed) {
      final hit = result.addWithPaintOffset(
        offset: (child.parentData! as BoxParentData).offset,
        position: position,
        hitTest: (result, transformed) =>
            child.hitTest(result, position: transformed),
      );
      if (hit) return true;
    }
    return false;
  }
}

class const _ChartSkeleton() extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SkeletonGroup(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final f in const [0.4, 0.7, 0.5, 0.85, 0.6, 1.0, 0.75]) ...[
            Expanded(
              child: FractionallySizedBox(
                heightFactor: f,
                alignment: Alignment.bottomCenter,
                child: const Skeleton(width: double.infinity, height: 999),
              ),
            ),
            const Gap(AdminSpacing.md),
          ],
        ],
      ),
    );
  }
}

/// A [LineChart] or [BarChart] while it loads: its legend, and the plot's
/// height in skeleton.
class const _LoadingChart({
  required final List<(String, Color)> legend,
  required final double height,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: context.adminL10n.loading,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (legend.isNotEmpty) ...[
            _Legend(entries: legend),
            const Gap(AdminSpacing.lg),
          ],
          SizedBox(height: height, child: const _ChartSkeleton()),
        ],
      ),
    );
  }
}

// ── shared ──────────────────────────────────────────────────────────────────

class const _Legend({required final List<(String, Color)> entries})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AdminSpacing.xl,
      runSpacing: AdminSpacing.md,
      children: [
        for (final (label, color) in entries) _LegendEntry(label, color),
      ],
    );
  }
}

/// One series or slice of a legend: its swatch and its name, on one line. An
/// entry given less than its width cuts the name, never the swatch.
class const _LegendEntry(final String label, final Color color)
    extends StatelessWidget {
  static TextStyle styleOf(BuildContext context) =>
      context.type.caption.copyWith(color: context.colors.foregroundMuted);

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ChartSwatch(color),
        const Gap(AdminSpacing.sm),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: styleOf(context),
          ),
        ),
      ],
    );
  }
}

/// A "nice" axis scale: rounded min/max bounding the data, divided into [ticks]
/// even steps that land on human numbers (1/2/5 × 10ⁿ). A fixed `min` or
/// `max` is kept as given, and the steps divide the range between.
class const _Scale(final double min, final double max, final double step) {
  factory _Scale.nice(
    double lo,
    double hi,
    int ticks, {
    double? min,
    double? max,
  }) {
    lo = min ?? lo;
    hi = max ?? hi;
    // A fixed end past every value: the fitted end meets it.
    if (hi < lo) {
      if (max == null) {
        hi = lo;
      } else {
        lo = hi;
      }
    }
    if (lo == hi) {
      final pad = lo == 0 ? 1.0 : lo.abs() * 0.5;
      if (max == null) {
        hi = lo + pad;
      } else {
        lo = hi - pad;
      }
    }
    final range = _niceNum(hi - lo, false);
    final step = _niceNum(range / (ticks - 1).clamp(1, 1000), true);
    return _Scale(
      min ?? (lo / step).floor() * step,
      max ?? (hi / step).ceil() * step,
      step,
    );
  }

  /// The farthest it goes from zero.
  double get reach => math.max(min.abs(), max.abs());

  /// The multiples of [step] from [min] to [max].
  Iterable<double> get gridLines sync* {
    // Leeway for the rounding in min / step.
    const slack = 1e-9;
    for (
      var i = (min / step - slack).ceil();
      i * step <= max + step * slack;
      i++
    ) {
      yield i * step;
    }
  }

  static double _niceNum(double range, bool round) {
    if (range == 0) return 1;
    final exp = (math.log(range) / math.ln10).floor();
    final frac = range / math.pow(10, exp);
    final double nice;
    if (round) {
      nice = frac < 1.5 ? 1 : (frac < 3 ? 2 : (frac < 7 ? 5 : 10));
    } else {
      nice = frac <= 1 ? 1 : (frac <= 2 ? 2 : (frac <= 5 ? 5 : 10));
    }
    return nice * math.pow(10, exp);
  }
}

/// What an axis chart's x axis runs along.
sealed class const _XAxis();

/// [count] categories in order, named by [labels]: on points from edge to
/// edge of the plot ([points], a line) or centred in equal slots (bars).
class const _Categories(
  final List<String> labels, {
  required final int count,
  required final bool points,
}) extends _XAxis;

/// Time from [from] to [to], in proportion, ticked on the calendar and
/// named in the app's locale.
class _TimeAxis extends _XAxis {
  final DateTime from;
  final DateTime to;

  /// The locale's first day of the week, 0 for Sunday.
  final int firstDayOfWeek;

  final DateFormat _dayMonth;
  final DateFormat _month;
  final DateFormat _year;
  final DateFormat _hour;
  final DateFormat _minute;

  _TimeAxis._(
    this.from,
    this.to, {
    required this.firstDayOfWeek,
    required this._dayMonth,
    required this._month,
    required this._year,
    required this._hour,
    required this._minute,
  });

  /// The axis in [context]'s locale; one whose date data isn't loaded falls
  /// back to intl's current one.
  factory _TimeAxis.of(BuildContext context, DateTime from, DateTime to) {
    final formats = context.adminFormats;
    final locale = dateLocaleOf(formats.locale);
    return _TimeAxis._(
      from,
      to,
      // intl counts from Monday.
      firstDayOfWeek:
          (DateFormat(null, locale).dateSymbols.FIRSTDAYOFWEEK + 1) % 7,
      dayMonth: formats.dateFormat(DateFormat.MMMd(locale)),
      month: formats.dateFormat(DateFormat.MMM(locale)),
      year: formats.dateFormat(DateFormat.y(locale)),
      hour: formats.dateFormat(DateFormat.j(locale)),
      minute: formats.dateFormat(DateFormat.jm(locale)),
    );
  }

  /// The day and month of [t]: what a single instant is named by.
  String day(DateTime t) => _dayMonth.format(t);

  /// What a tick of [unit] is named: a time of day, the date at midnight; a
  /// day and month; a month, January by its year; a year.
  String label(DateTime t, _TimeUnit unit) => switch (unit) {
    _TimeUnit.minute when t.hour == 0 && t.minute == 0 => _dayMonth.format(t),
    _TimeUnit.minute => _minute.format(t),
    _TimeUnit.hour when t.hour == 0 => _dayMonth.format(t),
    _TimeUnit.hour => _hour.format(t),
    _TimeUnit.day || _TimeUnit.week => _dayMonth.format(t),
    _TimeUnit.month when t.month == 1 => _year.format(t),
    _TimeUnit.month => _month.format(t),
    _TimeUnit.year => _year.format(t),
  };

  /// The instants from [from] to [to] that start a [step] of [unit] on the
  /// calendar: whole minutes and hours of the day, midnights (every other
  /// day from the 1st, for two), the week's first day, months from January,
  /// years in multiples of [step].
  List<DateTime> ticks(_TimeUnit unit, int step) {
    DateTime at(int y, [int mo = 1, int d = 1, int h = 0, int mi = 0]) =>
        from.isUtc ? DateTime.utc(y, mo, d, h, mi) : DateTime(y, mo, d, h, mi);
    final f = from;
    var t = switch (unit) {
      _TimeUnit.minute => at(
        f.year,
        f.month,
        f.day,
        f.hour,
        f.minute - f.minute % step,
      ),
      _TimeUnit.hour => at(f.year, f.month, f.day, f.hour - f.hour % step),
      _TimeUnit.day => at(f.year, f.month, f.day),
      _TimeUnit.week => at(
        f.year,
        f.month,
        f.day - (f.weekday % 7 - firstDayOfWeek) % 7,
      ),
      _TimeUnit.month => at(f.year, f.month - (f.month - 1) % step),
      _TimeUnit.year => at(f.year - f.year % step),
    };
    DateTime next(DateTime t) {
      final n = switch (unit) {
        _TimeUnit.minute => at(t.year, t.month, t.day, t.hour, t.minute + step),
        _TimeUnit.hour => at(t.year, t.month, t.day, t.hour + step),
        _TimeUnit.day => at(t.year, t.month, t.day + 1),
        _TimeUnit.week => at(t.year, t.month, t.day + 7),
        _TimeUnit.month => at(t.year, t.month + step),
        _TimeUnit.year => at(t.year + step),
      };
      // A local hour a clock change skips can map back onto [t].
      return n.isAfter(t) ? n : t.add(Duration(microseconds: unit.micros));
    }

    return [
      for (; !t.isAfter(to); t = next(t))
        if (!t.isBefore(from) &&
            (unit != _TimeUnit.day || (t.day - 1) % step == 0))
          t,
    ];
  }
}

/// A time axis' tick sizes.
enum _TimeUnit {
  minute(Duration.microsecondsPerMinute),
  hour(Duration.microsecondsPerHour),
  day(Duration.microsecondsPerDay),
  week(Duration.microsecondsPerDay * 7),
  month(Duration.microsecondsPerDay * 30),
  year(Duration.microsecondsPerDay * 365);

  /// About how long one is, for a first guess at how many ticks a span
  /// takes.
  final int micros;

  const _TimeUnit(this.micros);
}

/// The ticks a time axis tries, finest first: a unit and how many of them
/// one tick spans.
const _timeSteps = [
  (_TimeUnit.minute, 1),
  (_TimeUnit.minute, 5),
  (_TimeUnit.minute, 15),
  (_TimeUnit.minute, 30),
  (_TimeUnit.hour, 1),
  (_TimeUnit.hour, 3),
  (_TimeUnit.hour, 6),
  (_TimeUnit.hour, 12),
  (_TimeUnit.day, 1),
  (_TimeUnit.day, 2),
  (_TimeUnit.week, 1),
  (_TimeUnit.month, 1),
  (_TimeUnit.month, 3),
  (_TimeUnit.month, 6),
  (_TimeUnit.year, 1),
  (_TimeUnit.year, 2),
  (_TimeUnit.year, 5),
  (_TimeUnit.year, 10),
  (_TimeUnit.year, 25),
  (_TimeUnit.year, 50),
  (_TimeUnit.year, 100),
];

/// The room a time axis gives each tick at least, so the finest ticks that
/// fit do not crowd the axis.
const _tickSpacing = 64.0;

/// [t] as an x of a time axis.
double _instant(DateTime t) => t.microsecondsSinceEpoch.toDouble();

/// [ticks] in the compact form of [formats], in more digits than its three
/// while two of them read the same: 12K and 12.05K rather than 12K and 12.1K
/// twice.
List<String> _compactTicks(AdminFormats formats, List<double> ticks) {
  var names = ticks.map(formats.compact).toList();
  // Past 15 digits a double's rounding shows.
  for (var digits = 4; digits <= 15; digits++) {
    if (names.toSet().length == names.length) break;
    final format = NumberFormat.compact(locale: formats.locale)
      ..minimumSignificantDigits = digits
      ..minimumSignificantDigitsStrict = false;
    names = ticks.map(format.format).toList();
  }
  return names;
}

/// An axis chart's body: the y grid with its value labels, the x axis'
/// labels, and whatever [painter] draws in the plot. The geometry is worked
/// out here at the laid-out width, so the axis labels are real [Text]
/// (measured, scaled and read like any other text) and the painters only
/// draw marks.
class const _AxisChart({
  required final double height,
  required final double dataMin,
  required final double dataMax,

  /// Fixed ends of the value axis, where given.
  final double? minY,
  final double? maxY,
  required final int yTicks,

  /// Names a tick; null names them all by [_compactTicks].
  required final String Function(double)? formatY,
  required final _XAxis x,
  required final CustomPainter Function(_AxisLayout layout) painter,

  /// What can be read of the chart, and whether pointing at it shows it.
  required final ChartPlaces Function(_AxisLayout layout) places,
  required final bool showReadout,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style.merge(
      context.type.micro.copyWith(color: context.colors.foregroundMuted),
    );
    final direction = Directionality.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final formats = context.adminFormats;
    Size measure(String text) {
      final tp = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: direction,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final size = tp.size;
      tp.dispose();
      return size;
    }

    return SizedBox(
      height: height,
      width: double.infinity,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final layout = _AxisLayout.measure(
            Size(constraints.maxWidth, height),
            scale: _Scale.nice(
              dataMin,
              dataMax,
              yTicks + 1,
              min: minY,
              max: maxY,
            ),
            nameY: (ticks) => switch (formatY) {
              final format? => ticks.map(format).toList(),
              null => _compactTicks(formats, ticks),
            },
            x: x,
            rtl: direction == TextDirection.rtl,
            measure: measure,
          );
          return ChartReadout(
            enabled: showReadout,
            places: places(layout),
            builder: (marks) => Stack(
              // The dot on the last point, and half the lowest value's name
              // where no names are under it, reach over the edge.
              clipBehavior: layout.fits ? Clip.none : Clip.hardEdge,
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: painter(layout),
                    foregroundPainter: marks,
                  ),
                ),
                for (final (text, box) in [
                  ...layout.yLabels,
                  ...layout.xLabels,
                ])
                  // Physical: the boxes are laid out already mirrored.
                  Positioned(
                    left: box.left,
                    top: box.top,
                    // A screen reader hears each point with its values.
                    child: ExcludeSemantics(
                      child: Text(
                        text,
                        style: style,
                        maxLines: 1,
                        softWrap: false,
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Where an axis chart's pieces go at one size: the plot rect inside the axes,
/// the y scale, and the box of every axis label that is shown.
///
/// Right to left the chart is the left-to-right one mirrored, as Carbon's
/// charts are: the first category on the right, the value axis on the right.
/// [plot], [x] and [y] stay in left-to-right terms, and a painter draws
/// through [mirror]; the label boxes are laid out already mirrored.
class _AxisLayout {
  final Rect plot;
  final _Scale scale;

  /// The x values at the plot's left and right edges: category indices, or
  /// instants ([_instant]) on a time axis. Unused when [slots] is set.
  final double xMin;
  final double xMax;

  /// The number of equal slots a bar chart centres its categories in; null
  /// when they sit on points.
  final int? slots;
  final bool rtl;

  /// The chart's width, the axis [mirror] flips about.
  final double width;

  final yLabels = <(String, Rect)>[];
  final xLabels = <(String, Rect)>[];

  _AxisLayout._(
    this.plot,
    this.scale, {
    this.xMin = 0,
    this.xMax = 0,
    this.slots,
    required this.rtl,
    required this.width,
  });

  factory _AxisLayout.measure(
    Size size, {
    required _Scale scale,
    required List<String> Function(List<double> ticks) nameY,
    required _XAxis x,
    required bool rtl,
    required Size Function(String) measure,
  }) {
    const gap = AdminSpacing.md;
    final ys = scale.gridLines.toList();
    final yNames = nameY(ys);
    final ySizes = yNames.map(measure).toList();
    final yWidth = ySizes.fold(0.0, (w, s) => math.max(w, s.width));
    final names = switch (x) {
      _Categories(:final labels, :final count) => labels.take(count).toList(),
      _TimeAxis() => const <String>[],
    };
    final hasXLabels = x is _TimeAxis || names.isNotEmpty;
    final xHeight = hasXLabels ? measure('Ag').height : 0.0;

    // A line puts its first and last points on the plot's edges, so the plot
    // is inset by half those labels' widths: each stays centred under its
    // point without leaving the chart.
    var left = yWidth + gap;
    var right = size.width;
    if (x case _Categories(:final count, points: true)
        when count > 1 && names.isNotEmpty) {
      left = math.max(left, measure(names.first).width / 2);
      if (names.length == count) right -= measure(names.last).width / 2;
    }
    // The top value label is centred on the plot's top edge.
    final top = math.max(4.0, ySizes.isEmpty ? 0.0 : ySizes.first.height / 2);
    final bottom = size.height - (hasXLabels ? xHeight + gap : 0);
    _AxisLayout frameAt(double plotRight) {
      final plot = Rect.fromLTRB(
        left,
        top,
        math.max(left, plotRight),
        math.max(top, bottom),
      );
      return switch (x) {
        _Categories(:final count, points: true) => _AxisLayout._(
          plot,
          scale,
          xMax: count - 1.0,
          rtl: rtl,
          width: size.width,
        ),
        _Categories(:final count) => _AxisLayout._(
          plot,
          scale,
          slots: count,
          rtl: rtl,
          width: size.width,
        ),
        _TimeAxis(:final from, :final to) => _AxisLayout._(
          plot,
          scale,
          xMin: _instant(from),
          xMax: _instant(to),
          rtl: rtl,
          width: size.width,
        ),
      };
    }

    // Each x label is centred under its point; [box] keeps it inside the
    // chart.
    Rect centred(_AxisLayout frame, double at, Size s) => Rect.fromLTWH(
      frame.x(at) - s.width / 2,
      frame.plot.bottom + gap,
      s.width,
      s.height,
    );
    Rect box(Rect r) => r.translate(
      r.left.clamp(0.0, math.max(0.0, size.width - r.width)) - r.left,
      0,
    );

    bool clear(List<Rect> boxes) {
      for (var i = 1; i < boxes.length; i++) {
        if (boxes[i].left < boxes[i - 1].right + gap) return false;
      }
      return true;
    }

    var frame = frameAt(right);
    final xLabels = <(String, Rect)>[];
    switch (x) {
      case _Categories():
        // Every k-th named category, counted back from the last, for the
        // smallest k whose labels clear each other: a dense axis thins out
        // evenly instead of overprinting.
        final named = [
          for (var i = 0; i < names.length; i++)
            if (names[i].isNotEmpty) i,
        ];
        final boxes = {
          for (final i in named)
            i: box(centred(frame, i.toDouble(), measure(names[i]))),
        };
        for (var k = 1; k <= named.length; k++) {
          final shown = [
            for (var j = named.length - 1; j >= 0; j -= k) named[j],
          ].reversed.toList();
          if (!clear([for (final i in shown) boxes[i]!])) continue;
          for (final i in shown) {
            xLabels.add((names[i], boxes[i]!));
          }
          break;
        }
      case _TimeAxis(:final from, :final to) when !to.isAfter(from):
        final text = x.day(from);
        xLabels.add((text, box(centred(frame, _instant(from), measure(text)))));
      case _TimeAxis(:final from, :final to):
        // The finest calendar ticks whose labels clear each other, at no
        // more than one per [_tickSpacing], each label centred on its tick.
        final span = to.difference(from).inMicroseconds;
        List<(String, Rect)> pick() {
          final most = math.max(2, frame.plot.width ~/ _tickSpacing);
          for (final (unit, step) in _timeSteps) {
            if (span / (unit.micros * step) > 2 * most) continue;
            final ticks = x.ticks(unit, step);
            if (ticks.isEmpty || ticks.length > most) continue;
            final labels = [
              for (final t in ticks)
                (
                  x.label(t, unit),
                  centred(frame, _instant(t), measure(x.label(t, unit))),
                ),
            ];
            if (clear([for (final (_, r) in labels) box(r)])) return labels;
          }
          return const [];
        }

        var ticks = pick();
        // Rather than shift the last label off its tick, the plot draws in
        // by as much as it would leave the chart.
        final over = ticks.isEmpty ? 0.0 : ticks.last.$2.right - size.width;
        if (over > 0) {
          frame = frameAt(frame.plot.right - over);
          ticks = pick();
        }
        xLabels.addAll([for (final (text, r) in ticks) (text, box(r))]);
    }
    frame.xLabels.addAll(xLabels);

    final plot = frame.plot;
    for (final (i, v) in ys.indexed) {
      final s = ySizes[i];
      frame.yLabels.add((
        yNames[i],
        Rect.fromLTWH(
          plot.left - gap - s.width,
          frame.y(v) - s.height / 2,
          s.width,
          s.height,
        ),
      ));
    }

    if (rtl) {
      for (final list in [frame.yLabels, frame.xLabels]) {
        for (var i = 0; i < list.length; i++) {
          list[i] = (list[i].$1, frame.mirrored(list[i].$2));
        }
      }
    }
    return frame;
  }

  /// Flips [canvas] about the chart's middle when it runs right to left, so
  /// marks placed by [plot], [x] and [y] land mirrored. Call it first in
  /// `paint`; the canvas is restored after.
  void mirror(Canvas canvas) {
    if (!rtl) return;
    canvas
      ..translate(width, 0)
      ..scale(-1, 1);
  }

  /// Whether there is a plot and no name is wider than the chart. Past a pixel:
  /// a name set against the edge can be off it by a double's rounding.
  bool get fits =>
      !plot.isEmpty &&
      [
        ...yLabels,
        ...xLabels,
      ].every((l) => l.$2.left > -1 && l.$2.right < width + 1);

  /// The x of [at]: a category's centre, or an instant on a time axis.
  double x(double at) {
    if (slots case final n?) return plot.left + plot.width / n * (at + 0.5);
    if (xMax <= xMin) return plot.left + plot.width / 2;
    return plot.left + plot.width * (at - xMin) / (xMax - xMin);
  }

  /// [rect] where [mirror] draws it.
  Rect mirrored(Rect rect) => rtl
      ? Rect.fromLTRB(
          width - rect.right,
          rect.top,
          width - rect.left,
          rect.bottom,
        )
      : rect;

  double y(double v) =>
      plot.bottom - (v - scale.min) / (scale.max - scale.min) * plot.height;

  /// What the marks are placed by — equal between two layouts means the same
  /// picture for the same data.
  Object get geometry =>
      (plot, scale.min, scale.max, scale.step, xMin, xMax, slots, rtl, width);

  void paintGrid(Canvas canvas, Color color) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    for (final v in scale.gridLines) {
      final gy = y(v);
      canvas.drawLine(Offset(plot.left, gy), Offset(plot.right, gy), paint);
    }
  }
}

class _LineChartPainter({
  required final _AxisLayout layout,
  required final List<ChartSeries> series,
  required final List<ChartTimeSeries> timeSeries,
  required final List<Color> colors,
  required final bool area,
  required final bool curved,
  required final bool showDots,
  required final Color grid,
  required final Color dotFill,
}) extends CustomPainter {
  static const _dotRadius = 3.0;
  static const _stroke = 2.0;

  /// Each series' points in the axis' terms, left to right: (category index
  /// or instant, value).
  Iterable<List<(double, double)>> get _lines sync* {
    for (final s in series) {
      yield [for (final (i, v) in s.values.indexed) (i.toDouble(), v)];
    }
    for (final s in timeSeries) {
      final points = [...s.points]..sort((a, b) => a.$1.compareTo(b.$1));
      yield [for (final (t, v) in points) (_instant(t), v)];
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    layout.mirror(canvas);
    layout.paintGrid(canvas, grid);
    final plot = layout.plot;
    // A fixed value range can leave points outside it: their marks are cut
    // at the plot's edge, which a dot's ring may cross.
    canvas.clipRect(plot.inflate(_dotRadius + _stroke / 2));
    // The fill closes on the zero line (or the plot edge nearest it), so a dip
    // below zero shades up to it rather than down to the axis floor.
    final base = layout.y(0).clamp(plot.top, plot.bottom);

    final runs = [
      for (final (s, line) in _lines.indexed)
        for (final run in lineRuns([
          for (final (x, v) in line)
            v.isFinite ? Offset(layout.x(x), layout.y(v)) : null,
        ]))
          (s, run),
    ];
    for (final (s, points) in runs) {
      final path = curved ? _monotone(points) : _polyline(points);

      if (area) {
        final fill = Path.from(path)
          ..lineTo(points.last.dx, base)
          ..lineTo(points.first.dx, base)
          ..close();
        canvas.drawPath(
          fill,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                // token-literal: the area under a line, fading out
                colors[s].withValues(alpha: 0.22),
                colors[s].withValues(alpha: 0.0),
              ],
            ).createShader(plot),
        );
      }

      canvas.drawPath(
        path,
        Paint()
          ..color = colors[s]
          ..style = PaintingStyle.stroke
          ..strokeWidth = _stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
      );

      if (showDots || points.length == 1) {
        for (final p in points) {
          canvas.drawCircle(p, _dotRadius, Paint()..color = dotFill);
          canvas.drawCircle(
            p,
            _dotRadius,
            Paint()
              ..color = colors[s]
              ..style = PaintingStyle.stroke
              ..strokeWidth = _stroke,
          );
        }
      }
    }
  }

  Path _polyline(List<Offset> pts) {
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final p in pts.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    return path;
  }

  /// A monotone cubic through [p], which runs left to right (Fritsch and
  /// Carlson, 1980): each segment's tangents are shortened until the curve
  /// between two points stays between their values, and a point where the
  /// line turns gets a flat tangent, so it is the peak or the dip.
  Path _monotone(List<Offset> p) {
    final n = p.length;
    if (n < 3) return _polyline(p);
    // The secants' slopes, and the tangents: their mean, flat at a turn.
    final d = [
      for (var k = 0; k < n - 1; k++)
        p[k + 1].dx > p[k].dx
            ? (p[k + 1].dy - p[k].dy) / (p[k + 1].dx - p[k].dx)
            : 0.0,
    ];
    final m = [
      d.first,
      for (var k = 1; k < n - 1; k++)
        d[k - 1] * d[k] <= 0 ? 0.0 : (d[k - 1] + d[k]) / 2,
      d.last,
    ];
    for (var k = 0; k < n - 1; k++) {
      if (d[k] == 0) {
        m[k] = 0;
        m[k + 1] = 0;
        continue;
      }
      final a = m[k] / d[k], b = m[k + 1] / d[k];
      final r = a * a + b * b;
      if (r > 9) {
        final t = 3 / math.sqrt(r);
        m[k] = t * a * d[k];
        m[k + 1] = t * b * d[k];
      }
    }
    final path = Path()..moveTo(p.first.dx, p.first.dy);
    for (var k = 0; k < n - 1; k++) {
      final h = (p[k + 1].dx - p[k].dx) / 3;
      path.cubicTo(
        p[k].dx + h,
        p[k].dy + m[k] * h,
        p[k + 1].dx - h,
        p[k + 1].dy - m[k + 1] * h,
        p[k + 1].dx,
        p[k + 1].dy,
      );
    }
    return path;
  }

  @override
  bool shouldRepaint(_LineChartPainter old) =>
      old.layout.geometry != layout.geometry ||
      old.series != series ||
      old.timeSeries != timeSeries ||
      !listEquals(old.colors, colors) ||
      old.area != area ||
      old.curved != curved ||
      old.showDots != showDots ||
      old.grid != grid ||
      old.dotFill != dotFill;
}

class _BarChartPainter({
  required final _AxisLayout layout,
  required final List<ChartSeries> series,
  required final List<Color> colors,
  required final bool stacked,
  required final Color grid,

  /// The corner a bar's far end is rounded to, at most half its width (and
  /// no more than its length): the theme's small radius, so square in a
  /// square theme.
  required final double radius,
}) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    layout.mirror(canvas);
    layout.paintGrid(canvas, grid);
    final plot = layout.plot;
    final count = layout.slots!;
    final slot = plot.width / count;

    // A bar from value [from] to [to], its far end from zero rounded when
    // [cap].
    void bar(
      double left,
      double width,
      double from,
      double to,
      Color color, {
      required bool cap,
    }) {
      final up = to > from;
      final rect = Rect.fromLTRB(
        left,
        layout.y(math.max(from, to)),
        left + width,
        layout.y(math.min(from, to)),
      );
      final end = cap
          ? Radius.circular(math.min(radius, math.min(width / 2, rect.height)))
          : Radius.zero;
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          rect,
          topLeft: up ? end : Radius.zero,
          topRight: up ? end : Radius.zero,
          bottomLeft: up ? Radius.zero : end,
          bottomRight: up ? Radius.zero : end,
        ),
        Paint()..color = color,
      );
    }

    for (var i = 0; i < count; i++) {
      final slotLeft = plot.left + slot * i;
      if (stacked) {
        final barW = slot * 0.6;
        final left = slotLeft + (slot - barW) / 2;
        // Only the outermost segment on each side of zero is rounded: the
        // last series with a value there, which need not be the last series.
        int? outerUp, outerDown;
        for (var s = 0; s < series.length; s++) {
          final v = _valueAt(series[s], i);
          if (v > 0) outerUp = s;
          if (v < 0) outerDown = s;
        }
        var up = 0.0, down = 0.0;
        for (var s = 0; s < series.length; s++) {
          final v = _valueAt(series[s], i);
          if (v > 0) {
            bar(left, barW, up, up + v, colors[s], cap: s == outerUp);
            up += v;
          } else if (v < 0) {
            bar(left, barW, down, down + v, colors[s], cap: s == outerDown);
            down += v;
          }
        }
      } else {
        final groupW = slot * 0.7;
        final barW = groupW / series.length;
        for (var s = 0; s < series.length; s++) {
          final v = _valueAt(series[s], i);
          if (!(v > 0 || v < 0)) continue;
          final left = slotLeft + (slot - groupW) / 2 + barW * s;
          bar(left, barW * 0.86, 0, v, colors[s], cap: true);
        }
      }
    }
  }

  @override
  bool shouldRepaint(_BarChartPainter old) =>
      old.layout.geometry != layout.geometry ||
      old.series != series ||
      !listEquals(old.colors, colors) ||
      old.stacked != stacked ||
      old.grid != grid ||
      old.radius != radius;
}

/// What an axis chart says along its x axis.
abstract class _Readings {
  int get length;

  /// Told without counting the instants of a chart over time, which sorts
  /// them.
  bool get isEmpty;

  /// The x of a place in the axis' terms, growing from one to the next.
  double x(int place);
  String? title(int place);

  /// The values there, each with the index of its series.
  List<(int, double)> values(int place);
}

/// A chart of categories: one place each, with a value of every series. One
/// that has none there says so.
class _CategoryReadings(
  final List<ChartSeries> series,
  final List<String> labels,
) extends _Readings {
  @override
  int get length => series.first.values.length;

  @override
  bool get isEmpty => length == 0;

  @override
  double x(int place) => place.toDouble();

  @override
  String? title(int place) => place < labels.length ? labels[place] : null;

  @override
  List<(int, double)> values(int place) => [
    for (final (i, s) in series.indexed)
      (i, place < s.values.length ? s.values[place] : double.nan),
  ];
}

/// A chart over time: one place for each instant of any series, with the
/// readings taken at it.
class _InstantReadings(
  final List<ChartTimeSeries> series, {
  required final String Function(DateTime)? name,
  required final AdminFormats formats,
}) extends _Readings {
  late final List<(DateTime, List<(int, double)>)> _instants = () {
    final at = <int, (DateTime, List<(int, double)>)>{};
    for (final (i, s) in series.indexed) {
      for (final (t, v) in s.points) {
        (at[t.microsecondsSinceEpoch] ??= (t, [])).$2.add((i, v));
      }
    }
    return at.values.toList()..sort((a, b) => a.$1.compareTo(b.$1));
  }();

  /// Whether [t] is as early as its day gets. Not whether it is midnight: a
  /// clock that goes forward at midnight starts that day at one.
  static bool _startsDay(DateTime t) =>
      t ==
      (t.isUtc
          ? DateTime.utc(t.year, t.month, t.day)
          : DateTime(t.year, t.month, t.day));

  /// A date with its weekday, and as much of the time of day as tells the
  /// readings apart, to the second: none for one reading as each day starts.
  late final String Function(DateTime) _name =
      name ??
      () {
        final locale = dateLocaleOf(formats.locale);
        final date = DateFormat.yMMMEd(locale);
        final minutes = {
          for (final (t, _) in _instants)
            t.microsecondsSinceEpoch ~/ Duration.microsecondsPerMinute,
        };
        if (minutes.length < _instants.length) {
          date.add_jms();
        } else if (!_instants.every((i) => _startsDay(i.$1))) {
          date.add_jm();
        }
        return formats.dateFormat(date).format;
      }();

  @override
  int get length => _instants.length;

  @override
  bool get isEmpty => series.every((s) => s.points.isEmpty);

  @override
  double x(int place) => _instant(_instants[place].$1);

  @override
  String title(int place) => _name(_instants[place].$1);

  @override
  List<(int, double)> values(int place) => _instants[place].$2;
}

/// Writes a value exactly, where [AdminFormats.compact] is for an axis: up to
/// three decimals, more for one so small that they would not show it, and more
/// than the ticks [step] apart need. [reach] is the chart's largest value: one
/// that is nothing beside it is the rounding a sum of zero left, and is
/// written as zero.
String Function(double) _exact(
  AdminFormats formats, {
  required double reach,
  double step = 1,
}) => (value) {
  final size = value.abs();
  if (size < math.max(reach, 1e-3) * 1e-12) return formats.decimal(0);
  int power(double of) => (math.log(of) / math.ln10).floor();
  final decimals = math.max(1 - power(step), size < 1 ? 2 - power(size) : 3);
  return formats.decimal(value, maxFractionDigits: decimals.clamp(3, 15));
};

/// [value] as [format] writes it where a chart is read, a dash where there is
/// none. A zero is given without the sign a negated one has.
String _written(double value, String Function(double) format) =>
    value.isFinite ? format(value == 0 ? 0 : value) : '—';

/// The categories or the instants of an axis chart, each a column of the plot.
class _AxisPlaces(
  final _AxisLayout layout,
  final _Readings readings, {
  required final List<String> names,
  required final List<Color> colors,
  required final String Function(double) format,

  /// The fill of the ring around a dot on a line, and the rule through it;
  /// null on bars.
  final Color? surface,
  final Color? rule,

  /// The wash over a category's bars; null on lines.
  final Color? band,
}) extends ChartPlaces {
  /// How far before the plot a pointer still reads its first point.
  static const _slack = AdminSpacing.md;

  /// A marked point's dot, and the ring that keeps it off the line.
  static const _dot = 3.5;
  static const _ring = 1.5;

  @override
  int get length => readings.length;

  @override
  bool get isEmpty => readings.isEmpty;

  double _x(int place) => layout.x(readings.x(place));

  /// The column of [place] as the plot has it, before it is mirrored: from
  /// halfway to the place before it to halfway to the next.
  Rect _column(int place) {
    final plot = layout.plot;
    if (layout.slots case final n?) {
      final slot = plot.width / n;
      return Rect.fromLTWH(
        plot.left + slot * place,
        plot.top,
        slot,
        plot.height,
      );
    }
    return Rect.fromLTRB(
      place == 0 ? plot.left : (_x(place - 1) + _x(place)) / 2,
      plot.top,
      place == length - 1 ? plot.right : (_x(place) + _x(place + 1)) / 2,
      plot.bottom,
    );
  }

  @override
  int? at(Offset position, Size size) {
    final plot = layout.plot;
    final x = layout.rtl ? layout.width - position.dx : position.dx;
    // Before the plot are the names of the values; under it, those of its
    // places.
    if (length == 0 || position.dy <= plot.bottom && x < plot.left - _slack) {
      return null;
    }
    // The first place at or past the pointer, and the one before it.
    var low = 0, high = length - 1;
    while (low < high) {
      final middle = (low + high) ~/ 2;
      _x(middle) < x ? low = middle + 1 : high = middle;
    }
    return low > 0 && x - _x(low - 1) < _x(low) - x ? low - 1 : low;
  }

  @override
  Rect boxOf(int place, Size size) => layout.mirrored(_column(place));

  @override
  Rect anchorOf(int place, Size size) {
    if (layout.slots != null) return boxOf(place, size);
    final x = _x(place);
    const reach = _dot + _ring;
    return layout.mirrored(
      Rect.fromLTRB(x - reach, layout.plot.top, x + reach, layout.plot.bottom),
    );
  }

  @override
  (PopoverSide, PopoverAlign) sideOf(int place) =>
      (PopoverSide.end, PopoverAlign.start);

  @override
  ChartReading read(int place) => ChartReading(title: readings.title(place), [
    for (final (i, value) in readings.values(place))
      ChartFigure(
        _written(value, format),
        // The only series is what the chart is about, and its name shows
        // nowhere on it.
        name: names.length > 1 ? names[i] : null,
        color: names.length > 1 ? colors[i] : null,
      ),
  ]);

  @override
  void mark(Canvas canvas, Size size, int place) {
    layout.mirror(canvas);
    final plot = layout.plot;
    if (band case final band?) {
      canvas.drawRect(_column(place), Paint()..color = band);
      return;
    }
    final x = _x(place);
    canvas
      ..drawLine(
        Offset(x, plot.top),
        Offset(x, plot.bottom),
        Paint()
          ..color = rule!
          ..strokeWidth = 1,
      )
      ..clipRect(plot.inflate(_dot + _ring));
    for (final (i, value) in readings.values(place)) {
      if (!value.isFinite) continue;
      final point = Offset(x, layout.y(value));
      canvas
        ..drawCircle(point, _dot + _ring, Paint()..color = surface!)
        ..drawCircle(point, _dot, Paint()..color = colors[i]);
    }
  }
}

/// The slices of a donut, clockwise from its top.
class _DonutPlaces(
  final List<ChartSlice> slices, {
  required final List<Color> colors,
  required final double thickness,
  required final AdminFormats formats,
  required final String Function(double) format,
  required final TextDirection textDirection,
}) extends ChartPlaces {
  /// How far off the ring a pointer still reads it, and how much thicker a
  /// marked slice is: inward, where no focus ring or edge of a card is.
  static const _reach = 4.0;

  late final double _total = slices.fold(
    0,
    (sum, s) => s.value.isFinite ? sum + s.value : sum,
  );

  /// The share of the ring [place] takes: none for a slice it leaves out.
  double _share(int place) {
    final value = slices[place].value;
    return _total > 0 && value.isFinite && value > 0 ? value / _total : 0;
  }

  /// Where the arc of [place] starts and how far it goes, in turns from the
  /// top of the ring.
  (double, double) _arc(int place) {
    var start = 0.0;
    for (var i = 0; i < place; i++) {
      start += _share(i);
    }
    return (start, _share(place));
  }

  double _radius(Size size) => (size.shortestSide - thickness) / 2;

  @override
  int get length => slices.length;

  @override
  bool get round => true;

  @override
  int? at(Offset position, Size size) {
    final from = position - size.center(Offset.zero);
    if ((from.distance - _radius(size)).abs() > thickness / 2 + _reach) {
      return null;
    }
    final turn = (from.direction / (2 * math.pi) + 0.25) % 1;
    for (var i = 0; i < length; i++) {
      final (start, share) = _arc(i);
      if (turn >= start && turn < start + share) return i;
    }
    return null;
  }

  @override
  Rect boxOf(int place, Size size) {
    final (start, share) = _arc(place);
    final radius = _radius(size);
    // One left out of the ring, where it would be on it.
    if (share == 0) {
      return Rect.fromCircle(
        center: size.center(Offset.fromDirection(_middle(place), radius)),
        radius: thickness / 2,
      );
    }
    final ring = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: radius,
    );
    final arc = Path()
      ..addArc(ring, (start - 0.25) * 2 * math.pi, share * 2 * math.pi);
    return arc.getBounds().inflate(thickness / 2);
  }

  /// The middle of the slice, as an angle from the right of the ring.
  double _middle(int place) {
    final (start, share) = _arc(place);
    return (start + share / 2 - 0.25) * 2 * math.pi;
  }

  @override
  Rect anchorOf(int place, Size size) =>
      size.center(Offset.fromDirection(_middle(place), size.shortestSide / 2)) &
      Size.zero;

  /// Outward from the middle of the slice, away from the ring on both axes.
  @override
  (PopoverSide, PopoverAlign) sideOf(int place) {
    final Offset(:dx, :dy) = Offset.fromDirection(_middle(place));
    // The ring runs clockwise in either reading direction.
    final toEnd = (dx > 0) == (textDirection == TextDirection.ltr);
    final vertical = dy.abs() > dx.abs();
    return (
      switch ((vertical, vertical ? dy > 0 : toEnd)) {
        (true, false) => PopoverSide.top,
        (true, true) => PopoverSide.bottom,
        (false, false) => PopoverSide.start,
        (false, true) => PopoverSide.end,
      },
      switch (vertical ? dx : dy) {
        // Straight off the ring, near enough to stand clear of it.
        > -0.25 && < 0.25 => PopoverAlign.center,
        _ =>
          (vertical ? toEnd : dy > 0) ? PopoverAlign.start : PopoverAlign.end,
      },
    );
  }

  @override
  ChartReading read(int place) {
    final ChartSlice(:label, :value) = slices[place];
    final share = _share(place);
    return ChartReading([
      ChartFigure(
        _written(value, format),
        name: label,
        color: colors[place],
        share: share == 0
            ? null
            // A share just under a tenth rounds to one.
            : formats.percent(
                share,
                decimals: (share * 1000).round() < 100 ? 1 : 0,
              ),
      ),
    ]);
  }

  @override
  void mark(Canvas canvas, Size size, int place) {
    final (start, share) = _arc(place);
    final sweep = share * 2 * math.pi - _DonutPainter.gapOf(slices);
    if (sweep <= 0) return;
    canvas.drawArc(
      Rect.fromCircle(
        center: size.center(Offset.zero),
        radius: _radius(size) - _reach / 2,
      ),
      _middle(place) - sweep / 2,
      sweep,
      false,
      Paint()
        ..color = colors[place]
        ..style = PaintingStyle.stroke
        ..strokeWidth = thickness + _reach,
    );
  }
}

class _DonutPainter({
  required final List<ChartSlice> slices,
  required final List<Color> colors,
  required final double thickness,
  required final Color track,
}) extends CustomPainter {
  /// The angle between two slices.
  static double gapOf(List<ChartSlice> slices) => slices.length > 1 ? 0.02 : 0;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final r = (math.min(size.width, size.height) - thickness) / 2;
    final center = rect.center;
    final arc = Rect.fromCircle(center: center, radius: r);

    canvas.drawCircle(
      center,
      r,
      Paint()
        ..color = track
        ..style = PaintingStyle.stroke
        ..strokeWidth = thickness,
    );

    var total = 0.0;
    for (final s in slices) {
      if (s.value.isFinite) total += s.value;
    }
    if (total <= 0) return;

    final gap = gapOf(slices);
    var start = -math.pi / 2;
    for (var i = 0; i < slices.length; i++) {
      if (!slices[i].value.isFinite) continue;
      final sweep = slices[i].value / total * (math.pi * 2);
      if (sweep <= 0) continue;
      // Slices thinner than the gap would otherwise render as a backwards arc.
      final drawSweep = sweep - gap;
      if (drawSweep > 0) {
        canvas.drawArc(
          arc,
          start + gap / 2,
          drawSweep,
          false,
          Paint()
            ..color = colors[i]
            ..style = PaintingStyle.stroke
            ..strokeWidth = thickness
            ..strokeCap = StrokeCap.butt,
        );
      }
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) =>
      old.slices != slices ||
      old.colors != colors ||
      old.thickness != thickness;
}

class _ProgressRingPainter({
  required final double value,
  required final Color color,
  required final Color track,
  required final double thickness,
}) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final r = (math.min(size.width, size.height) - thickness) / 2;
    final center = (Offset.zero & size).center;
    final arc = Rect.fromCircle(center: center, radius: r);

    canvas.drawCircle(
      center,
      r,
      Paint()
        ..color = track
        ..style = PaintingStyle.stroke
        ..strokeWidth = thickness,
    );
    canvas.drawArc(
      arc,
      -math.pi / 2,
      value * math.pi * 2,
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = thickness
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_ProgressRingPainter old) =>
      old.value != value || old.color != color || old.thickness != thickness;
}
