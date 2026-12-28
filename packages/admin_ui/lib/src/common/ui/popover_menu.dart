/// @docImport 'listbox.dart';
/// @docImport 'menu.dart';
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart' show internal;
import 'package:material_ui/material_ui.dart';

import '../../theme/spacing.dart';
import '../../theme/text_case.dart';
import '../../theme/tokens.dart';
import 'chrome_theme.dart';
import 'popover.dart';

/// The floating card a popover menu sits in — the elevated, rounded, clipped
/// card shared by the action [Menu] and the field dropdowns, filled with
/// the palette's `popoverSurface`, rounded to the theme's menu radius and
/// ringed in a hairline where the theme rings a popover
/// (`AdminOverlayStyle.popoverOutline`).
///
/// Its [child] is drawn in the palette of what stands on that fill
/// (`AdminPalette.withSurface`): under it, `context.colors.surface` is the
/// popover's own colour, and a row's highlight is laid over it.
///
/// A popover loosens to the whole screen, so the content must declare its own
/// width. Two modes:
/// - pass [width] for a fixed surface (e.g. a colour or date picker), or to
///   match the trigger via `controller.anchorWidth`;
/// - leave [width] null to size to the content between [minWidth] and [maxWidth]
///   (an action menu) — rows are sized to the widest via [IntrinsicWidth].
///
/// Sized to its content, the surface asks its [child] how wide it would like
/// to be. A list that builds its rows as they scroll into view, a [Listbox]
/// or a [ListView], cannot answer, which is an error. Around one, pass
/// [width]: the trigger's, or the widest row's from [ListboxOption.widthOf].
/// A [ListboxMenu] is this surface around a [Listbox], with both.
///
/// In a [Popover] with `showArrow`, the surface draws the arrow on its edge
/// that faces the anchor, where [Popover.placementOf] puts it, outside its
/// box and over its border where it has one. The surface must then be the
/// content's outer box, so its edge is the one the popover placed.
class const PopoverMenuSurface({
  super.key,
  final double? width,
  final double minWidth = 0,
  final double maxWidth = double.infinity,
  final double maxHeight = 360,

  /// Also caps the height at the room the enclosing [Popover] has beside its
  /// anchor ([Popover.availableSizeOf]), for content that scrolls — a menu,
  /// an options list — so it scrolls on the side it fits instead of covering
  /// its trigger or running off-screen. Leave false for content that cannot
  /// shrink, such as a calendar: it keeps its size and the popover clamps it
  /// into view.
  ///
  /// Beside its anchor, on [PopoverSide.start] or [PopoverSide.end], it caps
  /// the width too: a fixed [width] narrows to the room there, and a surface
  /// sized to its content narrows to it only down to [minWidth]. With less
  /// room than that on either side, as for a submenu on a phone, it keeps
  /// its width and the popover slides it over the anchor rather than crush
  /// its rows.
  final bool fitAvailableHeight = false,

  /// The height [fitAvailableHeight] never goes under, though never past the
  /// screen's: enough for a few rows, and for what stands over and under
  /// them. Where a tall anchor, or a short window, leaves less than that
  /// above and below, the surface takes it, or less when its content is
  /// shorter, and the popover slides it over the anchor. The kit's menus ask
  /// for three rows of a medium control, five with a search box over them. At
  /// 0, a surface whose anchor fills the screen has no height at all.
  final double leastHeight = 0,

  /// Corner radius; the theme's `radiusMenu` when null.
  final double? radius,
  required final Widget child,
}) extends StatelessWidget {
  /// The gap between the surface's edge and a box inside it whose corners
  /// are [radius], such as a search box: the theme's menu radius less
  /// [radius], so the two corners are concentric, and never under [min].
  ///
  /// Under a menu radius close to [radius] the gap is [min]; a theme with a
  /// large menu radius keeps the box clear of the surface's corners. It is
  /// measured from the theme's `radiusMenu`, not from a surface's own
  /// [radius].
  static double insetFor(
    BuildContext context,
    double radius, {
    double min = AdminSpacing.xs,
  }) => math.max(min, context.radii.radiusMenu - radius);

  /// The gap between the surface's edge and a row's highlight, whose
  /// corners are the theme's `radiusSmall`: [insetFor] that radius. The rows
  /// of a [Menu] and of a [Listbox] keep it on either side, above the first
  /// and below the last.
  static double rowInset(BuildContext context) =>
      insetFor(context, context.radii.radiusSmall);

  @override
  Widget build(BuildContext context) {
    final page = context.colors;
    return ChromeTheme(
      palette: page.withSurface(page.popoverSurface),
      child: Builder(builder: _surface),
    );
  }

  /// The surface, under the palette of what stands on a popover: its
  /// `surface` is the popover's fill.
  Widget _surface(BuildContext context) {
    final request = popoverRequestOf(context);
    final available = fitAvailableHeight
        ? Popover.availableSizeOf(context)
        : null;
    final maxHeight = available == null
        ? this.maxHeight
        : math.min(
            this.maxHeight,
            math.max(
              available.height,
              math.min(leastHeight, popoverScreenHeightOf(context) ?? 0),
            ),
          );
    final beside =
        request?.side == PopoverSide.start || request?.side == PopoverSide.end;
    final room = available != null && beside
        ? available.width
        : double.infinity;
    Widget inner;
    if (width case final width?) {
      inner = SizedBox(
        width: math.min(width, room),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight),
          child: child,
        ),
      );
    } else {
      final widthCap = room >= minWidth ? room : double.infinity;
      inner = ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: minWidth,
          maxWidth: math.min(maxWidth, widthCap),
          maxHeight: maxHeight,
        ),
        child: IntrinsicWidth(child: child),
      );
    }
    final colors = context.colors;
    final overlay = context.overlayStyle;
    final shadow = context.elevation.md;
    final corners = BorderRadius.circular(radius ?? context.radii.radiusMenu);
    final edge = overlay.popoverEdge(colors);
    Widget surface = DecoratedBox(
      decoration: BoxDecoration(borderRadius: corners, boxShadow: shadow),
      child: Material(
        color: colors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: corners, side: edge),
        clipBehavior: Clip.antiAlias,
        child: inner,
      ),
    );
    final placement = Popover.placementOf(context);
    if (placement != null && (request?.showArrow ?? false)) {
      final ringed = edge.style != BorderStyle.none;
      surface = CustomPaint(
        foregroundPainter: PopoverArrowPainter(
          placement: placement,
          textDirection: Directionality.of(context),
          width: overlay.arrowWidth,
          height: overlay.arrowHeight,
          fill: colors.surface,
          // Where the surface has no edge, the arrow's base still reaches
          // a pixel into it, so no seam shows between them.
          border: ringed ? edge.color : const Color(0x00000000),
          hairline: ringed ? edge.width : 1,
          shadow: shadow,
        ),
        child: surface,
      );
    }
    return surface;
  }
}

/// The caption over a group of rows on a [PopoverMenuSurface], a
/// [MenuHeader]'s or a [Listbox] group's, cased by the theme as
/// [MenuHeader] says. [inset] lines its text up with the rows' labels.
@internal
class const MenuGroupLabel(
  final String label, {
  super.key,
  required final double inset,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final capitals = type.spec.uppercaseLabels;
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        inset,
        AdminSpacing.md,
        inset,
        AdminSpacing.xs,
      ),
      // A 16px line box keeps the label on the rows' 4px grid: 28 tall, 32
      // on Ant's 20px caption line.
      child: Container(
        constraints: const BoxConstraints(minHeight: 16),
        alignment: AlignmentDirectional.centerStart,
        child: Text(
          capitals
              ? upperCaseIn(label, Localizations.maybeLocaleOf(context))
              : label,
          semanticsLabel: capitals ? label : null,
          style: capitals
              ? type.micro
              : type.weighted(type.caption, type.spec.strong),
        ),
      ),
    );
  }
}

/// The standard picker popover: a fixed-width [PopoverMenuSurface] with the
/// uniform inset that the date and colour pickers share around their body.
Widget pickerSurface({
  double width = 296,
  double inset = 12,
  double maxHeight = 360,
  required Widget child,
}) {
  return PopoverMenuSurface(
    width: width,
    maxHeight: maxHeight,
    // The body keeps its size, so where a large text size makes it taller
    // than [maxHeight] it scrolls rather than overflows.
    child: SingleChildScrollView(
      child: Padding(padding: EdgeInsets.all(inset), child: child),
    ),
  );
}
