import 'package:material_ui/material_ui.dart';

import '../../l10n/admin_ui_localizations.dart';
import '../../theme/palette.dart';
import '../../theme/spacing.dart';
import '../../theme/tokens.dart';
import '../text_metrics.dart';
import 'icon_action.dart';
import 'severity.dart';

enum TagVariant {
  /// Tinted fill, text in a darker (or, in dark themes, lighter) shade of the
  /// accent — status pills, counts.
  soft,

  /// Solid accent fill with white or near-black text, whichever reads better
  /// on it — strong emphasis.
  solid,

  /// The surface's fill with a border: the token border, for input tokens
  /// and chips, or, given a [Tag.color] or [Tag.severity], the accent's,
  /// with the label in it shaded to read on the surface.
  outline,
}

/// A compact pill: a status badge, a count, a reading (with [value]), or
/// (with [onRemove]) a removable chip. Tone comes from [severity] or an
/// explicit [color], defaulting to neutral grey; an outline is neutral unless
/// given one. The corners are the theme's pill radius, the label is in the
/// theme's `AdminTagStyle`, and a label longer than the room it gets ends in
/// an ellipsis.
class Tag extends StatelessWidget {
  final String label;

  /// Drawn after [label], a space apart, in the same colour and style: a
  /// tag that fits looks as `Tag('$label $value')` does. Where it does not
  /// fit, the label ends in an ellipsis and the value stays whole, so keep
  /// it short: a number, a score, a unit. The two are read as one, as that
  /// joined text was.
  final String? value;
  final Color? color;
  final Severity? severity;
  final TagVariant variant;

  /// Leading status dot.
  final bool dot;

  /// Leading icon (takes precedence over [dot]).
  final IconData? icon;

  /// Arbitrary leading widget (e.g. a colour swatch); takes precedence over
  /// [icon] and [dot].
  final Widget? leading;

  /// When set, shows a trailing × that calls this — turns the tag into a chip.
  /// The × is announced as the localized "Remove [label]".
  final VoidCallback? onRemove;

  const Tag(
    this.label, {
    super.key,
    this.value,
    this.color,
    this.severity,
    this.variant = TagVariant.soft,
    this.dot = false,
    this.icon,
    this.leading,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final accent = switch (severity) {
      final severity? => severityStyleOf(context, severity).accent,
      null => color,
    };
    final (bg, fg, border) = switch (variant) {
      TagVariant.outline => _outlineColors(colors, accent),
      _ when severity != null => _severityColors(
        severityStyleOf(context, severity!),
      ),
      TagVariant.soft => _softColors(colors, color ?? colors.foregroundMuted),
      TagVariant.solid => _solidColors(colors, color ?? colors.foregroundMuted),
    };

    final removable = onRemove != null;
    final text = context.tagStyle.labelStyleOf(context.type);
    final style = text.copyWith(color: fg);
    final value = this.value;
    final spoken = value == null ? label : '$label $value';
    final labelText = Text(
      label,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
    final radius = BorderRadius.circular(context.radii.radiusPill);
    // The outline is painted over the pill rather than inset around it, so
    // every variant is the same size. A removable chip is 24px tall so its ×
    // keeps a full 24px target, and the pill clips the action's hover fill to
    // its own shape.
    return Container(
      height: removable
          ? IconActionSize.inline.box + textGrowthOf(context, text)
          : null,
      padding: EdgeInsetsDirectional.fromSTEB(
        leading != null || icon != null || dot
            ? AdminSpacing.sm
            : AdminSpacing.md,
        removable ? 0 : AdminSpacing.xxs,
        removable ? 0 : AdminSpacing.md,
        removable ? 0 : AdminSpacing.xxs,
      ),
      clipBehavior: removable ? Clip.antiAlias : Clip.none,
      decoration: BoxDecoration(color: bg, borderRadius: radius),
      foregroundDecoration: border == null
          ? null
          : BoxDecoration(
              borderRadius: radius,
              border: Border.all(color: border),
            ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leading != null) ...[
            leading!,
            const Gap(AdminSpacing.sm),
          ] else if (icon != null) ...[
            Icon(icon, size: context.iconSizes.xs, color: fg),
            const Gap(AdminSpacing.xs),
          ] else if (dot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: fg, shape: BoxShape.circle),
            ),
            const Gap(AdminSpacing.sm),
          ],
          // The value takes its width first and the label what is left, as
          // this row does with the leading mark and the ×. The space is the
          // value's own, so the gap is the one the joined text had.
          Flexible(
            child: value == null
                ? labelText
                : Semantics(
                    label: spoken,
                    excludeSemantics: true,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Flexible(child: labelText),
                        Text(
                          ' $value',
                          maxLines: 1,
                          softWrap: false,
                          style: style,
                        ),
                      ],
                    ),
                  ),
          ),
          if (removable)
            IconAction(
              context.icons.close,
              label: context.adminL10n.removeItem(spoken),
              onPressed: onRemove,
              size: IconActionSize.inline,
              iconSize: context.iconSizes.sm,
              color: fg,
            ),
        ],
      ),
    );
  }

  (Color, Color, Color?) _severityColors(SeverityStyle style) =>
      variant == TagVariant.solid
      ? (style.accent, style.onAccent, null)
      : (style.surface, style.foreground, null);

  /// The surface's fill under the accent's border, the label in the accent
  /// shaded until it reads on the surface; the token border without one.
  static (Color, Color, Color?) _outlineColors(
    AdminPalette colors,
    Color? accent,
  ) => accent == null
      ? (colors.surface, colors.foregroundSecondary, colors.border)
      : (
          colors.surface,
          colors.readableOn(accent, surfaces: [colors.surface]),
          accent,
        );

  /// The accent's status fill, with the accent shaded until it reads on both
  /// that fill and the page.
  static (Color, Color, Color?) _softColors(AdminPalette colors, Color accent) {
    final fill = colors.statusFill(accent);
    return (
      fill,
      colors.readableOn(accent, surfaces: [fill, colors.surface]),
      null,
    );
  }

  static (Color, Color, Color?) _solidColors(
    AdminPalette colors,
    Color accent,
  ) => (
    accent,
    accent == colors.primary ? colors.onPrimary : colors.foregroundOn(accent),
    null,
  );
}
