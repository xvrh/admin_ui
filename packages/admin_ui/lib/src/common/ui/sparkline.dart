import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/tokens.dart';

/// A compact inline line chart — no axes, no labels, no interaction. Drop it
/// into a table cell, or into a [StatCard] as its [StatCard.trend], to show a
/// trend at a glance.
/// Drawn in the first chart colour unless given a [color], so it matches the
/// charts beside it. Pass the same [width] everywhere to keep a column aligned.
/// Right to left it runs from the right, like the charts.
class const Sparkline(
  /// One that is not finite, such as the average of a day with no order
  /// (`0 / 0`), is no value: the line breaks there. A lone value between two
  /// such breaks is a dot.
  final List<double> values, {
  super.key,
  final Color? color,
  final bool area = true,

  /// Marks the last value there is.
  final bool showDot = true,
  final double strokeWidth = 1.5,
  final double height = 24,

  /// Fixed width, or null to fill the parent's width — handy in a stat card or a
  /// flexible table cell.
  final double? width = 88,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final painter = _SparklinePainter(
      values: values,
      color: color ?? context.colors.chart.first,
      area: area,
      showDot: showDot,
      strokeWidth: strokeWidth,
      textDirection: Directionality.of(context),
    );
    return SizedBox(
      width: width ?? double.infinity,
      height: height,
      child: CustomPaint(painter: painter),
    );
  }
}

class _SparklinePainter({
  required final List<double> values,
  required final Color color,
  required final bool area,
  required final bool showDot,
  required final double strokeWidth,
  required final TextDirection textDirection,
}) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final known = values.where((v) => v.isFinite);
    if (known.isEmpty) return;
    _mirror(canvas, size, textDirection);
    final dotR = showDot ? 2.5 : 0.0;
    final pad = strokeWidth + dotR;
    final w = size.width - pad * 2;
    final h = size.height - pad * 2;
    if (w <= 0 || h <= 0) return;

    final lo = known.reduce(math.min);
    final span = known.reduce(math.max) - lo;

    double x(int i) =>
        pad + (values.length == 1 ? w / 2 : w * i / (values.length - 1));
    double y(double v) => pad + (span == 0 ? h / 2 : h * (1 - (v - lo) / span));

    final runs = lineRuns([
      for (final (i, v) in values.indexed)
        v.isFinite ? Offset(x(i), y(v)) : null,
    ]);
    for (final points in runs) {
      if (points.length == 1) {
        // No line reaches it: a dot, small enough for [pad], unless the end
        // dot marks it.
        if (!showDot || points != runs.last) {
          canvas.drawCircle(points.single, strokeWidth, Paint()..color = color);
        }
        continue;
      }
      final line = Path()..moveTo(points.first.dx, points.first.dy);
      for (final p in points.skip(1)) {
        line.lineTo(p.dx, p.dy);
      }

      if (area) {
        final fill = Path.from(line)
          ..lineTo(points.last.dx, size.height)
          ..lineTo(points.first.dx, size.height)
          ..close();
        canvas.drawPath(
          fill,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                // token-literal: the area under the line, fading out
                color.withValues(alpha: 0.20),
                color.withValues(alpha: 0.0),
              ],
            ).createShader(Offset.zero & size),
        );
      }

      canvas.drawPath(
        line,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
      );
    }

    if (showDot) {
      canvas.drawCircle(runs.last.last, dotR, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_SparklinePainter old) =>
      old.values != values ||
      old.color != color ||
      old.area != area ||
      old.showDot != showDot ||
      old.strokeWidth != strokeWidth ||
      old.textDirection != textDirection;
}

/// The runs of [points] a line joins, broken at each null: a value the
/// series does not have.
@internal
List<List<Offset>> lineRuns(Iterable<Offset?> points) {
  final runs = <List<Offset>>[];
  Offset? before;
  for (final p in points) {
    if (p != null) {
      if (before == null) runs.add([]);
      runs.last.add(p);
    }
    before = p;
  }
  return runs;
}

/// Flips [canvas] about the middle of [size] right to left, so a series
/// drawn from the left starts at the right.
void _mirror(Canvas canvas, Size size, TextDirection direction) {
  if (direction == TextDirection.ltr) return;
  canvas
    ..translate(size.width, 0)
    ..scale(-1, 1);
}

/// A compact inline bar chart — the bar-shaped sibling of [Sparkline], for
/// counts/volume where discrete bars read better than a line, in the same
/// default colour, and mirrored right to left the same way. [highlightLast]
/// draws the final bar in full colour and the rest muted, to spotlight "now":
/// the colour washed toward the surface, but held at 2:1 against it so no bar
/// fades into the page.
class const BarSparkline(
  /// One that is not finite, such as the average of a day with no order
  /// (`0 / 0`), is no value: its place is left empty.
  final List<double> values, {
  super.key,
  final Color? color,

  /// Draws the final bar in full colour and the rest muted. With no value for
  /// the last place, no bar is highlighted: an older one is not "now".
  final bool highlightLast = false,
  final double height = 24,
  final double? width = 88,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final base = color ?? colors.chart.first;
    final painter = _BarSparklinePainter(
      values: values,
      color: base,
      mutedColor: highlightLast
          ? colors.readableOn(
              Color.lerp(base, colors.surface, 0.55)!,
              minContrast: _mutedContrast,
            )
          : base,
      radius: context.radii.radiusSmall,
      textDirection: Directionality.of(context),
    );
    return SizedBox(
      width: width ?? double.infinity,
      height: height,
      child: CustomPaint(painter: painter),
    );
  }
}

const _mutedContrast = 2.0;

class _BarSparklinePainter({
  required final List<double> values,
  required final Color color,

  /// Every bar but the last.
  required final Color mutedColor,

  /// The theme's small radius, which rounds a bar's top up to a quarter of
  /// its width: square in a square theme, never a pill at this size.
  required final double radius,
  required final TextDirection textDirection,
}) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    _mirror(canvas, size, textDirection);
    var hi = 0.0;
    for (final v in values) {
      if (v.isFinite && v > hi) hi = v;
    }
    if (hi == 0) hi = 1;

    final n = values.length;
    final slot = size.width / n;
    final barW = (slot * 0.62).clamp(1.0, slot);
    final corner = Radius.circular(math.min(radius, barW / 4));

    for (var i = 0; i < n; i++) {
      if (!values[i].isFinite) continue;
      final barH = (values[i] / hi) * size.height;
      final left = slot * i + (slot - barW) / 2;
      final rect = Rect.fromLTWH(left, size.height - barH, barW, barH);
      canvas.drawRRect(
        RRect.fromRectAndCorners(rect, topLeft: corner, topRight: corner),
        Paint()..color = i == n - 1 ? color : mutedColor,
      );
    }
  }

  @override
  bool shouldRepaint(_BarSparklinePainter old) =>
      old.values != values ||
      old.color != color ||
      old.mutedColor != mutedColor ||
      old.radius != radius ||
      old.textDirection != textDirection;
}
