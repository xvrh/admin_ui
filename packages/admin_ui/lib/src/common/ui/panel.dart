import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/spacing.dart';
import '../../theme/tokens.dart';
import 'chrome_theme.dart';

/// A bordered, rounded surface — the standard container for a table, a form
/// section, or any grouped block of content. Clips its [child] to the radius so
/// a flush table, image, or list can't bleed past the corners.
///
/// The border paints over the child, so flush content that fills its rows to
/// the edge never hides the panel's frame; it takes no layout space.
///
/// It can frame [child] with two strips, each a band in the palette's
/// `surfaceMuted` split from the body by a rule in the border's colour: a
/// header holding a [title] and trailing [actions], and a [footer]. A strip
/// is as tall as a small control and its padding, so a strip holding a title
/// alone and one holding a small button line up across cards side by side.
/// A strip's content is built in the palette of what stands on its fill
/// (`AdminPalette.withSurface`), so a link, a button or a tag there reads on
/// it, as does text styled from `context.type` in a widget built inside the
/// strip. A panel with a strip takes the whole width it is offered. Given
/// more height than it needs, as a card stretched to its row's, it gives the
/// rest to [child] and keeps the footer on its bottom edge.
///
/// Replaces the hand-rolled `DecoratedBox` + `ClipRRect` border that screens
/// were copying around every table and card.
class Panel extends StatelessWidget {
  final Widget child;

  /// The header strip's title, in the body's strong type, announced as a
  /// heading. With [actions], the header strip shows even without one.
  final String? title;

  /// Trailing widgets in the header strip, after the [title]: a status tag,
  /// a small button.
  final List<Widget> actions;

  /// The footer strip's content, laid out across the panel's width: a row of
  /// actions, say links at the start and the primary button at the end,
  /// with a line of muted text under it.
  final Widget? footer;

  /// Inner padding of [child]. Omit for flush content (a table that draws its
  /// own rows). It measures from the panel's outer edge, and from a strip's
  /// rule where the panel has one.
  final EdgeInsetsGeometry? padding;

  final Color? color;
  final double? radius;

  /// Clips [child] and the strips to [radius]. Keep on for flush content;
  /// harmless otherwise. The strips round their own outer corners, so they
  /// stay inside the border with it off.
  final bool clip;

  const Panel({
    super.key,
    required this.child,
    this.title,
    this.actions = const [],
    this.footer,
    this.padding,
    this.color,
    this.radius,
    this.clip = true,
  });

  bool get _hasHeader => title != null || actions.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final color = this.color ?? context.colors.surface;
    final radius = this.radius ?? context.radii.radiusLarge;
    final corners = BorderRadius.circular(radius);
    Widget content = child;
    if (padding != null) content = Padding(padding: padding!, child: content);
    if (_hasHeader || footer != null) {
      content = _PanelLayout(
        header: _hasHeader
            ? _Strip(
                corners: BorderRadius.vertical(top: Radius.circular(radius)),
                child: _Header(title: title, actions: actions),
              )
            : null,
        body: content,
        footer: footer == null
            ? null
            : _Strip(
                corners: BorderRadius.vertical(bottom: Radius.circular(radius)),
                ruleAbove: true,
                child: footer!,
              ),
      );
    }
    if (clip) content = ClipRRect(borderRadius: corners, child: content);
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: corners,
        border: Border.all(color: context.colors.border),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(color: color, borderRadius: corners),
        child: content,
      ),
    );
  }
}

/// A [Panel]'s header or footer: the band, whose content is drawn in the
/// palette of what stands on `surfaceMuted`, and its rule on the body's side.
class _Strip extends StatelessWidget {
  /// The band's outer corners, the panel's own.
  final BorderRadius corners;

  /// Puts the rule above the band, as a footer's is.
  final bool ruleAbove;
  final Widget child;

  const _Strip({
    required this.corners,
    required this.child,
    this.ruleAbove = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final rule = SizedBox(
      height: context.stroke.hairline,
      child: ColoredBox(color: colors.border),
    );
    final band = DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceMuted,
        borderRadius: corners,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AdminSpacing.xl,
          vertical: AdminSpacing.md,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: context.sizes.small),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: ChromeTheme(
              palette: colors.withSurface(colors.surfaceMuted),
              child: child,
            ),
          ),
        ),
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: ruleAbove ? [rule, band] : [band, rule],
    );
  }
}

class _Header extends StatelessWidget {
  final String? title;
  final List<Widget> actions;

  const _Header({required this.title, required this.actions});

  @override
  Widget build(BuildContext context) {
    final title = this.title;
    return Row(
      children: [
        if (title != null)
          Expanded(
            child: Semantics(
              header: true,
              child: Text(title, style: context.type.bodyStrong),
            ),
          )
        else
          const Spacer(),
        for (final action in actions) ...[const Gap(AdminSpacing.md), action],
      ],
    );
  }
}

enum _PanelSlot { header, body, footer }

/// A [Panel]'s strips and body, one under the other, each as wide as the
/// panel. The body takes the height the strips leave, at least enough to
/// make the panel as tall as it is asked to be, so a stretched panel keeps
/// its footer on its bottom edge.
class _PanelLayout
    extends SlottedMultiChildRenderObjectWidget<_PanelSlot, RenderBox> {
  final Widget? header;
  final Widget body;
  final Widget? footer;

  const _PanelLayout({
    required this.header,
    required this.body,
    required this.footer,
  });

  @override
  Iterable<_PanelSlot> get slots => _PanelSlot.values;

  @override
  Widget? childForSlot(_PanelSlot slot) => switch (slot) {
    _PanelSlot.header => header,
    _PanelSlot.body => body,
    _PanelSlot.footer => footer,
  };

  @override
  _RenderPanelLayout createRenderObject(BuildContext context) =>
      _RenderPanelLayout();
}

class _RenderPanelLayout extends RenderBox
    with SlottedContainerRenderObjectMixin<_PanelSlot, RenderBox> {
  RenderBox? get _header => childForSlot(_PanelSlot.header);
  RenderBox get _body => childForSlot(_PanelSlot.body)!;
  RenderBox? get _footer => childForSlot(_PanelSlot.footer);

  /// The children from top to bottom.
  List<RenderBox> get _stack => [?_header, _body, ?_footer];

  @override
  double computeMinIntrinsicWidth(double height) =>
      [for (final child in _stack) child.getMinIntrinsicWidth(double.infinity)]
          .fold(0, math.max);

  @override
  double computeMaxIntrinsicWidth(double height) =>
      [for (final child in _stack) child.getMaxIntrinsicWidth(double.infinity)]
          .fold(0, math.max);

  @override
  double computeMinIntrinsicHeight(double width) =>
      [for (final child in _stack) child.getMinIntrinsicHeight(width)]
          .fold(0, (sum, height) => sum + height);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      [for (final child in _stack) child.getMaxIntrinsicHeight(width)]
          .fold(0, (sum, height) => sum + height);

  @override
  double? computeDistanceToActualBaseline(TextBaseline baseline) {
    for (final child in _stack) {
      if (child.getDistanceToActualBaseline(baseline) case final distance?) {
        return distance + (child.parentData! as BoxParentData).offset.dy;
      }
    }
    return null;
  }

  @override
  double? computeDryBaseline(
    covariant BoxConstraints constraints,
    TextBaseline baseline,
  ) {
    final plan = _plan(constraints, ChildLayoutHelper.dryLayoutChild);
    for (final (child, childConstraints, offset) in plan.children) {
      if (child.getDryBaseline(childConstraints, baseline) case final d?) {
        return d + offset.dy;
      }
    }
    return null;
  }

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) =>
      _plan(constraints, ChildLayoutHelper.dryLayoutChild).size;

  @override
  void performLayout() {
    final plan = _plan(constraints, ChildLayoutHelper.layoutChild);
    size = plan.size;
    for (final (child, _, offset) in plan.children) {
      (child.parentData! as BoxParentData).offset = offset;
    }
  }

  ({Size size, List<(RenderBox, BoxConstraints, Offset)> children}) _plan(
    BoxConstraints constraints,
    ChildLayouter layoutChild,
  ) {
    final width = constraints.hasBoundedWidth
        ? constraints.maxWidth
        : constraints.constrainWidth(computeMaxIntrinsicWidth(double.infinity));
    final across = BoxConstraints.tightFor(width: width);
    final header = _header;
    final footer = _footer;
    final top = header == null ? 0.0 : layoutChild(header, across).height;
    final bottom = footer == null ? 0.0 : layoutChild(footer, across).height;
    final strips = top + bottom;
    final body = BoxConstraints(
      minWidth: width,
      maxWidth: width,
      minHeight: math.max(0, constraints.minHeight - strips),
      maxHeight: math.max(0, constraints.maxHeight - strips),
    );
    final middle = layoutChild(_body, body).height;
    return (
      size: constraints.constrain(Size(width, top + middle + bottom)),
      children: [
        if (header != null) (header, across, Offset.zero),
        (_body, body, Offset(0, top)),
        if (footer != null) (footer, across, Offset(0, top + middle)),
      ],
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final child in _stack) {
      context.paintChild(
        child,
        offset + (child.parentData! as BoxParentData).offset,
      );
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final child in _stack.reversed) {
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

/// A [Panel] around a sliver: its fill, its border and its rounded corners
/// around the whole extent [sliver] takes in the page, which it clips to
/// them, so a `SliverCollectionTable` is framed as a table in a [Panel] is.
///
/// Scrolled into, the corners and the edge it scrolled past leave with it,
/// and what [sliver] keeps in sight, such as the table's header, stays
/// inside the sides.
class SliverPanel extends StatelessWidget {
  final Widget sliver;
  final Color? color;
  final double? radius;

  const SliverPanel({super.key, required this.sliver, this.color, this.radius});

  @override
  Widget build(BuildContext context) => _SliverPanel(
    fill: color ?? context.colors.surface,
    border: context.colors.border,
    radius: radius ?? context.radii.radiusLarge,
    sliver: sliver,
  );
}

class _SliverPanel extends SingleChildRenderObjectWidget {
  final Color fill;
  final Color border;
  final double radius;

  const _SliverPanel({
    required this.fill,
    required this.border,
    required this.radius,
    required Widget sliver,
  }) : super(child: sliver);

  @override
  _RenderSliverPanel createRenderObject(BuildContext context) =>
      _RenderSliverPanel(fill: fill, border: border, radius: radius);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderSliverPanel renderObject,
  ) => renderObject
    ..fill = fill
    ..border = border
    ..radius = radius;
}

class _RenderSliverPanel extends RenderProxySliver {
  _RenderSliverPanel({
    required this._fill,
    required this._border,
    required this._radius,
  });

  Color get fill => _fill;
  Color _fill;
  set fill(Color value) {
    if (value == _fill) return;
    _fill = value;
    markNeedsPaint();
  }

  Color get border => _border;
  Color _border;
  set border(Color value) {
    if (value == _border) return;
    _border = value;
    markNeedsPaint();
  }

  double get radius => _radius;
  double _radius;
  set radius(double value) {
    if (value == _radius) return;
    _radius = value;
    markNeedsPaint();
  }

  final _clip = LayerHandle<ClipRRectLayer>();

  /// The panel's whole extent, where it lies from the part of the page in
  /// view: above it, below it, or both, as far as the page scrolled.
  Rect get _frame {
    final geometry = this.geometry!;
    final extent = geometry.scrollExtent;
    final across = geometry.crossAxisExtent ?? constraints.crossAxisExtent;
    final into = constraints.scrollOffset;
    final from = geometry.paintExtent + into - extent;
    return switch (applyGrowthDirectionToAxisDirection(
      constraints.axisDirection,
      constraints.growthDirection,
    )) {
      AxisDirection.down => Rect.fromLTWH(0, -into, across, extent),
      AxisDirection.up => Rect.fromLTWH(0, from, across, extent),
      AxisDirection.right => Rect.fromLTWH(-into, 0, extent, across),
      AxisDirection.left => Rect.fromLTWH(from, 0, extent, across),
    };
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null || !child.geometry!.visible) {
      _clip.layer = null;
      return;
    }
    final frame = RRect.fromRectAndRadius(_frame, Radius.circular(radius));
    context.canvas.drawRRect(frame.shift(offset), Paint()..color = fill);
    _clip.layer = context.pushClipRRect(
      needsCompositing,
      offset,
      frame.outerRect,
      frame,
      (context, offset) => context.paintChild(child, offset),
      oldLayer: _clip.layer,
    );
    // Panel's Border.all, 1 wide inside the edge, over what it clipped
    final edge = frame.shift(offset);
    context.canvas.drawDRRect(edge, edge.deflate(1), Paint()..color = border);
  }

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }
}
