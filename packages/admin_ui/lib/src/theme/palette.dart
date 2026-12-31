import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import 'contrast.dart';
import 'state_layer.dart';
import 'syntax.dart';

const _white = Color(0xFFFFFFFF);
const _black = Color(0xFF000000);
const _nearBlack = Color(0xFF18181B);
const _transparent = Color(0x00000000);

/// A complete colour palette for the admin UI. One instance per theme; provided
/// to the tree via [AdminTokens] and read through `context.colors`. The shipped
/// palettes live with their themes in `themes/` (e.g. `themes/iris.dart`).
///
/// The required colours are the authored base, named by role: `primary*` for
/// the brand accent, `surface*` and [background] for what things sit on,
/// `foreground*` for text from strongest to faintest, `border*` for lines.
/// Each family's plain name is its main step, and `Subtle`/`Faint` step away
/// from it toward [surface] in both modes. The optional roles ([onPrimary],
/// [primaryText], [controlBorder], …) default to values derived from that
/// base so each pairing meets its WCAG contrast target; a theme authors one
/// only where the derived value is not the look it wants.
@immutable
class const AdminPalette({
  // ── primary ──

  /// The brand accent: primary buttons, selected controls, the focus ring
  /// where it reaches 3:1. As text, use [primaryText].
  required final Color primary,

  /// [primary] a step deeper: the hover fill [primaryHover] derives under
  /// light content.
  required final Color primaryStrong,

  /// A soft [primary] tint: a selected item's fill, the primary container.
  required final Color primarySubtle,

  /// A fainter tint than [primarySubtle], nearer [surface]: an unread row, a
  /// previewed selection.
  required final Color primaryFaint,

  // ── surfaces ──

  /// Cards and inputs, and an overlay the palette gives no fill of its own
  /// ([popoverSurface], [modalSurface], [sheetSurface]): the Material
  /// `ColorScheme.surface`, and the lightest of the page's surfaces in both
  /// modes.
  required final Color surface,

  /// The page and its rails, under [surface] cards.
  required final Color background,

  /// A muted well set off from [surface]: table headers, nested panels. Where
  /// it sits against [background] is the theme's call — between the page and
  /// [surface] in some, a step below the page in others.
  required final Color surfaceMuted,

  // ── text ──

  /// Body text and icons.
  required final Color foreground,

  /// A step quieter than [foreground]: field and section labels, quiet
  /// buttons, secondary icons.
  required final Color foregroundSecondary,

  /// Supporting text — captions, hints, secondary cells — at 4.5:1 on
  /// [surface] and [background].
  required final Color foregroundMuted,

  /// Tertiary glyphs and text quieter than [foregroundMuted], not held to
  /// 4.5:1: inactive handles, empty-state marks, disabled labels. Input hints
  /// use [placeholder].
  required final Color foregroundSubtle,

  /// The quietest step: disabled glyphs, decorative marks and unfilled
  /// tracks.
  required final Color foregroundFaint,

  // ── borders ──

  /// Dividers, card edges and rules. A control's outline is [controlBorder].
  required final Color border,

  /// A fainter rule than [border], nearer [surface]: row rules and nested
  /// separators.
  required final Color borderSubtle,

  // ── status ── (accents for fills, dots and borders; each has a text-safe
  // `*Text` role and an `on*` role for content on it)
  required final Color success,
  required final Color warning,
  required final Color danger,

  /// [warning] as text: 4.5:1 on [surface] and on its status fill.
  required final Color warningText,
  required final Color info,

  // ── marks ──

  /// The fill behind text that a note or comment is anchored to.
  required final Color highlight,

  /// The fill of a field whose value differs from the one it overrides.
  required final Color modifiedFill,

  /// The rule under a tab bar.
  required final Color tabDivider,

  /// The opacities [hoverOverlay], [focusOverlay], [pressedOverlay],
  /// [draggedOverlay] and the primary overlays lay their colour at. The
  /// kit's own by default; the Material palettes set M3's.
  final AdminStateLayer stateLayer = const AdminStateLayer(),

  // authored roles; null means derived (see the getters)
  final Color? _onPrimary,
  final Color? _onDanger,
  final Color? _onSuccess,
  final Color? _onWarning,
  final Color? _onInfo,
  final Color? _primaryText,
  final Color? _dangerText,
  final Color? _successText,
  final Color? _infoText,
  final Color? _primaryHover,
  final Color? _primaryActive,
  final Color? _dangerHover,
  final Color? _dangerActive,
  final Color? _focusRing,
  final Color? _controlBorder,
  final Color? _controlAccent,
  final Color? _placeholder,
  final Color? _scrim,
  final Color? _shadow,
  final List<Color>? _chart,
  final Color? _listHighlight,
  final Color? _separator,
  final Color? _navSelectedFill,
  final Color? _navHoverFill,
  final Color? _navSelectedText,
  final Color? _navIndicator,
  final Color? _tableRowStripe,
  final Color? _tableRowHover,
  final Color? _tableRowSelected,
  final Color? _tableRowSelectedHover,
  final Color? _fieldFill,
  final Color? _fieldFillHover,
  final Color? _fieldRule,
  final Color? _softFill,
  final Color? _onSoft,
  final Color? _neutralFill,
  final Color? _neutralFillHover,
  final Color? _neutralFillActive,
  final Color? _onNeutralFill,
  final Color? _inverseSurface,
  final Color? _onInverseSurface,
  final Color? _popoverSurface,
  final Color? _modalSurface,
  final Color? _sheetSurface,
}) {
  /// Brightness inferred from [surface] — drives the Material [colorScheme]
  /// and lets the same palette shape serve a light or a dark theme.
  Brightness get brightness => ThemeData.estimateBrightnessForColor(surface);

  _DerivedRoles get _derived => _derivedCache[this] ??= _DerivedRoles(this);

  // ── contrast helpers ──

  /// White or near-black (#18181B), whichever has the higher WCAG contrast
  /// against [fill]. The content colour for anything drawn on a solid fill
  /// that has no authored on-colour (a swatch, a peer's avatar colour).
  Color foregroundOn(Color fill) =>
      contrastRatio(_white, fill) >= contrastRatio(_nearBlack, fill)
      ? _white
      : _nearBlack;

  /// [accent] adjusted until it reads as text on every one of [surfaces]
  /// (default [surface] and [background]) at [minContrast]: its HSL lightness
  /// moves, in small steps, toward whichever of black or white contrasts more
  /// with the surfaces (the [foreground] side, for the palette's own
  /// surfaces). Returned unchanged when it already passes; hue and saturation
  /// are kept. Answers are cached per palette, so a widget can ask on every
  /// build.
  Color readableOn(
    Color accent, {
    List<Color>? surfaces,
    double minContrast = 4.5,
  }) {
    final query = _ReadableQuery(
      accent,
      List.unmodifiable(surfaces ?? [surface, background]),
      minContrast,
    );
    final cache = _derived.readable;
    final hit = cache[query];
    if (hit != null) return hit;
    if (cache.length >= _readableCacheLimit) cache.clear();
    return cache[query] = _readable(accent, query.surfaces, minContrast);
  }

  // ── content on fills ──

  /// Content colour on a [primary] fill: authored, or [foregroundOn] it.
  Color get onPrimary => _onPrimary ?? foregroundOn(primary);

  /// Content colour on a [danger] fill.
  Color get onDanger => _onDanger ?? foregroundOn(danger);

  /// Content colour on a [success] fill.
  Color get onSuccess => _onSuccess ?? foregroundOn(success);

  /// Content colour on a [warning] fill.
  Color get onWarning => _onWarning ?? foregroundOn(warning);

  /// Content colour on an [info] fill.
  Color get onInfo => _onInfo ?? foregroundOn(info);

  /// White: content over photos and video, which stays light in every theme.
  /// Pair it with [imageScrim].
  Color get onImage => _white;

  /// A fixed dark wash laid over imagery under [onImage] content.
  Color get imageScrim => _black.withValues(alpha: 0.6);

  // ── text-safe accents ── (4.5:1 on surface, background and the accent's own
  // soft fill; the raw accent stays for fills, dots and borders)

  /// The primary as text or a small glyph: links, selected tab labels, text on
  /// [primarySubtle].
  Color get primaryText => _primaryText ?? _derived.primaryText;

  /// [danger] as text: error captions, soft danger tags.
  Color get dangerText => _dangerText ?? _derived.dangerText;

  /// [success] as text.
  Color get successText => _successText ?? _derived.successText;

  /// [info] as text.
  Color get infoText => _infoText ?? _derived.infoText;

  /// Code and structured-data token colours, each text-safe on [surface] and
  /// [background].
  AdminSyntaxColors get syntax => _derived.syntax;

  // ── interaction & focus ── (interactive surfaces read these instead of
  // hardcoding overlay alphas; the opacities are the [stateLayer]'s)

  /// [foreground] laid over a surface under the pointer, at
  /// [AdminStateLayer.hover].
  Color get hoverOverlay => foreground.withValues(alpha: stateLayer.hover);

  /// [foreground] laid over a control with keyboard focus that shows it as a
  /// wash, at [AdminStateLayer.focus].
  Color get focusOverlay => foreground.withValues(alpha: stateLayer.focus);

  /// [foreground] laid over a pressed control, at [AdminStateLayer.pressed].
  Color get pressedOverlay => foreground.withValues(alpha: stateLayer.pressed);

  /// [foreground] laid over an item being dragged, at
  /// [AdminStateLayer.dragged].
  Color get draggedOverlay => foreground.withValues(alpha: stateLayer.dragged);

  /// Primary-tinted hover / press wash — the *link* affordance (e.g.
  /// breadcrumb crumbs), as opposed to the neutral [hoverOverlay] used by
  /// controls: [primary] at [AdminStateLayer.tintHover] and
  /// [AdminStateLayer.tintPressed], by default a touch stronger than the
  /// neutral pair since a saturated tint reads fainter.
  Color get primaryHoverOverlay =>
      primary.withValues(alpha: stateLayer.tintHover);
  Color get primaryPressedOverlay =>
      primary.withValues(alpha: stateLayer.tintPressed);

  /// The [primary] fill while hovered: authored, or derived by which side
  /// [onPrimary] sits on. Under light content it is [primaryStrong] — unless
  /// [onPrimary] reads worse there than on [primary] and under 4.5:1, in which
  /// case [primary] is shaded one step away from [onPrimary]. Under dark
  /// content (a light primary, as in most dark themes) it is [onPrimary] laid
  /// over [primary] at 8%, Material's hover state layer: a slight darkening —
  /// or, where [primaryActive]'s layer would take [onPrimary] under 4.5:1,
  /// white at 8%, the same small step the other way.
  Color get primaryHover => _primaryHover ?? _derived.primaryHover;

  /// The [primary] fill while pressed: under light content, [primaryHover]'s
  /// step taken once more, as far as [onPrimary] keeps 4.5:1; under dark
  /// content, the [primaryHover] layer at 12%.
  Color get primaryActive => _primaryActive ?? _derived.primaryActive;

  /// The [danger] fill while hovered: under light content, [danger] darkened
  /// by the ratio [primaryStrong] moves [primary]'s lightness; under dark
  /// content, the state layer [primaryHover] takes — [onDanger] over [danger]
  /// at 8%, or white where that would cost [onDanger] its 4.5:1.
  Color get dangerHover => _dangerHover ?? _derived.dangerHover;

  /// The [danger] fill while pressed: two of [dangerHover]'s steps, or its
  /// layer at 12%.
  Color get dangerActive => _dangerActive ?? _derived.dangerActive;

  /// Opaque keyboard-focus ring, at least 3:1 against [surface],
  /// [background] and [fieldFill]: [primary] when it gets there, otherwise
  /// [primaryText]. Width and offset come from `context.focus`.
  Color get focusRing => _focusRing ?? _derived.focusRing;

  /// Boundary of a control that must be found to be used — input outlines,
  /// unchecked checkbox and radio rings, the off switch track — at least 3:1
  /// against [surface] and [background]. [border] stays for dividers and card
  /// edges.
  Color get controlBorder => _controlBorder ?? _derived.controlBorder;

  /// The fill or ring that marks a control as on: a checked Check, a selected
  /// radio, an on Toggle track and a slider's active track and thumb (where
  /// the theme's `AdminSelectionStyle` and `AdminSliderStyle` draw them in
  /// the accent, as all but Carbon's do), a picked calendar day or media
  /// tile, and a field's focused edge where the theme draws it in the accent. At least 3:1 against [surface], [background]
  /// and [fieldFill]: authored, or [primary] when [primary] already reaches
  /// that, otherwise [primary] with its HSL lightness moved (hue kept) until
  /// it does.
  Color get controlAccent => _controlAccent ?? _derived.controlAccent;

  /// Content drawn on a [controlAccent] fill: the check glyph, the on toggle's
  /// knob, the selected radio's centre, a picked day's number. [onPrimary]
  /// while [controlAccent] is [primary], otherwise [foregroundOn] it.
  Color get onControlAccent => _derived.onControlAccent;

  /// The [controlAccent] fill while hovered: [primaryHover] while
  /// [controlAccent] is [primary]. Otherwise it takes the step its own content
  /// asks for, as [primaryHover] does by [onPrimary]. Where [branded] made
  /// [primaryHover] lighter it is a small step, lighter too if
  /// [onControlAccent] still reads on it at 4.5:1. Like [primaryHover], it may
  /// stand nearer [surface] than the rest fill.
  Color get controlAccentHover => _derived.controlAccentHover;

  /// Input placeholder text, at least 4.5:1 on [surface]: [foregroundMuted]
  /// when it gets there, otherwise [foregroundSubtle] darkened (or lightened)
  /// until it does.
  Color get placeholder => _placeholder ?? _derived.placeholder;

  /// Supporting text — captions, SKUs, subtitles, hints — drawn on a tinted
  /// fill: a selected table row or card, a highlighted menu or palette row,
  /// a [surfaceMuted] header. At least 4.5:1 on [surface], [background],
  /// [surfaceMuted], [primarySubtle], [primaryFaint], [listHighlight],
  /// [tableRowSelected], [tableRowSelectedHover] and [hoverOverlay] over
  /// [surface]: [foregroundMuted] where it already reaches that on all of
  /// them, otherwise [foregroundMuted] with its lightness moved until it does.
  Color get foregroundMutedOnTint => _derived.foregroundMutedOnTint;

  /// Modal barrier: black at 45% in light themes, 60% in dark ones — a scrim
  /// always dims, never lightens the page.
  Color get scrim =>
      _scrim ??
      _black.withValues(alpha: brightness == Brightness.dark ? 0.6 : 0.45);

  /// Base colour for drop and drag shadows; callers set the alpha.
  Color get shadow => _shadow ?? _black;

  /// Categorical series colours, at least 8, each at least 3:1 on [surface]
  /// and [background]. Independent of the primary, so a brand swap keeps
  /// charts stable: [copyWith] with a new primary and [branded] keep the
  /// series, and a theme of your own sets one on each of its palettes.
  List<Color> get chart => _chart ?? _derived.chart;

  // ── lists & overlays ──

  /// The neutral hover and keyboard highlight of a row on a [surface]
  /// overlay — menu items, command palette results, notifications, select
  /// options: authored, or [foreground] laid over [surface] at 6% (8% in a
  /// dark theme).
  Color get listHighlight => _listHighlight ?? _derived.listHighlight;

  /// Dividers inside an overlay (menu separators, a palette's header and
  /// footer rules): authored, or whichever of [border] and [borderSubtle]
  /// stands further from [surface].
  Color get separator => _separator ?? _derived.separator;

  // ── navigation ── (a sidebar's items on the [background] rail)

  /// The selected item's fill: authored, or [primarySubtle] — deepened toward
  /// [primary] where it would otherwise stand closer to [background] than
  /// [navHoverFill] does, so selection never reads weaker than hover. On a
  /// light palette it stops at a clear tint: a yellow, which gains next to no
  /// contrast, would go all the way to [primary].
  Color get navSelectedFill => _navSelectedFill ?? _derived.navSelectedFill;

  /// An item's fill under the pointer: authored, or [foreground] laid over
  /// [background] at 5% (8% in a dark theme).
  Color get navHoverFill => _navHoverFill ?? _derived.navHoverFill;

  /// The selected item's label and icon, at least 4.5:1 on [navSelectedFill]:
  /// authored, or [primaryText] adjusted until it reads there.
  Color get navSelectedText => _navSelectedText ?? _derived.navSelectedText;

  /// The bar at the selected item's leading edge; transparent draws none.
  /// Authored, or [primary] adjusted to 3:1 against [background] and
  /// [navSelectedFill].
  Color get navIndicator => _navIndicator ?? _derived.navIndicator;

  // ── tables ── (a data grid's rows on [surface]; the grid paints
  // [tableRowHover] over whichever of the other fills a row has)

  /// The alternate row's fill when a table is striped: authored, or
  /// [foreground] laid over [surface] at 2.5% (3.5% in a dark theme). Opaque
  /// and neutral — a brand never tints it, so a stripe is never mistaken for a
  /// selection.
  Color get tableRowStripe => _tableRowStripe ?? _derived.tableRowStripe;

  /// A translucent wash the table lays over a row under the pointer — over
  /// [surface], [tableRowStripe] or [tableRowSelected] alike, so hover never
  /// hides the fill beneath it: authored, or [foreground] at 4% (6% in a dark
  /// theme).
  Color get tableRowHover => _tableRowHover ?? _derived.tableRowHover;

  /// A selected row's fill, opaque: authored, or [primary] mixed into
  /// [surface] at 10% (18% in a dark theme) — pushed further toward [primary]
  /// where it would otherwise stand closer to [surface] than [tableRowHover]
  /// over [tableRowStripe] does, so selection never reads weaker than a
  /// hovered stripe. On a light palette it stops at a clear tint, as
  /// [navSelectedFill] does.
  Color get tableRowSelected => _tableRowSelected ?? _derived.tableRowSelected;

  /// A selected row under the pointer: authored, or [tableRowHover] laid over
  /// [tableRowSelected].
  Color get tableRowSelectedHover =>
      _tableRowSelectedHover ??
      Color.alphaBlend(tableRowHover, tableRowSelected);

  // ── fields ── (the box of an input or a picker trigger, drawn as the
  // theme's `AdminFieldStyle` says)

  /// A field's fill: authored, or [surface].
  Color get fieldFill => _fieldFill ?? surface;

  /// A filled field's fill under the pointer: authored, or [hoverOverlay]
  /// laid over [fieldFill].
  Color get fieldFillHover =>
      _fieldFillHover ?? Color.alphaBlend(hoverOverlay, fieldFill);

  /// The bottom rule of a filled or underlined field: the edge that marks
  /// it as a field, so at least 3:1 against [fieldFill], [surface] and
  /// [background]. Authored, or [controlBorder] adjusted until it gets there.
  Color get fieldRule => _fieldRule ?? _derived.fieldRule;

  // ── soft and neutral fills ── (a tonal button, a filled neutral one)

  /// A soft, tonal fill: authored, or [primarySubtle]. It follows the brand.
  Color get softFill => _softFill ?? primarySubtle;

  /// Content on [softFill], at least 4.5:1 there: authored, or [primaryText]
  /// adjusted until it reads there. It follows the brand.
  Color get onSoft => _onSoft ?? _derived.onSoft;

  /// A filled neutral control, such as Carbon's secondary button: authored,
  /// or [foregroundSecondary].
  Color get neutralFill => _neutralFill ?? foregroundSecondary;

  /// [neutralFill] under the pointer: authored, or the neutral hover wash
  /// turned around, [surface] laid over [neutralFill] at
  /// [AdminStateLayer.hover], a step toward the page.
  Color get neutralFillHover =>
      _neutralFillHover ??
      Color.alphaBlend(
        surface.withValues(alpha: stateLayer.hover),
        neutralFill,
      );

  /// [neutralFill] pressed: authored, or [surface] laid over [neutralFill] at
  /// [AdminStateLayer.pressed].
  Color get neutralFillActive =>
      _neutralFillActive ??
      Color.alphaBlend(
        surface.withValues(alpha: stateLayer.pressed),
        neutralFill,
      );

  /// Content on [neutralFill], [neutralFillHover] and [neutralFillActive]:
  /// authored, or [foregroundOn] [neutralFill].
  Color get onNeutralFill => _onNeutralFill ?? foregroundOn(neutralFill);

  // ── the inverse surface ── (a tooltip, a stock snack bar)

  /// A small surface drawn against the page's scheme, so it stands out from
  /// whatever it floats over: a tooltip's chip, a stock snack bar. Authored,
  /// or [foreground]. The reference systems give it a tone of its own (M3's
  /// `inverseSurface`, Ant's `colorBgSpotlight`, Fluent's
  /// `colorNeutralBackgroundStatic`, Carbon's `$background-inverse`), and
  /// two of them keep it dark in dark mode. It does not follow the brand.
  Color get inverseSurface => _inverseSurface ?? foreground;

  /// Content on [inverseSurface]: authored; or, where the surface is
  /// authored alone, [foregroundOn] it; or [surface], the page's own card
  /// colour, on the derived one.
  Color get onInverseSurface =>
      _onInverseSurface ??
      (_inverseSurface == null ? surface : foregroundOn(inverseSurface));

  // ── raised surfaces ── (an overlay's own fill, where a design system
  // gives what it lifts off the page a tone of its own)

  /// A popover's fill, and so a menu's, a select's list's, a picker's, a
  /// hover card's, the command palette's and a surface-filled toast's:
  /// authored, or [surface]. M3 fills a menu with `surfaceContainer`, and
  /// Ant's dark algorithm fills everything raised with `colorBgElevated`, a
  /// step lighter than its cards.
  Color get popoverSurface => _popoverSurface ?? surface;

  /// A modal's fill: authored, or [surface]. M3's dialog is
  /// `surfaceContainerHigh`, and shadcn's is `bg-background`, the page's
  /// colour, where its cards and popovers are a step lighter in dark mode.
  Color get modalSurface => _modalSurface ?? surface;

  /// A side sheet's fill: authored, or [modalSurface]. M3's sheets and
  /// drawers are `surfaceContainerLow`, another tone than its dialog's.
  Color get sheetSurface => _sheetSurface ?? modalSurface;

  /// This palette as what stands on a raised surface filled with [fill]
  /// reads it. Its [surface] is [fill], and every role left to derive from
  /// the surface follows: a row's highlight is laid over [fill], a field
  /// left to its default is filled with it, and text held to a contrast on
  /// the surface is held to it on [fill].
  ///
  /// The authored roles are kept, but for those held to a contrast on the
  /// surface ([foregroundMuted], [warningText], an authored [primaryText],
  /// [dangerText], [successText], [infoText], [placeholder], [focusRing],
  /// [controlBorder], [controlAccent], [fieldRule] or [chart]): one that no
  /// longer reaches it on [fill] is moved as [readableOn] moves an accent,
  /// just far enough. The three raised fills are kept as they resolve here,
  /// so a menu opened inside a dialog is still filled as a menu.
  ///
  /// The palette itself where [fill] is its [surface]. Asked of a palette
  /// this method returned, it answers from the palette that one was made
  /// from: a menu's palette is the same inside a dialog as on the page. An
  /// overlay draws its content in this palette; answers are cached, so it
  /// can ask on every build.
  AdminPalette withSurface(Color fill) {
    if (fill == surface) return this;
    final page = _derived.page;
    if (page != null) return page.withSurface(fill);
    final cache = _derived.raised;
    final hit = cache[fill];
    if (hit != null) return hit;
    if (cache.length >= _raisedCacheLimit) cache.clear();

    Color? held(Color? role, double min, [Color? accent]) => role == null
        ? null
        : _readable(role, [
            fill,
            // Its soft fill, as [statusFill] lays it on [fill].
            if (accent != null) Color.lerp(accent, fill, 0.88)!,
          ], min);
    final raised = copyWith(
      surface: fill,
      foregroundMuted: held(foregroundMuted, _textContrast),
      warningText: held(warningText, _textContrast, warning),
      primaryText: held(_primaryText, _textContrast),
      dangerText: held(_dangerText, _textContrast, danger),
      successText: held(_successText, _textContrast, success),
      infoText: held(_infoText, _textContrast, info),
      placeholder: held(_placeholder, _textContrast),
      focusRing: held(_focusRing, _uiContrast),
      controlBorder: held(_controlBorder, _uiContrast),
      controlAccent: held(_controlAccent, _uiContrast),
      fieldRule: held(_fieldRule, _uiContrast),
      chart: _chart == null
          ? null
          : [for (final color in _chart) held(color, _uiContrast)!],
      popoverSurface: popoverSurface,
      modalSurface: modalSurface,
      sheetSurface: sheetSurface,
    );
    raised._derived.page = this;
    return cache[fill] = raised;
  }

  // ── status surfaces ── (soft fill / border derived from a status accent like
  // [success]/[warning]/[danger]/[info], so themes only author the accent)
  Color statusFill(Color accent) => Color.lerp(accent, surface, 0.88)!;
  Color statusBorder(Color accent) => Color.lerp(accent, surface, 0.62)!;

  // ── heat ──

  /// The fill of a heat map's cell at [share] of the strongest, 0 to 1:
  /// [accent], by default the first [chart] colour, laid at an opacity that
  /// rises in proportion to [share]. At 0 it is a faint wash, so a cell
  /// worth nothing still reads as a cell, set apart from one with no value;
  /// at 1 it is as strong as [foreground] text on it keeps 4.5:1 over both
  /// [surface] and [background], so a cell's figure stays [foreground] on
  /// every step. Translucent, it composes over either surface.
  Color heatFill(double share, {Color? accent}) {
    final color = (accent ?? (chart.isEmpty ? primary : chart.first))
        .withValues(alpha: 1);
    final ceiling = _derived.heatCeiling(color);
    final floor = math.min(_heatFloor, ceiling);
    final t = share.isNaN ? 0.0 : share.clamp(0.0, 1.0);
    return color.withValues(alpha: floor + (ceiling - floor) * t);
  }

  /// Material scheme derived from this palette — light or dark per
  /// [brightness]. Every role is set, so stock Material widgets draw from the
  /// palette rather than from Material's fallbacks.
  ColorScheme get colorScheme {
    final dark = brightness == Brightness.dark;
    // Lowest → highest container steps away from the page, toward the text.
    final steps = [surface, background, surfaceMuted]
      ..sort((a, b) {
        final byLuminance = relativeLuminance(b)
            .compareTo(relativeLuminance(a));
        return dark ? -byLuminance : byLuminance;
      });
    return ColorScheme(
      brightness: brightness,
      primary: primary,
      onPrimary: onPrimary,
      primaryContainer: primarySubtle,
      onPrimaryContainer: primaryText,
      secondary: primary,
      onSecondary: onPrimary,
      // What a stock tonal button, a selected chip and a navigation bar's
      // indicator are filled with: the soft fill, as the kit's soft button.
      secondaryContainer: softFill,
      onSecondaryContainer: onSoft,
      tertiary: info,
      onTertiary: onInfo,
      tertiaryContainer: statusFill(info),
      onTertiaryContainer: infoText,
      error: danger,
      onError: onDanger,
      errorContainer: statusFill(danger),
      onErrorContainer: dangerText,
      surface: surface,
      onSurface: foreground,
      onSurfaceVariant: foregroundMuted,
      surfaceDim: dark ? steps.first : steps.last,
      surfaceBright: dark ? steps.last : steps.first,
      surfaceContainerLowest: steps[0],
      surfaceContainerLow: Color.lerp(steps[0], steps[1], 0.5),
      surfaceContainer: steps[1],
      surfaceContainerHigh: Color.lerp(steps[1], steps[2], 0.5),
      surfaceContainerHighest: steps[2],
      outline: controlBorder,
      outlineVariant: border,
      shadow: shadow,
      scrim: scrim,
      inverseSurface: inverseSurface,
      onInverseSurface: onInverseSurface,
      inversePrimary: readableOn(primary, surfaces: [inverseSurface]),
      surfaceTint: _transparent,
    );
  }

  AdminPalette copyWith({
    Color? primary,
    Color? primaryStrong,
    Color? primarySubtle,
    Color? primaryFaint,
    Color? surface,
    Color? background,
    Color? surfaceMuted,
    Color? foreground,
    Color? foregroundSecondary,
    Color? foregroundMuted,
    Color? foregroundSubtle,
    Color? foregroundFaint,
    Color? border,
    Color? borderSubtle,
    Color? success,
    Color? warning,
    Color? danger,
    Color? warningText,
    Color? info,
    Color? highlight,
    Color? modifiedFill,
    Color? tabDivider,
    AdminStateLayer? stateLayer,
    Color? onPrimary,
    Color? onDanger,
    Color? onSuccess,
    Color? onWarning,
    Color? onInfo,
    Color? primaryText,
    Color? dangerText,
    Color? successText,
    Color? infoText,
    Color? primaryHover,
    Color? primaryActive,
    Color? dangerHover,
    Color? dangerActive,
    Color? focusRing,
    Color? controlBorder,
    Color? controlAccent,
    Color? placeholder,
    Color? scrim,
    Color? shadow,
    List<Color>? chart,
    Color? listHighlight,
    Color? separator,
    Color? navSelectedFill,
    Color? navHoverFill,
    Color? navSelectedText,
    Color? navIndicator,
    Color? tableRowStripe,
    Color? tableRowHover,
    Color? tableRowSelected,
    Color? tableRowSelectedHover,
    Color? fieldFill,
    Color? fieldFillHover,
    Color? fieldRule,
    Color? softFill,
    Color? onSoft,
    Color? neutralFill,
    Color? neutralFillHover,
    Color? neutralFillActive,
    Color? onNeutralFill,
    Color? inverseSurface,
    Color? onInverseSurface,
    Color? popoverSurface,
    Color? modalSurface,
    Color? sheetSurface,
  }) {
    return AdminPalette(
      primary: primary ?? this.primary,
      primaryStrong: primaryStrong ?? this.primaryStrong,
      primarySubtle: primarySubtle ?? this.primarySubtle,
      primaryFaint: primaryFaint ?? this.primaryFaint,
      surface: surface ?? this.surface,
      background: background ?? this.background,
      surfaceMuted: surfaceMuted ?? this.surfaceMuted,
      foreground: foreground ?? this.foreground,
      foregroundSecondary: foregroundSecondary ?? this.foregroundSecondary,
      foregroundMuted: foregroundMuted ?? this.foregroundMuted,
      foregroundSubtle: foregroundSubtle ?? this.foregroundSubtle,
      foregroundFaint: foregroundFaint ?? this.foregroundFaint,
      border: border ?? this.border,
      borderSubtle: borderSubtle ?? this.borderSubtle,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      danger: danger ?? this.danger,
      warningText: warningText ?? this.warningText,
      info: info ?? this.info,
      highlight: highlight ?? this.highlight,
      modifiedFill: modifiedFill ?? this.modifiedFill,
      tabDivider: tabDivider ?? this.tabDivider,
      stateLayer: stateLayer ?? this.stateLayer,
      onPrimary: onPrimary ?? _onPrimary,
      onDanger: onDanger ?? _onDanger,
      onSuccess: onSuccess ?? _onSuccess,
      onWarning: onWarning ?? _onWarning,
      onInfo: onInfo ?? _onInfo,
      primaryText: primaryText ?? _primaryText,
      dangerText: dangerText ?? _dangerText,
      successText: successText ?? _successText,
      infoText: infoText ?? _infoText,
      primaryHover: primaryHover ?? _primaryHover,
      primaryActive: primaryActive ?? _primaryActive,
      dangerHover: dangerHover ?? _dangerHover,
      dangerActive: dangerActive ?? _dangerActive,
      focusRing: focusRing ?? _focusRing,
      controlBorder: controlBorder ?? _controlBorder,
      controlAccent: controlAccent ?? _controlAccent,
      placeholder: placeholder ?? _placeholder,
      scrim: scrim ?? _scrim,
      shadow: shadow ?? _shadow,
      chart: chart ?? _chart,
      listHighlight: listHighlight ?? _listHighlight,
      separator: separator ?? _separator,
      navSelectedFill: navSelectedFill ?? _navSelectedFill,
      navHoverFill: navHoverFill ?? _navHoverFill,
      navSelectedText: navSelectedText ?? _navSelectedText,
      navIndicator: navIndicator ?? _navIndicator,
      tableRowStripe: tableRowStripe ?? _tableRowStripe,
      tableRowHover: tableRowHover ?? _tableRowHover,
      tableRowSelected: tableRowSelected ?? _tableRowSelected,
      tableRowSelectedHover: tableRowSelectedHover ?? _tableRowSelectedHover,
      fieldFill: fieldFill ?? _fieldFill,
      fieldFillHover: fieldFillHover ?? _fieldFillHover,
      fieldRule: fieldRule ?? _fieldRule,
      softFill: softFill ?? _softFill,
      onSoft: onSoft ?? _onSoft,
      neutralFill: neutralFill ?? _neutralFill,
      neutralFillHover: neutralFillHover ?? _neutralFillHover,
      neutralFillActive: neutralFillActive ?? _neutralFillActive,
      onNeutralFill: onNeutralFill ?? _onNeutralFill,
      inverseSurface: inverseSurface ?? _inverseSurface,
      onInverseSurface: onInverseSurface ?? _onInverseSurface,
      popoverSurface: popoverSurface ?? _popoverSurface,
      modalSurface: modalSurface ?? _modalSurface,
      sheetSurface: sheetSurface ?? _sheetSurface,
    );
  }

  /// Interpolates every colour. An optional role that neither side authored
  /// stays derived; otherwise the two resolved values are interpolated.
  static AdminPalette lerp(AdminPalette a, AdminPalette b, double t) {
    Color c(Color x, Color y) => Color.lerp(x, y, t)!;
    Color? o(Color? x, Color? y, Color resolvedX, Color resolvedY) =>
        x == null && y == null ? null : c(resolvedX, resolvedY);
    List<Color>? chart() {
      if (a._chart == null && b._chart == null) return null;
      final (x, y) = (a.chart, b.chart);
      return [
        for (var i = 0; i < (t < 0.5 ? x.length : y.length); i++)
          c(x[i % x.length], y[i % y.length]),
      ];
    }

    return AdminPalette(
      primary: c(a.primary, b.primary),
      primaryStrong: c(a.primaryStrong, b.primaryStrong),
      primarySubtle: c(a.primarySubtle, b.primarySubtle),
      primaryFaint: c(a.primaryFaint, b.primaryFaint),
      surface: c(a.surface, b.surface),
      background: c(a.background, b.background),
      surfaceMuted: c(a.surfaceMuted, b.surfaceMuted),
      foreground: c(a.foreground, b.foreground),
      foregroundSecondary: c(a.foregroundSecondary, b.foregroundSecondary),
      foregroundMuted: c(a.foregroundMuted, b.foregroundMuted),
      foregroundSubtle: c(a.foregroundSubtle, b.foregroundSubtle),
      foregroundFaint: c(a.foregroundFaint, b.foregroundFaint),
      border: c(a.border, b.border),
      borderSubtle: c(a.borderSubtle, b.borderSubtle),
      success: c(a.success, b.success),
      warning: c(a.warning, b.warning),
      danger: c(a.danger, b.danger),
      warningText: c(a.warningText, b.warningText),
      info: c(a.info, b.info),
      highlight: c(a.highlight, b.highlight),
      modifiedFill: c(a.modifiedFill, b.modifiedFill),
      tabDivider: c(a.tabDivider, b.tabDivider),
      stateLayer: AdminStateLayer.lerp(a.stateLayer, b.stateLayer, t),
      onPrimary: o(a._onPrimary, b._onPrimary, a.onPrimary, b.onPrimary),
      onDanger: o(a._onDanger, b._onDanger, a.onDanger, b.onDanger),
      onSuccess: o(a._onSuccess, b._onSuccess, a.onSuccess, b.onSuccess),
      onWarning: o(a._onWarning, b._onWarning, a.onWarning, b.onWarning),
      onInfo: o(a._onInfo, b._onInfo, a.onInfo, b.onInfo),
      primaryText: o(
        a._primaryText,
        b._primaryText,
        a.primaryText,
        b.primaryText,
      ),
      dangerText: o(a._dangerText, b._dangerText, a.dangerText, b.dangerText),
      successText: o(
        a._successText,
        b._successText,
        a.successText,
        b.successText,
      ),
      infoText: o(a._infoText, b._infoText, a.infoText, b.infoText),
      primaryHover: o(
        a._primaryHover,
        b._primaryHover,
        a.primaryHover,
        b.primaryHover,
      ),
      primaryActive: o(
        a._primaryActive,
        b._primaryActive,
        a.primaryActive,
        b.primaryActive,
      ),
      dangerHover: o(
        a._dangerHover,
        b._dangerHover,
        a.dangerHover,
        b.dangerHover,
      ),
      dangerActive: o(
        a._dangerActive,
        b._dangerActive,
        a.dangerActive,
        b.dangerActive,
      ),
      focusRing: o(a._focusRing, b._focusRing, a.focusRing, b.focusRing),
      controlBorder: o(
        a._controlBorder,
        b._controlBorder,
        a.controlBorder,
        b.controlBorder,
      ),
      controlAccent: o(
        a._controlAccent,
        b._controlAccent,
        a.controlAccent,
        b.controlAccent,
      ),
      placeholder: o(
        a._placeholder,
        b._placeholder,
        a.placeholder,
        b.placeholder,
      ),
      scrim: o(a._scrim, b._scrim, a.scrim, b.scrim),
      shadow: o(a._shadow, b._shadow, a.shadow, b.shadow),
      chart: chart(),
      listHighlight: o(
        a._listHighlight,
        b._listHighlight,
        a.listHighlight,
        b.listHighlight,
      ),
      separator: o(a._separator, b._separator, a.separator, b.separator),
      navSelectedFill: o(
        a._navSelectedFill,
        b._navSelectedFill,
        a.navSelectedFill,
        b.navSelectedFill,
      ),
      navHoverFill: o(
        a._navHoverFill,
        b._navHoverFill,
        a.navHoverFill,
        b.navHoverFill,
      ),
      navSelectedText: o(
        a._navSelectedText,
        b._navSelectedText,
        a.navSelectedText,
        b.navSelectedText,
      ),
      navIndicator: o(
        a._navIndicator,
        b._navIndicator,
        a.navIndicator,
        b.navIndicator,
      ),
      tableRowStripe: o(
        a._tableRowStripe,
        b._tableRowStripe,
        a.tableRowStripe,
        b.tableRowStripe,
      ),
      tableRowHover: o(
        a._tableRowHover,
        b._tableRowHover,
        a.tableRowHover,
        b.tableRowHover,
      ),
      tableRowSelected: o(
        a._tableRowSelected,
        b._tableRowSelected,
        a.tableRowSelected,
        b.tableRowSelected,
      ),
      tableRowSelectedHover: o(
        a._tableRowSelectedHover,
        b._tableRowSelectedHover,
        a.tableRowSelectedHover,
        b.tableRowSelectedHover,
      ),
      fieldFill: o(a._fieldFill, b._fieldFill, a.fieldFill, b.fieldFill),
      fieldFillHover: o(
        a._fieldFillHover,
        b._fieldFillHover,
        a.fieldFillHover,
        b.fieldFillHover,
      ),
      fieldRule: o(a._fieldRule, b._fieldRule, a.fieldRule, b.fieldRule),
      softFill: o(a._softFill, b._softFill, a.softFill, b.softFill),
      onSoft: o(a._onSoft, b._onSoft, a.onSoft, b.onSoft),
      neutralFill: o(
        a._neutralFill,
        b._neutralFill,
        a.neutralFill,
        b.neutralFill,
      ),
      neutralFillHover: o(
        a._neutralFillHover,
        b._neutralFillHover,
        a.neutralFillHover,
        b.neutralFillHover,
      ),
      neutralFillActive: o(
        a._neutralFillActive,
        b._neutralFillActive,
        a.neutralFillActive,
        b.neutralFillActive,
      ),
      onNeutralFill: o(
        a._onNeutralFill,
        b._onNeutralFill,
        a.onNeutralFill,
        b.onNeutralFill,
      ),
      inverseSurface: o(
        a._inverseSurface,
        b._inverseSurface,
        a.inverseSurface,
        b.inverseSurface,
      ),
      onInverseSurface: o(
        a._onInverseSurface,
        b._onInverseSurface,
        a.onInverseSurface,
        b.onInverseSurface,
      ),
      popoverSurface: o(
        a._popoverSurface,
        b._popoverSurface,
        a.popoverSurface,
        b.popoverSurface,
      ),
      modalSurface: o(
        a._modalSurface,
        b._modalSurface,
        a.modalSurface,
        b.modalSurface,
      ),
      sheetSurface: o(
        a._sheetSurface,
        b._sheetSurface,
        a.sheetSurface,
        b.sheetSurface,
      ),
    );
  }

  /// Returns this palette rebranded with [seed] as the primary colour. Use it
  /// to brand any theme for a client by swapping just the accent.
  ///
  /// The seed's lightness is nudged, minimally, until white or near-black
  /// reads on it at 4.5:1, so the primary fill is AA for any seed. On a dark
  /// palette an opaque seed is then lifted, its hue kept, until the fill also
  /// stands off every surface a button lies on ([background], [surface],
  /// [popoverSurface], [modalSurface] and [sheetSurface]) by the contrast this
  /// palette's own [primary] has with it, 2.5:1 at most. The nearer the seed
  /// is to a grey, the less of its saturation the fill keeps: black becomes a
  /// grey. Where nothing lighter does both, the text reads.
  ///
  /// On a light palette an opaque seed so pale that its button would be lost
  /// on one of those surfaces is made darker in the same way, until the fill
  /// looks as unlike each of them as a light grey (`#CDCDCD`) looks unlike
  /// white, or as this palette's own [primary] does where that is less: white
  /// becomes a grey, and a cream a light yellow. Hue counts as well as
  /// lightness, so a bright yellow or a cyan is kept, though its contrast with
  /// white is low. A translucent seed is neither lifted nor made darker.
  ///
  /// A lifted fill has a [primaryHover] and a [primaryActive] of its own, one
  /// and two small steps lighter, or darker where its text would not read on
  /// the lighter ones, so a button does not merge with its card under the
  /// pointer either. So has an opaque seed that needs no lift, where the
  /// pressed fill it derives would stand off one of those surfaces by less
  /// than 1.6:1, or than this palette's own [primary] does, and the small
  /// steps would not. A [copyWith] of the [primary] alone keeps these two
  /// fills: to change the colour again, call [branded] again.
  ///
  /// [primaryStrong] is recomputed from the fill, [primarySubtle] and
  /// [primaryFaint] tint it toward this palette's own [surface] (dark tints in
  /// a dark theme), and the authored primary-derived roles ([onPrimary],
  /// [primaryText], [primaryHover], [primaryActive], [focusRing],
  /// [controlAccent]) are dropped so they re-derive from the seed, as is a
  /// [navIndicator] that draws a bar, and the table selection
  /// ([tableRowSelected], [tableRowSelectedHover]), so the selected item
  /// takes the brand. The navigation selection keeps its anatomy in the
  /// brand's colour: a selection filled with the primary itself (Ant's dark
  /// sider) is filled with the seed under its readable on-colour; a neutral
  /// one (Carbon's `$layer-selected`, Fluent's subtle fill, shadcn's
  /// `--sidebar-accent`) is kept, the indicator carrying the brand; a tinted
  /// one ([navSelectedFill], [navSelectedText]) re-derives from the brand's
  /// tint. The neutral [navHoverFill], [listHighlight], [separator],
  /// [tableRowStripe] and [tableRowHover] are kept, as is a transparent
  /// [navIndicator]. The soft fill ([softFill], [onSoft]) re-derives from
  /// the brand's tint; the field roles ([fieldFill], [fieldFillHover],
  /// [fieldRule]), the neutral fill ([neutralFill] and its states,
  /// [onNeutralFill]), the inverse surface ([inverseSurface],
  /// [onInverseSurface]) and the raised fills ([popoverSurface],
  /// [modalSurface], [sheetSurface]) are kept. [chart] is kept: charts don't
  /// follow the brand. So is the [stateLayer].
  AdminPalette branded(Color seed) {
    final (fill, :lifted) = _brandFill(seed);
    final branded = _withPrimary(fill);
    // On a light palette the usual steps of a pale fill go away from the page.
    if (brightness == Brightness.light || !lifted && seed.a < 1) return branded;
    final (hover, pressed) = _smallSteps(fill);
    final standsOff = _standsOff(_pressedContrast);
    return lifted || !standsOff(branded.primaryActive) && standsOff(pressed)
        ? branded.copyWith(primaryHover: hover, primaryActive: pressed)
        : branded;
  }

  /// This palette with [fill] as its [primary], and what follows from it.
  AdminPalette _withPrimary(Color fill) {
    final dark = brightness == Brightness.dark;
    final selection = _navSelectedFill;
    final (Color? navFill, Color? navText) = switch (selection) {
      null => (null, null),
      _ when contrastRatio(selection, primary) < _sameColour => (
        fill,
        foregroundOn(fill),
      ),
      _ when _isNeutral(selection) => (selection, _navSelectedText),
      _ => (null, null),
    };
    return AdminPalette(
      primary: fill,
      primaryStrong: _shadeAway(fill, foregroundOn(fill), _stateStep),
      primarySubtle: Color.lerp(fill, surface, dark ? 0.80 : 0.88)!,
      primaryFaint: Color.lerp(fill, surface, dark ? 0.88 : 0.94)!,
      surface: surface,
      background: background,
      surfaceMuted: surfaceMuted,
      foreground: foreground,
      foregroundSecondary: foregroundSecondary,
      foregroundMuted: foregroundMuted,
      foregroundSubtle: foregroundSubtle,
      foregroundFaint: foregroundFaint,
      border: border,
      borderSubtle: borderSubtle,
      success: success,
      warning: warning,
      danger: danger,
      warningText: warningText,
      info: info,
      highlight: highlight,
      modifiedFill: modifiedFill,
      tabDivider: tabDivider,
      stateLayer: stateLayer,
      onDanger: _onDanger,
      onSuccess: _onSuccess,
      onWarning: _onWarning,
      onInfo: _onInfo,
      dangerText: _dangerText,
      successText: _successText,
      infoText: _infoText,
      dangerHover: _dangerHover,
      dangerActive: _dangerActive,
      controlBorder: _controlBorder,
      placeholder: _placeholder,
      scrim: _scrim,
      shadow: _shadow,
      chart: _chart,
      listHighlight: _listHighlight,
      separator: _separator,
      navSelectedFill: navFill,
      navHoverFill: _navHoverFill,
      navSelectedText: navText,
      navIndicator: _navIndicator?.a == 0 ? _navIndicator : null,
      tableRowStripe: _tableRowStripe,
      tableRowHover: _tableRowHover,
      fieldFill: _fieldFill,
      fieldFillHover: _fieldFillHover,
      fieldRule: _fieldRule,
      neutralFill: _neutralFill,
      neutralFillHover: _neutralFillHover,
      neutralFillActive: _neutralFillActive,
      onNeutralFill: _onNeutralFill,
      inverseSurface: _inverseSurface,
      onInverseSurface: _onInverseSurface,
      popoverSurface: _popoverSurface,
      modalSurface: _modalSurface,
      sheetSurface: _sheetSurface,
    );
  }

  /// [seed] with its lightness moved the least distance, either way, that lets
  /// [foregroundOn] reach 4.5:1 on it. An opaque one is then `lifted` until it
  /// also stands off the surfaces a button lies on: lighter on a dark palette,
  /// never darker, and darker on a light one, never lighter. Where nothing that
  /// way does both, it is not.
  (Color, {bool lifted}) _brandFill(Color seed) {
    bool reads(Color c) => contrastRatio(foregroundOn(c), c) >= _textContrast;
    final hsl = HSLColor.fromColor(seed);
    final readable = reads(seed) ? seed : _nearestLightness(hsl, reads) ?? seed;
    if (seed.a < 1) return (readable, lifted: false);

    final dark = brightness == Brightness.dark;
    final standsOff = dark
        ? _standsOff(_fillContrast)
        : _standsOff(_fillDifference, by: _difference);
    if (standsOff(readable)) return (readable, lifted: false);

    // Near black or white, one step of one channel is a full saturation, so
    // what a seed keeps of it grows with its tint. Near white the channels lie
    // close together, more so in a purple than in a yellow, and Oklab tells a
    // tint from a grey better than their spread.
    final kept =
        0.05 +
        (dark
            ? 8 * math.max(0, _spread(seed) - _neutralSpread)
            : 45 * math.max(0, _chroma(seed) - _neutralChroma));
    final lifted = _nearestLightness(
      hsl.withSaturation(math.min(hsl.saturation, kept)),
      (c) => standsOff(c) && reads(c),
      ways: [dark ? 1 : -1],
    );
    return (lifted ?? readable, lifted: lifted != null);
  }

  /// Whether a fill stands off every surface a button lies on, as [by] measures
  /// it: as far as [primary] does, [most] at most. A dark surface of a light
  /// palette does not count: a fill goes no lighter there, and a dark seed
  /// would turn black.
  bool Function(Color fill) _standsOff(
    double most, {
    double Function(Color fill, Color under) by = contrastRatio,
  }) {
    final card = Color.alphaBlend(surface, background);
    final floors = [
      for (final under in {
        background,
        card,
        // As a translucent one shows, over the page and over a card.
        for (final raised in [popoverSurface, modalSurface, sheetSurface])
          for (final under in [background, card])
            Color.alphaBlend(raised, under),
      })
        if (brightness == Brightness.dark || _isLight(under))
          (under, math.min(most, by(primary, under))),
    ];
    return (fill) => floors.every((f) => by(fill, f.$1) >= f.$2);
  }

  /// The hovered and pressed fills of [fill], where the shade other fills take
  /// under light content would send it back into its card. It steps lighter,
  /// or, where its text would not read on the lighter pressed fill, darker by
  /// as little.
  (Color, Color) _smallSteps(Color fill) {
    final pressed = _stepped(fill, _smallPressed, lighter: true);
    final lighter =
        pressed != null &&
        contrastRatio(foregroundOn(fill), pressed) >= _textContrast;
    return (
      _stepped(fill, _smallHover, lighter: lighter)!,
      _stepped(fill, _smallPressed, lighter: lighter)!,
    );
  }

  /// The authored colours, in declaration order: the required roles, then the
  /// optional roles (null where left to derive). [chart] is compared apart.
  List<Color?> get _authored => [
    primary,
    primaryStrong,
    primarySubtle,
    primaryFaint,
    surface,
    background,
    surfaceMuted,
    foreground,
    foregroundSecondary,
    foregroundMuted,
    foregroundSubtle,
    foregroundFaint,
    border,
    borderSubtle,
    success,
    warning,
    danger,
    warningText,
    info,
    highlight,
    modifiedFill,
    tabDivider,
    _onPrimary,
    _onDanger,
    _onSuccess,
    _onWarning,
    _onInfo,
    _primaryText,
    _dangerText,
    _successText,
    _infoText,
    _primaryHover,
    _primaryActive,
    _dangerHover,
    _dangerActive,
    _focusRing,
    _controlBorder,
    _controlAccent,
    _placeholder,
    _scrim,
    _shadow,
    _listHighlight,
    _separator,
    _navSelectedFill,
    _navHoverFill,
    _navSelectedText,
    _navIndicator,
    _tableRowStripe,
    _tableRowHover,
    _tableRowSelected,
    _tableRowSelectedHover,
    _fieldFill,
    _fieldFillHover,
    _fieldRule,
    _softFill,
    _onSoft,
    _neutralFill,
    _neutralFillHover,
    _neutralFillActive,
    _onNeutralFill,
    _inverseSurface,
    _onInverseSurface,
    _popoverSurface,
    _modalSurface,
    _sheetSurface,
  ];

  /// Two palettes are equal when they author the same colours: the same
  /// required roles, the same optional roles (and chart) set to the same
  /// values, and the same [stateLayer]. The derived roles follow from those,
  /// so they are not compared.
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AdminPalette &&
          listEquals(other._authored, _authored) &&
          listEquals(other._chart, _chart) &&
          other.stateLayer == stateLayer;

  @override
  int get hashCode => Object.hash(
    Object.hashAll(_authored),
    _chart == null ? null : Object.hashAll(_chart),
    stateLayer,
  );
}

const _textContrast = 4.5;
const _uiContrast = 3.0;

/// The contrast [AdminPalette.branded] gives a fill with the surfaces of a
/// dark palette, where the palette's own primary has as much.
const _fillContrast = 2.5;

/// The same for the pressed fill of a seed that needs no lift: a little less
/// than the kit's accents have on every dark page, so they keep their steps.
const _pressedContrast = 1.6;

/// The [_difference] that a fill has with the surfaces of a light palette.
/// Contrast alone would turn a bright yellow, plain to see on white, to
/// mustard.
const _fillDifference = 0.15;

/// The opacity [AdminPalette.heatFill] lays its accent at for a share of 0.
const _heatFloor = 0.06;

/// Under this contrast two colours read as one: a selection filled with the
/// primary itself.
const _sameColour = 1.1;

/// Whether [color] is a grey: its channels within a few steps of each other,
/// with no hue a brand would recolour.
bool _isNeutral(Color color) => _spread(color) < _neutralSpread;
const _neutralSpread = 0.04;

/// The [_chroma] under which a colour near white is a grey.
const _neutralChroma = 0.004;

bool _isLight(Color color) =>
    ThemeData.estimateBrightnessForColor(color) == Brightness.light;

/// How far apart [color]'s channels are, from 0, a grey, to 1.
double _spread(Color color) {
  final channels = [color.r, color.g, color.b];
  return channels.reduce(math.max) - channels.reduce(math.min);
}

const _stateStep = 0.07;

/// The contrast that the hovered and the pressed fill have with the one at
/// rest, in the small steps [AdminPalette.branded] gives a dark fill.
const _smallHover = 1.15;
const _smallPressed = 1.28;

/// How much further from the page a selected table row stands than a hovered
/// stripe, as a contrast ratio: enough that the two never read as one. On a
/// light palette a tint that differs by its hue needs no such lead.
const _selectionLead = 1.04;

/// The most [_difference] a selection's tint is given with the surface of a
/// light palette: what the tint of a blue, a red or a green has at the contrast
/// it is given, and a little more.
const _tintDifference = 0.08;

/// How much further that is than a hovered fill, where an app's own hover is
/// strong: a grey brand has no hue to tell the two apart.
const _tintLead = 1.25;

/// Material's hover and pressed state-layer opacities.
const _hoverLayer = 0.08;
const _pressedLayer = 0.12;

/// Designed categorical fallbacks, ordered so neighbours differ in hue and
/// warmth. Each entry is still lifted to 3:1 against the palette's surfaces.
const _chartLight = [
  Color(0xFF2563EB),
  Color(0xFFEA580C),
  Color(0xFF0D9488),
  Color(0xFFE11D48),
  Color(0xFF7C3AED),
  Color(0xFF16A34A),
  Color(0xFFC026D3),
  Color(0xFFB45309),
];
const _chartDark = [
  Color(0xFF60A5FA),
  Color(0xFFFB923C),
  Color(0xFF2DD4BF),
  Color(0xFFFB7185),
  Color(0xFFA78BFA),
  Color(0xFF4ADE80),
  Color(0xFFE879F9),
  Color(0xFFFBBF24),
];

final _derivedCache = Expando<_DerivedRoles>('AdminPalette derived roles');

/// Cached [AdminPalette.readableOn] answers kept per palette before the cache
/// starts over — well above what a theme's own roles and widgets ask, so only
/// a stream of arbitrary colours (a picker being dragged) ever resets it.
const _readableCacheLimit = 512;

/// [AdminPalette.withSurface] palettes kept per palette before the cache
/// starts over: a theme has three raised fills at most, and a panel's strips
/// ask for one more, [AdminPalette.surfaceMuted].
const _raisedCacheLimit = 8;

/// One [AdminPalette.readableOn] question, compared by value.
@immutable
class const _ReadableQuery(
  final Color accent,
  final List<Color> surfaces,
  final double minContrast,
) {
  @override
  bool operator ==(Object other) =>
      other is _ReadableQuery &&
      other.accent == accent &&
      other.minContrast == minContrast &&
      listEquals(other.surfaces, surfaces);

  @override
  int get hashCode =>
      Object.hash(accent, minContrast, Object.hashAll(surfaces));
}

/// The derived roles that take a search to compute, worked out once per
/// palette instance.
class _DerivedRoles(final AdminPalette p) {
  final readable = <_ReadableQuery, Color>{};

  /// [AdminPalette.withSurface]'s answers, by fill.
  final raised = <Color, AdminPalette>{};

  /// The palette [AdminPalette.withSurface] made this one from, if it did.
  AdminPalette? page;
  final _heatCeilings = <Color, double>{};

  /// The strongest opacity [AdminPalette.heatFill] lays opaque [accent] at:
  /// the highest at which [AdminPalette.foreground] keeps 4.5:1 on it over
  /// both the surface and the background.
  double heatCeiling(Color accent) => _heatCeilings[accent] ??= () {
    bool reads(double alpha) {
      final wash = accent.withValues(alpha: alpha);
      return _worst(p.foreground, [
            Color.alphaBlend(wash, p.surface),
            Color.alphaBlend(wash, p.background),
          ]) >=
          _textContrast;
    }

    if (reads(1)) return 1.0;
    var (lo, hi) = (0.0, 1.0);
    for (var i = 0; i < 12; i++) {
      final mid = (lo + hi) / 2;
      if (reads(mid)) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    return lo;
  }();

  late final Color primaryText = p.readableOn(
    p.primary,
    surfaces: [p.surface, p.background, p.primarySubtle],
  );
  late final Color dangerText = _statusText(p.danger);
  late final Color successText = _statusText(p.success);
  late final Color infoText = _statusText(p.info);

  Color _statusText(Color accent) => p.readableOn(
    accent,
    surfaces: [p.surface, p.background, p.statusFill(accent)],
  );

  late final Color focusRing =
      _worst(p.primary, [p.surface, p.background, p.fieldFill]) >= _uiContrast
      ? p.primary
      : p.primaryText;

  late final Color controlBorder = _search(
    p.border,
    (t) => Color.lerp(p.border, p.foreground, t)!,
    [p.surface, p.background],
    _uiContrast,
  );

  late final Color controlAccent = p.readableOn(
    p.primary,
    surfaces: [p.surface, p.background, p.fieldFill],
    minContrast: _uiContrast,
  );

  late final Color onControlAccent = p.controlAccent == p.primary
      ? p.onPrimary
      : p.foregroundOn(p.controlAccent);

  late final Color controlAccentHover = p.controlAccent == p.primary
      ? p.primaryHover
      : _StateLayer.under(
              p.controlAccent,
              p.onControlAccent,
            )?.at(_hoverLayer) ??
            _controlAccentHoverStep();

  /// The step the accent takes under light content: where
  /// [AdminPalette.branded] made the button lighter, as small and lighter too,
  /// or darker if its content would not read there.
  Color _controlAccentHoverStep() {
    final AdminPalette(:primary, :primaryHover, :controlAccent) = p;
    if (primaryHover != _stepped(primary, _smallHover, lighter: true)) {
      return _shadeAway(controlAccent, p.onControlAccent, _stateStep);
    }
    final lighter = _stepped(controlAccent, _smallHover, lighter: true);
    return lighter != null &&
            contrastRatio(p.onControlAccent, lighter) >= _textContrast
        ? lighter
        : _stepped(controlAccent, _smallHover, lighter: false)!;
  }

  late final Color placeholder =
      contrastRatio(p.foregroundMuted, p.surface) >= _textContrast
      ? p.foregroundMuted
      : p.readableOn(p.foregroundSubtle, surfaces: [p.surface]);

  late final Color foregroundMutedOnTint = p.readableOn(
    p.foregroundMuted,
    surfaces: [
      p.surface,
      p.background,
      p.surfaceMuted,
      p.primarySubtle,
      p.primaryFaint,
      p.listHighlight,
      p.tableRowSelected,
      p.tableRowSelectedHover,
      Color.alphaBlend(p.hoverOverlay, p.surface),
    ],
  );

  late final _StateLayer? _primaryLayer = _StateLayer.under(
    p.primary,
    p.onPrimary,
  );

  late final Color primaryHover =
      _primaryLayer?.at(_hoverLayer) ??
      (contrastRatio(p.onPrimary, p.primaryStrong) >=
              math.min(_textContrast, contrastRatio(p.onPrimary, p.primary))
          ? p.primaryStrong
          : _shadeAway(p.primary, p.onPrimary, _stateStep));

  late final Color primaryActive =
      _primaryLayer?.at(_pressedLayer) ?? _primaryActiveStep();

  Color _primaryActiveStep() {
    final rest = HSLColor.fromColor(p.primary).lightness;
    final hover = HSLColor.fromColor(p.primaryHover);
    final delta = hover.lightness - rest;
    if (delta.abs() < 0.02) {
      return _shadeAway(p.primary, p.onPrimary, 2 * _stateStep);
    }
    for (final share in const [1.0, 0.5, 0.25]) {
      final lightness = hover.lightness + delta * share;
      if (lightness < 0 || lightness > 1) continue;
      final candidate = hover.withLightness(lightness).toColor();
      if (contrastRatio(p.onPrimary, candidate) >= _textContrast) {
        return candidate;
      }
    }
    return p.primaryHover;
  }

  /// The lightness step [AdminPalette.primaryStrong] takes from
  /// [AdminPalette.primary], as a ratio applied to [AdminPalette.danger] and
  /// kept within a visible, not heavy-handed, range.
  late final double _dangerStep = () {
    final rest = HSLColor.fromColor(p.primary).lightness;
    final hover = HSLColor.fromColor(p.primaryStrong).lightness;
    final ratio = rest == 0 ? 1.0 : hover / rest;
    final step = HSLColor.fromColor(p.danger).lightness * (1 - ratio).abs();
    return step.clamp(0.03, _stateStep);
  }();

  late final _StateLayer? _dangerLayer = _StateLayer.under(
    p.danger,
    p.onDanger,
  );

  late final Color dangerHover =
      _dangerLayer?.at(_hoverLayer) ??
      _shadeAway(p.danger, p.onDanger, _dangerStep);

  late final Color dangerActive =
      _dangerLayer?.at(_pressedLayer) ??
      _shadeAway(p.danger, p.onDanger, 2 * _dangerStep);

  late final Color listHighlight = Color.alphaBlend(
    p.foreground.withValues(alpha: _dark ? 0.08 : 0.06),
    p.surface,
  );

  late final Color separator =
      contrastRatio(p.border, p.surface) >=
          contrastRatio(p.borderSubtle, p.surface)
      ? p.border
      : p.borderSubtle;

  late final Color navHoverFill = Color.alphaBlend(
    p.foreground.withValues(alpha: _dark ? 0.08 : 0.05),
    p.background,
  );

  late final Color navSelectedFill = _search(
    p.primarySubtle,
    (t) => Color.lerp(p.primarySubtle, p.primary, t)!,
    [p.background],
    contrastRatio(p.navHoverFill, p.background),
    enough: _clearTint(p.navHoverFill, p.background),
  );

  late final Color fieldRule = p.readableOn(
    p.controlBorder,
    surfaces: [p.fieldFill, p.surface, p.background],
    minContrast: _uiContrast,
  );

  late final Color onSoft = p.readableOn(p.primaryText, surfaces: [p.softFill]);

  late final Color navSelectedText = p.readableOn(
    p.primaryText,
    surfaces: [p.navSelectedFill],
  );

  late final Color navIndicator = p.readableOn(
    p.primary,
    surfaces: [p.background, p.navSelectedFill],
    minContrast: _uiContrast,
  );

  late final Color tableRowStripe = Color.alphaBlend(
    p.foreground.withValues(alpha: _dark ? 0.035 : 0.025),
    p.surface,
  );

  late final Color tableRowHover = p.foreground.withValues(
    alpha: _dark ? 0.06 : 0.04,
  );

  late final Color tableRowSelected = () {
    final start = Color.lerp(p.surface, p.primary, _dark ? 0.18 : 0.10)!;
    final hoveredStripe = Color.alphaBlend(p.tableRowHover, p.tableRowStripe);
    return _search(
      start,
      (t) => Color.lerp(start, p.primary, t)!,
      [p.surface],
      contrastRatio(hoveredStripe, p.surface) * _selectionLead,
      enough: _clearTint(hoveredStripe, p.surface),
    );
  }();

  /// The [_difference] with [under] at which a selection's tint shows by its
  /// hue, whatever its contrast. The [hovered] fill has less, also where an app
  /// makes it stronger.
  double _clearTint(Color hovered, Color under) => _dark
      ? double.infinity
      : math.max(_tintDifference, _tintLead * _difference(hovered, under));

  bool get _dark => p.brightness == Brightness.dark;

  late final List<Color> chart = [
    for (final c in p.brightness == Brightness.dark ? _chartDark : _chartLight)
      p.readableOn(
        c,
        surfaces: [p.surface, p.background],
        minContrast: _uiContrast,
      ),
  ];

  late final AdminSyntaxColors syntax = () {
    final key = p.readableOn(p.infoText);
    final violet = HSLColor.fromAHSL(
      1,
      270,
      0.6,
      p.brightness == Brightness.dark ? 0.75 : 0.5,
    ).toColor();
    // Literals are violet, or a neutral when the keys already read violet, so
    // `true` and `null` never share a hue with keys or with the error red.
    final keyHue = HSLColor.fromColor(key).hue;
    final gap = (keyHue - 270).abs() % 360;
    final keyIsViolet = math.min(gap, 360 - gap) < 35;
    return AdminSyntaxColors(
      key: key,
      string: p.readableOn(p.successText),
      number: p.readableOn(p.warningText),
      literal: p.readableOn(keyIsViolet ? p.foregroundSecondary : violet),
      punctuation: p.readableOn(p.foregroundMuted),
      comment: p.readableOn(p.foregroundSubtle),
    );
  }();
}

/// The hover and pressed treatment of a light fill under dark content:
/// Material's state layer, that content laid over the fill — or white, the same
/// small step the other way, where even the pressed layer would take the
/// content under 4.5:1 (or under the fill's own contrast, when that is lower).
/// Chosen once per fill, so both states move the same way.
class _StateLayer {
  final Color fill;
  final Color layer;

  const _StateLayer._(this.fill, this.layer);

  /// Null when [on] is the lighter of the two: those fills step by shade.
  static _StateLayer? under(Color fill, Color on) {
    if (relativeLuminance(on) >= relativeLuminance(fill)) return null;
    final floor = math.min(_textContrast, contrastRatio(on, fill));
    final pressed = _StateLayer._(fill, on).at(_pressedLayer);
    return _StateLayer._(
      fill,
      contrastRatio(on, pressed) >= floor ? on : _white,
    );
  }

  Color at(double opacity) =>
      Color.alphaBlend(layer.withValues(alpha: opacity), fill);
}

/// [fill] with its HSL lightness moved [amount] away from [on], so content
/// drawn in [on] gains contrast — stopping short of pure white or black, and
/// moving toward [on] instead when less than half the move fits (a near-white
/// or near-black fill).
Color _shadeAway(Color fill, Color on, double amount) {
  final hsl = HSLColor.fromColor(fill);
  final sign = relativeLuminance(on) < relativeLuminance(fill) ? 1 : -1;
  var lightness = (hsl.lightness + sign * amount).clamp(0.03, 0.97);
  if ((lightness - hsl.lightness).abs() < amount / 2) {
    lightness = hsl.lightness - sign * amount;
  }
  return hsl.withLightness(lightness.clamp(0.0, 1.0)).toColor();
}

/// [color] with its lightness moved the least distance that passes [test],
/// darker (-1) or lighter (1) as [ways] allows. Null where no lightness does.
Color? _nearestLightness(
  HSLColor color,
  bool Function(Color) test, {
  List<int> ways = const [-1, 1],
}) {
  for (var step = 1; step <= 200; step++) {
    for (final way in ways) {
      final lightness = color.lightness + way * step * 0.005;
      if (lightness < 0 || lightness > 1) continue;
      final candidate = color.withLightness(lightness).toColor();
      if (test(candidate)) return candidate;
    }
  }
  return null;
}

/// [fill] made lighter or darker until it has [contrast] with [fill] as it
/// was. Null where white or black comes first.
Color? _stepped(Color fill, double contrast, {required bool lighter}) =>
    _nearestLightness(
      HSLColor.fromColor(fill),
      (c) => contrastRatio(c, fill) >= contrast,
      ways: [lighter ? 1 : -1],
    );

/// The lowest contrast [color] has against any of [surfaces] — as computed,
/// and as both are painted, so a colour found right at a threshold still
/// meets it on screen.
double _worst(Color color, List<Color> surfaces) {
  final painted = _painted(color);
  return surfaces
      .map(
        (s) => math.min(
          contrastRatio(color, s),
          contrastRatio(painted, _painted(s)),
        ),
      )
      .reduce(math.min);
}

/// [color] at the 8 bits a channel it is painted with.
Color _painted(Color color) => Color(color.toARGB32());

Color _readable(Color accent, List<Color> surfaces, double minContrast) {
  final hsl = HSLColor.fromColor(accent);
  final target = _worst(_black, surfaces) >= _worst(_white, surfaces) ? 0 : 1;
  return _search(
    accent,
    (t) => hsl
        .withLightness(
          (hsl.lightness + (target - hsl.lightness) * t).clamp(0.0, 1.0),
        )
        .toColor(),
    surfaces,
    minContrast,
  );
}

/// How unlike two colours look, hue and lightness alike: their distance in
/// Oklab, 0 for the same colour and 1 from black to white. [under] is taken as
/// opaque, as in [contrastRatio].
double _difference(Color fill, Color under) {
  under = under.withValues(alpha: 1);
  final (l1, a1, b1) = _oklab(
    fill.a < 1 ? Color.alphaBlend(fill, under) : fill,
  );
  final (l2, a2, b2) = _oklab(under);
  final (l, a, b) = (l1 - l2, a1 - a2, b1 - b2);
  return math.sqrt(l * l + a * a + b * b);
}

/// How far [color] is from a grey, in Oklab: 0 for one, about 0.3 for a pure
/// colour.
double _chroma(Color color) {
  final (_, a, b) = _oklab(color);
  return math.sqrt(a * a + b * b);
}

/// [color] in Oklab, https://bottosson.github.io/posts/oklab/.
(double, double, double) _oklab(Color color) {
  double linear(double c) =>
      c <= 0.04045 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  final (r, g, b) = (linear(color.r), linear(color.g), linear(color.b));
  double cone(double red, double green, double blue) =>
      math.pow(red * r + green * g + blue * b, 1 / 3).toDouble();
  final l = cone(0.4122214708, 0.5363325363, 0.0514459929);
  final m = cone(0.2119034982, 0.6806995451, 0.1073969566);
  final s = cone(0.0883024619, 0.2817188376, 0.6299787005);
  return (
    0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
    1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
    0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s,
  );
}

/// The colour along [path] (t from 0 at [start] to 1) closest to [start] that
/// reaches [minContrast] against every one of [surfaces]: coarse steps to the
/// first passing point, then a bisection back toward the last failing one.
/// A colour with a [_difference] of [enough] with each of them passes too.
/// Returns the far end when nothing along the path passes.
Color _search(
  Color start,
  Color Function(double t) path,
  List<Color> surfaces,
  double minContrast, {
  double enough = double.infinity,
}) {
  bool passes(Color c) =>
      _worst(c, surfaces) >= minContrast ||
      enough.isFinite && surfaces.every((s) => _difference(c, s) >= enough);
  if (passes(start)) return start;
  const step = 0.02;
  for (var t = step; t < 1 + step / 2; t += step) {
    final hi = math.min(t, 1.0);
    if (!passes(path(hi))) continue;
    var (lo, pass) = (hi - step, hi);
    for (var i = 0; i < 8; i++) {
      final mid = (lo + pass) / 2;
      if (passes(path(mid))) {
        pass = mid;
      } else {
        lo = mid;
      }
    }
    return path(pass);
  }
  return path(1);
}
