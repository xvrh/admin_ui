/// @docImport 'sparkline.dart';
library;

import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/admin_ui_localizations.dart';
import '../../l10n/sections/display_messages.dart';
import '../../theme/spacing.dart';
import '../../theme/tokens.dart';
import '../text_metrics.dart';
import 'panel.dart';
import 'severity.dart';
import 'skeleton.dart';
import 'status_pill.dart';
import 'tag.dart';
import 'tappable.dart';

enum TrendDirection { up, down, flat }

/// One line of a [StatCard]'s [StatCard.breakdown]: a marker, the [count] in
/// bold and what it counts, such as "2 urgent" under 7 open alerts.
class const StatCount(
  final String count,

  /// What [count] counts, after it.
  final String label, {

  /// The marker's colour, and the line's when [tinted]; muted without.
  final Color? color,

  /// A ring rather than a dot: what is under way rather than waiting.
  final bool ring = false,

  /// An icon in place of the dot.
  final IconData? icon,

  /// The line is written in [color] too, shaded to read on the card.
  final bool tinted = false,
});

/// A group of a [StatCard]'s [StatCard.breakdown]: a line per count, and a
/// [tag] naming what they count, such as the priority of the alerts they
/// split.
class const StatGroup(
  final List<StatCount> counts, {

  /// At the group's end, beside its lines and centred on them while they
  /// fit, and otherwise under them. Assistive technology reads it before
  /// the counts.
  final Tag? tag,
});

/// A change indicator on a [StatCard] — the delta label plus its direction.
///
/// [goodWhenUp] carries the semantics: revenue rising is good (green), bounce
/// rate rising is bad (red). Direction sets the arrow; the pairing of direction
/// and [goodWhenUp] sets the colour.
class const StatDelta(
  final String label, {
  final TrendDirection direction = TrendDirection.up,
  final bool goodWhenUp = true,
});

/// A dashboard KPI tile: a muted [label], a large [value], an optional trend
/// [delta] and a [caption] beneath, and a small [trend] chart. Fills its slot
/// — lay several out with [StatGrid]. Pass [onTap] to make the whole tile a
/// drill-in target: a focusable button, activated with Enter or Space.
///
/// The [trend], a [Sparkline] or a [BarSparkline] of the figure's recent
/// history, stands beside the figure, at the card's end and at its own width,
/// while it is no taller than the figure's line and the figure keeps beside
/// it its one-line width, and at least [minValueWidth]: the card is then as
/// tall as one without a trend. Otherwise it goes under the delta and the
/// caption, across the card, along its bottom edge. Either way the label, the
/// figure and the delta of the cards in a [StatGrid] row stay level, trend
/// or not, and the trends under their figures line up along the row's
/// bottom. A trend that fills the width it is given, such as a
/// `Sparkline(width: null)`, always goes under.
///
/// Assistive technology reads the tile as one sentence — "Revenue: $48.2k, up
/// 12%, vs last month" — so the trend arrow is spoken too. The [trend] chart
/// is not: the delta already speaks the change it draws.
///
/// A [breakdown] says what the figure is made of, a line per [StatCount],
/// under the caption, its [StatGroup]s apart by a rule; assistive technology
/// reads each group's tag and lines after the caption.
///
/// While [loading], the figure is a pulsing bar, and so are the [delta] and
/// the [caption] the card is given, each as tall as what it stands in for,
/// and the [trend] is a pulsing block of its size, where the loaded card puts
/// it. Their words and values are not shown, so give a loading card the
/// delta, the caption and the trend the loaded card will have, with any
/// words and values (`Sparkline(const [])`): it is then exactly as tall as
/// the loaded card, and nothing moves when the figures land. It places the
/// trend for a figure [minValueWidth] wide: where the figure to come may be
/// wider, give it as the loading card's [value], such as the figure last
/// shown, and the trend stands where the loaded card's will. The [label] and
/// [icon] still show when given, so the page names what is coming; an empty
/// [label] is a bar too. A loading card takes no taps and reads as the label
/// and "Loading…".
class StatCard extends StatelessWidget {
  /// The muted name over the figure; a bar while [loading] when empty.
  /// Required, as [value] is, once the card is loaded.
  final String label;

  /// The figure. Not shown while [loading], when it may be left out.
  final String value;
  final IconData? icon;

  /// The [icon]'s colour, such as the colour of the most pressing thing the
  /// figure counts; muted without.
  final Color? iconColor;
  final StatDelta? delta;
  final String? caption;

  /// A small chart of the figure's recent history, such as a [Sparkline] of
  /// the last 30 days: beside the figure or under the delta and caption,
  /// as [StatCard] says. Decorative to assistive technology. Like any tile of
  /// a [StatGrid], it is built without a [LayoutBuilder].
  final Widget? trend;

  /// What the figure is made of, under the caption: groups of lines, a rule
  /// between two groups. A loading card draws it as a pulsing block of its
  /// size.
  final List<StatGroup> breakdown;
  final VoidCallback? onTap;

  /// The address of the page [onTap] opens, which makes the card a link in a
  /// browser; see [Tappable.uri].
  final Uri? uri;

  /// Draws the figure, and the delta, caption and trend it is given, as
  /// skeletons; see [StatCard].
  final bool loading;

  /// The least width the figure keeps beside a [trend]; with less room, the
  /// trend goes under.
  static const minValueWidth = 96.0;

  const StatCard({
    super.key,
    this.label = '',
    this.value = '',
    this.icon,
    this.iconColor,
    this.delta,
    this.caption,
    this.trend,
    this.breakdown = const [],
    this.onTap,
    this.uri,
    this.loading = false,
  }) : assert(
         loading || (label != '' && value != ''),
         'A loaded StatCard shows its label and value; only a loading one '
         'may leave them out.',
       );

  @override
  Widget build(BuildContext context) {
    if (loading) {
      final l10n = context.adminL10n;
      return Semantics(
        container: true,
        label: label.isEmpty
            ? l10n.loading
            : l10n.display.joinParts([label, l10n.loading]),
        excludeSemantics: true,
        child: _measured(context, false),
      );
    }
    final name = _semanticLabel(context.adminL10n.display);
    if (onTap == null) {
      return Semantics(
        container: true,
        label: name,
        excludeSemantics: true,
        child: _measured(context, false),
      );
    }
    return Tappable.builder(
      onTap: onTap,
      uri: uri,
      semanticLabel: name,
      excludeSemantics: true,
      focusRadius: context.radii.radiusLarge,
      builder: (context, hover) => _measured(context, hover),
    );
  }

  /// The card, built again when a font loads if it measures text: a loading
  /// card's bars are measured from a line of text, and a trend's place from
  /// the figure's width, which a late font load changes.
  Widget _measured(BuildContext context, bool hover) {
    if (!loading && trend == null) return _card(context, hover);
    return ListenableBuilder(
      listenable: PaintingBinding.instance.systemFonts,
      builder: (context, _) => _card(context, hover),
    );
  }

  String _semanticLabel(DisplayMessages strings) {
    final delta = this.delta;
    return strings.joinParts([
      strings.statValue(label, value),
      if (delta != null)
        switch (delta.direction) {
          TrendDirection.up => strings.trendUp(delta.label),
          TrendDirection.down => strings.trendDown(delta.label),
          TrendDirection.flat => delta.label,
        },
      ?caption,
      for (final group in breakdown) ...[
        if (group.tag case final tag?)
          tag.value == null ? tag.label : '${tag.label} ${tag.value}',
        for (final count in group.counts) '${count.count} ${count.label}',
      ],
    ]);
  }

  Widget _card(BuildContext context, bool hover) {
    final colors = context.colors;
    final type = context.type;
    final labelStyle = type.weighted(
      type.caption.copyWith(color: colors.foregroundMuted),
      FontWeight.w600,
    );
    final valueStyle = type.pageTitle.copyWith(color: colors.foreground);
    final captionStyle = type.caption.copyWith(color: colors.foregroundMuted);
    final trend = this.trend;
    return Panel(
      padding: EdgeInsets.all(context.cardStyle.padding),
      color: hover ? colors.background : colors.surface,
      child: _StatBody(
        textDirection: Directionality.of(context),
        figureWidth: trend == null
            ? 0
            : math.max(minValueWidth, textWidthOf(context, value, valueStyle)),
        label: Row(
          children: [
            Expanded(
              child: loading && label.isEmpty
                  ? SkeletonText(style: labelStyle, widthFactor: 0.4)
                  : Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: labelStyle,
                    ),
            ),
            if (icon != null)
              Icon(
                icon,
                size: context.iconSizes.md,
                color: iconColor ?? colors.foregroundMuted,
              ),
          ],
        ),
        figure: loading
            ? SkeletonText(style: valueStyle, widthFactor: 0.55)
            : Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: valueStyle,
              ),
        details: _details(
          context,
          delta == null && caption == null
              ? null
              : loading
              ? Row(
                  children: [
                    if (delta != null) const _SkeletonDeltaChip(),
                    if (delta != null && caption != null)
                      const Gap(AdminSpacing.md),
                    if (caption != null)
                      Expanded(
                        child: SkeletonText(
                          style: captionStyle,
                          widthFactor: 0.5,
                        ),
                      ),
                  ],
                )
              : Row(
                  children: [
                    if (delta != null) ...[
                      _DeltaChip(delta: delta!),
                      if (caption != null) const Gap(AdminSpacing.md),
                    ],
                    if (caption != null)
                      Flexible(
                        child: Text(
                          caption!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: captionStyle,
                        ),
                      ),
                  ],
                ),
        ),
        trend: trend == null
            ? null
            : loading
            ? _SkeletonTrend(trend)
            : trend,
      ),
    );
  }

  /// The delta and caption's [line] over the [breakdown], if any.
  Widget? _details(BuildContext context, Widget? line) {
    if (breakdown.isEmpty) return line;
    final counts = _Breakdown(breakdown);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (line != null) ...[line, const Gap(AdminSpacing.md)],
        if (loading) _SkeletonTrend(counts) else counts,
      ],
    );
  }
}

/// A [StatCard]'s [StatCard.breakdown]: a line per count, a rule between
/// groups.
class const _Breakdown(final List<StatGroup> groups) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final type = context.type;
    final style = type.caption.copyWith(
      color: colors.foregroundMuted,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final lineHeight = (style.fontSize ?? 12) * (style.height ?? 1.4);
    final iconSize = context.iconSizes.sm;
    // As wide as an icon where a line has one, so every line's text starts
    // at the same place.
    final markerWidth = groups.any((g) => g.counts.any((c) => c.icon != null))
        ? iconSize
        : AdminSpacing.md;
    Widget line(StatCount count) {
      final accent = count.color ?? colors.foregroundMuted;
      final tint = count.tinted
          ? colors.readableOn(accent, surfaces: [colors.surface])
          : null;
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: markerWidth,
            height: lineHeight,
            child: Center(
              child: count.icon != null
                  ? Icon(count.icon, size: iconSize, color: accent)
                  : StatusDot(color: accent, ring: count.ring, size: 8),
            ),
          ),
          const Gap(AdminSpacing.sm),
          Flexible(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: count.count,
                    style: type
                        .weighted(style, FontWeight.w600)
                        .copyWith(color: tint ?? colors.foreground),
                  ),
                  TextSpan(text: ' ${count.label}'),
                ],
              ),
              style: tint == null ? style : style.copyWith(color: tint),
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AdminSpacing.xs,
      children: [
        for (final (i, group) in groups.indexed) ...[
          if (i > 0) Divider(height: AdminSpacing.md, color: colors.border),
          if (group.tag case final tag?)
            _TaggedGroup(
              lines: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AdminSpacing.xs,
                children: [for (final count in group.counts) line(count)],
              ),
              tag: tag,
              textDirection: Directionality.of(context),
            )
          else
            for (final count in group.counts) line(count),
        ],
      ],
    );
  }
}

enum _TaggedSlot { lines, tag }

/// A [StatGroup]'s [lines] and its [tag]: side by side, the tag at the end
/// and the two centred on one another, while the lines keep their one-line
/// width beside it; otherwise the tag goes under the lines, at the end.
class const _TaggedGroup({
  required final Widget lines,
  required final Widget tag,
  required final TextDirection textDirection,
}) extends SlottedMultiChildRenderObjectWidget<_TaggedSlot, RenderBox> {
  @override
  Iterable<_TaggedSlot> get slots => _TaggedSlot.values;

  @override
  Widget? childForSlot(_TaggedSlot slot) => switch (slot) {
    _TaggedSlot.lines => lines,
    _TaggedSlot.tag => tag,
  };

  @override
  _RenderTaggedGroup createRenderObject(BuildContext context) =>
      _RenderTaggedGroup(textDirection: textDirection);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderTaggedGroup renderObject,
  ) {
    renderObject.textDirection = textDirection;
  }
}

class _RenderTaggedGroup({required var TextDirection _textDirection})
    extends RenderBox
    with SlottedContainerRenderObjectMixin<_TaggedSlot, RenderBox> {
  /// Between the lines and the tag beside them.
  static const _gap = AdminSpacing.md;

  /// Between the lines and the tag under them.
  static const _runGap = AdminSpacing.xs;

  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  RenderBox get _lines => childForSlot(_TaggedSlot.lines)!;
  RenderBox get _tag => childForSlot(_TaggedSlot.tag)!;

  bool _fits(double width) =>
      _lines.getMaxIntrinsicWidth(double.infinity) +
          _gap +
          _tag.getMaxIntrinsicWidth(double.infinity) <=
      width;

  @override
  double computeMinIntrinsicWidth(double height) => math.max(
    _lines.getMinIntrinsicWidth(double.infinity),
    _tag.getMinIntrinsicWidth(double.infinity),
  );

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _lines.getMaxIntrinsicWidth(double.infinity) +
      _gap +
      _tag.getMaxIntrinsicWidth(double.infinity);

  double _height(double width, double Function(RenderBox, double) height) {
    final tagWidth = math.min(
      _tag.getMaxIntrinsicWidth(double.infinity),
      width,
    );
    return _fits(width)
        ? math.max(
            height(_lines, width - _gap - tagWidth),
            height(_tag, tagWidth),
          )
        : height(_lines, width) + _runGap + height(_tag, tagWidth);
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      _height(width, (child, width) => child.getMinIntrinsicHeight(width));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _height(width, (child, width) => child.getMaxIntrinsicHeight(width));

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      _plan(constraints, ChildLayoutHelper.dryLayoutChild).size;

  @override
  void performLayout() {
    final plan = _plan(constraints, ChildLayoutHelper.layoutChild);
    size = plan.size;
    (_lines.parentData! as BoxParentData).offset = plan.lines;
    (_tag.parentData! as BoxParentData).offset = plan.tag;
  }

  ({Size size, Offset lines, Offset tag}) _plan(
    BoxConstraints constraints,
    ChildLayouter layoutChild,
  ) {
    final width = constraints.hasBoundedWidth
        ? constraints.maxWidth
        : computeMaxIntrinsicWidth(double.infinity);
    final rtl = _textDirection == TextDirection.rtl;
    final tag = layoutChild(_tag, BoxConstraints(maxWidth: width));
    double end(double childWidth) => rtl ? 0 : width - childWidth;
    if (_fits(width)) {
      final linesWidth = width - _gap - tag.width;
      final lines = layoutChild(
        _lines,
        BoxConstraints.tightFor(width: linesWidth),
      );
      final height = math.max(lines.height, tag.height);
      return (
        size: constraints.constrain(Size(width, height)),
        lines: Offset(
          rtl ? width - linesWidth : 0,
          (height - lines.height) / 2,
        ),
        tag: Offset(end(tag.width), (height - tag.height) / 2),
      );
    }
    final lines = layoutChild(_lines, BoxConstraints.tightFor(width: width));
    return (
      size: constraints.constrain(
        Size(width, lines.height + _runGap + tag.height),
      ),
      lines: Offset.zero,
      tag: Offset(end(tag.width), lines.height + _runGap),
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

enum _StatSlot { label, figure, details, trend }

/// A [StatCard]'s contents, one under the other: its [label] row, its
/// [figure], its [details] (the delta and the caption) and its [trend], which
/// stands beside the figure while it is no taller than the figure and the
/// figure keeps [figureWidth] beside it, and otherwise goes under the rest,
/// along the bottom edge of the height the card is given.
class const _StatBody({
  required final Widget label,
  required final Widget figure,
  required final Widget? details,
  required final Widget? trend,

  /// The least the figure keeps beside the trend.
  required final double figureWidth,
  required final TextDirection textDirection,
}) extends SlottedMultiChildRenderObjectWidget<_StatSlot, RenderBox> {
  @override
  Iterable<_StatSlot> get slots => _StatSlot.values;

  @override
  Widget? childForSlot(_StatSlot slot) => switch (slot) {
    _StatSlot.label => label,
    _StatSlot.figure => figure,
    _StatSlot.details => details,
    _StatSlot.trend => trend,
  };

  @override
  _RenderStatBody createRenderObject(BuildContext context) =>
      _RenderStatBody(figureWidth: figureWidth, textDirection: textDirection);

  @override
  void updateRenderObject(BuildContext context, _RenderStatBody renderObject) {
    renderObject
      ..figureWidth = figureWidth
      ..textDirection = textDirection;
  }
}

class _RenderStatBody({
  required var double _figureWidth,
  required var TextDirection _textDirection,
}) extends RenderBox
    with SlottedContainerRenderObjectMixin<_StatSlot, RenderBox> {
  /// Between the label, the figure and the details.
  static const _gap = AdminSpacing.md;

  /// Between the figure and the trend beside it, or the details and the
  /// trend under them.
  static const _trendGap = AdminSpacing.lg;
  set figureWidth(double value) {
    if (value == _figureWidth) return;
    _figureWidth = value;
    markNeedsLayout();
  }

  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  RenderBox get _label => childForSlot(_StatSlot.label)!;
  RenderBox get _figure => childForSlot(_StatSlot.figure)!;
  RenderBox? get _details => childForSlot(_StatSlot.details);
  RenderBox? get _trend => childForSlot(_StatSlot.trend);

  @override
  double computeMinIntrinsicWidth(double height) =>
      [for (final child in children) child.getMinIntrinsicWidth(height)]
          .fold(0, math.max);

  @override
  double computeMaxIntrinsicWidth(double height) {
    final trend = _trend?.getMaxIntrinsicWidth(height);
    return math.max(
      math.max(
        _label.getMaxIntrinsicWidth(height),
        _details?.getMaxIntrinsicWidth(height) ?? 0,
      ),
      _figure.getMaxIntrinsicWidth(height) +
          (trend == null ? 0 : _trendGap + trend),
    );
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
  double? computeDistanceToActualBaseline(TextBaseline baseline) =>
      _label.getDistanceToActualBaseline(baseline);

  @override
  double? computeDryBaseline(
    covariant BoxConstraints constraints,
    TextBaseline baseline,
  ) => _label.getDryBaseline(
    BoxConstraints.tightFor(width: _width(constraints)),
    baseline,
  );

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

  double _width(BoxConstraints constraints) => constraints.hasBoundedWidth
      ? constraints.maxWidth
      : computeMaxIntrinsicWidth(double.infinity);

  ({Size size, List<(RenderBox, Offset)> offsets}) _plan(
    BoxConstraints constraints,
    ChildLayouter layoutChild,
  ) {
    final width = _width(constraints);
    final rtl = _textDirection == TextDirection.rtl;
    // The x of a box [w] wide starting [start] in from the leading edge.
    double x(double start, double w) => rtl ? width - start - w : start;
    final across = BoxConstraints.tightFor(width: width);
    final offsets = <(RenderBox, Offset)>[];

    final label = _label;
    var y = layoutChild(label, across).height + _gap;
    offsets.add((label, Offset(x(0, width), 0)));

    final figure = _figure;
    var figureSize = layoutChild(figure, across);
    final trend = _trend;
    var beside = false;
    if (trend != null) {
      // At its own width, as a row lays out a child it does not stretch.
      final trendSize = layoutChild(trend, BoxConstraints(maxWidth: width));
      final room = width - _trendGap - trendSize.width;
      beside = trendSize.height <= figureSize.height && room >= _figureWidth;
      if (beside) {
        figureSize = layoutChild(figure, BoxConstraints.tightFor(width: room));
        offsets.add((
          trend,
          Offset(
            x(width - trendSize.width, trendSize.width),
            y + (figureSize.height - trendSize.height) / 2,
          ),
        ));
      }
    }
    offsets.add((figure, Offset(x(0, figureSize.width), y)));
    y += figureSize.height;

    final details = _details;
    if (details != null) {
      y += _gap;
      final detailsSize = layoutChild(details, across);
      offsets.add((details, Offset(x(0, detailsSize.width), y)));
      y += detailsSize.height;
    }

    if (trend == null || beside) {
      return (size: constraints.constrain(Size(width, y)), offsets: offsets);
    }
    y += _trendGap;
    final trendSize = layoutChild(trend, across);
    final size = constraints.constrain(Size(width, y + trendSize.height));
    // On the bottom edge of a card stretched to its row's height.
    offsets.add((
      trend,
      Offset(
        x(0, trendSize.width),
        math.max(y, size.height - trendSize.height),
      ),
    ));
    return (size: size, offsets: offsets);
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

/// A loading [StatCard.trend]: a pulsing block the size the trend lays out
/// at, in its place. The trend itself is laid out, not shown.
class const _SkeletonTrend(final Widget trend) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.passthrough,
      children: [
        Visibility.maintain(visible: false, child: trend),
        const Positioned.fill(child: Skeleton(height: double.infinity)),
      ],
    );
  }
}

/// A loading [_DeltaChip]: a pill of its height, its padding around the
/// taller of its arrow and its words, and as wide as the chip of a short
/// delta, [_sample]. It is measured as the chip is laid out: only the words
/// grow with the text size, not the padding or the arrow, so a pill drawn in
/// proportion to its height would outgrow the chip, and a narrow card, at a
/// large text size.
class const _SkeletonDeltaChip() extends StatelessWidget {
  /// The words of a short delta, which the pill is as wide as.
  static const _sample = '12%';

  @override
  Widget build(BuildContext context) {
    final style = _DeltaChip.labelStyle(context);
    final arrow = context.iconSizes.xs;
    return Skeleton(
      width:
          _DeltaChip.padding.horizontal +
          arrow +
          _DeltaChip.gap +
          textWidthOf(context, _sample, style, exact: true),
      height:
          _DeltaChip.padding.vertical +
          math.max(arrow, lineHeightOf(context, style)),
      borderRadius: BorderRadius.circular(context.radii.radiusPill),
    );
  }
}

class const _DeltaChip({required final StatDelta delta})
    extends StatelessWidget {
  /// A Tag's padding, so the two read as one kind of chip.
  static const padding = EdgeInsetsDirectional.fromSTEB(
    AdminSpacing.sm,
    AdminSpacing.xxs,
    AdminSpacing.md,
    AdminSpacing.xxs,
  );

  /// Between the arrow and the words.
  static const gap = AdminSpacing.xxs;

  /// The words' style, before their colour.
  static TextStyle labelStyle(BuildContext context) =>
      context.type.weighted(context.type.caption, FontWeight.w700);

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final tone = switch ((delta.direction, delta.goodWhenUp)) {
      (TrendDirection.flat, _) => null,
      (TrendDirection.up, true) ||
      (TrendDirection.down, false) => Severity.success,
      _ => Severity.danger,
    };
    // A flat delta is neutral: foregroundMuted on its own faint tint, kept at
    // 4.5:1.
    final style = tone == null ? null : severityStyleOf(context, tone);
    final surface = style?.surface ?? colors.statusFill(colors.foregroundMuted);
    final foreground =
        style?.foreground ??
        colors.readableOn(colors.foregroundMuted, surfaces: [surface]);
    final icon = switch (delta.direction) {
      TrendDirection.up => context.icons.trendUp,
      TrendDirection.down => context.icons.trendDown,
      TrendDirection.flat => context.icons.trendFlat,
    };

    // A Tag's pill, as it has a Tag's padding.
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(context.radii.radiusPill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: context.iconSizes.xs, color: foreground),
          const Gap(gap),
          Text(
            delta.label,
            style: labelStyle(context).copyWith(color: foreground),
          ),
        ],
      ),
    );
  }
}

/// A responsive grid for [StatCard]s (or any equal-width tiles): packs as many
/// columns as fit at [minTileWidth], then splits the width evenly so tiles align
/// flush. Wraps to new rows as needed — drop it straight into a scrolling page.
/// The rows are balanced: four tiles with room for three lay out 2 + 2, not
/// 3 + 1.
///
/// Tiles in a row share its height — the tallest tile's — so a card with a
/// delta row, or a trend under its figure, doesn't stand taller than its
/// neighbours. That takes the tiles' intrinsic heights, so a tile can't be
/// built by a [LayoutBuilder].
///
/// While the figures load, give it the same cards with `loading: true`,
/// labelled or not; they pulse in step:
///
/// ```dart
/// StatGrid(
///   children: [
///     for (final label in labels)
///       StatCard(label: label, caption: 'vs last month', loading: true),
///   ],
/// )
/// ```
class const StatGrid({
  super.key,
  required final List<Widget> children,
  final double minTileWidth = 200,
  final double spacing = AdminSpacing.lg,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    final grid = LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final fit = ((width + spacing) / (minTileWidth + spacing)).floor();
        final rows = (children.length / fit.clamp(1, children.length)).ceil();
        final columns = (children.length / rows).ceil();
        final tileWidth = (width - spacing * (columns - 1)) / columns;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var start = 0; start < children.length; start += columns) ...[
              if (start > 0) SizedBox(height: spacing),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (
                      var i = start;
                      i < math.min(start + columns, children.length);
                      i++
                    ) ...[
                      if (i > start) SizedBox(width: spacing),
                      SizedBox(width: tileWidth, child: children[i]),
                    ],
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
    final loading = children.any((c) => c is StatCard && c.loading);
    return loading ? SkeletonGroup(child: grid) : grid;
  }
}
