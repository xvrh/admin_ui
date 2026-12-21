import 'package:material_ui/material_ui.dart';

import 'breakpoints.dart';
import 'button_style.dart';
import 'card_style.dart';
import 'elevation.dart';
import 'feedback_style.dart';
import 'field_style.dart';
import 'focus.dart';
import 'icons.dart';
import 'motion.dart';
import 'notification_style.dart';
import 'overlay_style.dart';
import 'page_style.dart';
import 'palette.dart';
import 'radii.dart';
import 'segmented_style.dart';
import 'selection_style.dart';
import 'shell_style.dart';
import 'sizes.dart';
import 'slider_style.dart';
import 'stroke.dart';
import 'table_metrics.dart';
import 'tabs_style.dart';
import 'tag_style.dart';
import 'themes/iris.dart';
import 'typography.dart';

/// The complete set of themeable design tokens, carried on [ThemeData] as a
/// [ThemeExtension]. Read them all with `context.adminTokens`, or one part
/// through the `context.colors` / `context.radii` / `context.type` /
/// `context.sizes` / `context.motion` / … accessors below; switch themes by
/// building a [ThemeData] with a different [AdminTokens] (see
/// `buildAppTheme`).
///
/// Beside the scales, thirteen anatomy members give each theme the shapes of
/// its reference system, so a component reads them rather than asking which
/// theme it is in: [field] (outlined, filled or underlined boxes), [button]
/// (alignment, padding, weight, disabled look), [shell] (the sidebar's and
/// top bar's geometry and palettes), [overlay] (tooltip and popover
/// arrows, a tooltip's measure), [segmented] (a track and knob, or joined
/// segments), [selection] (a switch's track, a checkbox's box, a radio's
/// mark), [slider] (its track and thumb), [tabs] (a strip's height, its
/// labels and its indicator), [feedback] (an alert's and a toast's fill
/// and status bar), [tag] (a tag's label), [notifications] (an inbox
/// row's unread fill and where its time goes), [page] (the gutter and the
/// room around a page's header, tabs and body) and [card] (a stat or chart
/// card's padding). [breakpoints] are the window widths where the layouts
/// change.
@immutable
class const AdminTokens({
  required final AdminPalette palette,
  required final AdminRadii radii,
  required final AdminTypography typography,
  required final AdminElevation elevation,
  final AdminFocusSpec focus = const AdminFocusSpec(),
  final AdminControlSizes sizes = defaultControlSizes,
  final AdminTableMetrics table = defaultTableMetrics,

  /// Durations and curves. Read through `context.motion`, which zeroes the
  /// durations while animations are disabled.
  final AdminMotion motion = defaultMotion,

  /// Line widths: outlines, focused and invalid fields, indicators.
  final AdminStroke stroke = const AdminStroke(),

  /// Glyph sizes.
  final AdminIconSizes iconSizes = const AdminIconSizes(),

  /// The glyphs the kit draws on its own: close, check, carets, sort
  /// arrows, file types. Read through `context.icons`.
  final AdminIcons icons = const AdminIcons(),

  /// The anatomy of a field's box. Read through `context.fieldStyle`.
  final AdminFieldStyle field = const AdminFieldStyle(),

  /// The anatomy of a button. Read through `context.buttonStyle`.
  final AdminButtonStyle button = const AdminButtonStyle(),

  /// The geometry and palettes of the app frame. Read through
  /// `context.shellStyle`.
  final AdminShellStyle shell = const AdminShellStyle(),

  /// The anatomy of tooltips and popovers. Read through
  /// `context.overlayStyle`.
  final AdminOverlayStyle overlay = const AdminOverlayStyle(),

  /// The anatomy of a segmented control. Read through
  /// `context.segmentedStyle`.
  final AdminSegmentedStyle segmented = const AdminSegmentedStyle(),

  /// The anatomy of a switch, a checkbox and a radio. Read through
  /// `context.selectionStyle`.
  final AdminSelectionStyle selection = const AdminSelectionStyle(),

  /// The anatomy of a slider. Read through `context.sliderStyle`.
  final AdminSliderStyle slider = const AdminSliderStyle(),

  /// The anatomy of a tab strip. Read through `context.tabsStyle`.
  final AdminTabsStyle tabs = const AdminTabsStyle(),

  /// The anatomy of an alert and a toast. Read through
  /// `context.feedbackStyle`.
  final AdminFeedbackStyle feedback = const AdminFeedbackStyle(),

  /// The anatomy of a tag's label. Read through `context.tagStyle`.
  final AdminTagStyle tag = const AdminTagStyle(),

  /// The look of a notification inbox's rows. Read through
  /// `context.notificationStyle`.
  final AdminNotificationStyle notifications = const AdminNotificationStyle(),

  /// The space around a page and between its parts. Read through
  /// `context.pageStyle`.
  final AdminPageStyle page = const AdminPageStyle(),

  /// The anatomy of a stat or chart card. Read through `context.cardStyle`.
  final AdminCardStyle card = const AdminCardStyle(),

  /// The widths where the compact, medium and expanded layouts start. Read
  /// through `context.breakpoints`, or classify the window with
  /// [AdminBreakpoint.of].
  final AdminBreakpoints breakpoints = const AdminBreakpoints(),
}) extends ThemeExtension<AdminTokens> {
  /// Builds a token set from a [palette], with optional [radii], typography
  /// [type] spec, [elevation], [focus] ring, control [sizes], [table]
  /// metrics, [motion], [stroke] widths, [iconSizes], [icons], the [field],
  /// [button], [shell], [overlay], [segmented], [selection], [slider],
  /// [tabs], [feedback], [tag], [notifications], [page] and [card] anatomy,
  /// and the layout [breakpoints]. Typography colours are derived from the
  /// palette so they stay in sync (and [copyWith] keeps them so). Without an
  /// [elevation], a dark palette gets [defaultDarkElevation] (shadows must be
  /// denser to read on a dark page) and a light one [defaultElevation].
  factory AdminTokens.from({
    required AdminPalette palette,
    AdminRadii? radii,
    AdminTypeSpec? type,
    AdminElevation? elevation,
    AdminFocusSpec? focus,
    AdminControlSizes? sizes,
    AdminTableMetrics? table,
    AdminMotion? motion,
    AdminStroke? stroke,
    AdminIconSizes? iconSizes,
    AdminIcons? icons,
    AdminFieldStyle? field,
    AdminButtonStyle? button,
    AdminShellStyle? shell,
    AdminOverlayStyle? overlay,
    AdminSegmentedStyle? segmented,
    AdminSelectionStyle? selection,
    AdminSliderStyle? slider,
    AdminTabsStyle? tabs,
    AdminFeedbackStyle? feedback,
    AdminTagStyle? tag,
    AdminNotificationStyle? notifications,
    AdminPageStyle? page,
    AdminCardStyle? card,
    AdminBreakpoints? breakpoints,
  }) {
    return AdminTokens(
      palette: palette,
      radii: radii ?? defaultRadii,
      typography: AdminTypography.from(palette, type ?? const AdminTypeSpec()),
      elevation:
          elevation ??
          (palette.brightness == Brightness.dark
              ? defaultDarkElevation
              : defaultElevation),
      focus: focus ?? const AdminFocusSpec(),
      sizes: sizes ?? defaultControlSizes,
      table: table ?? defaultTableMetrics,
      motion: motion ?? defaultMotion,
      stroke: stroke ?? const AdminStroke(),
      iconSizes: iconSizes ?? const AdminIconSizes(),
      icons: icons ?? const AdminIcons(),
      field: field ?? const AdminFieldStyle(),
      button: button ?? const AdminButtonStyle(),
      shell: shell ?? const AdminShellStyle(),
      overlay: overlay ?? const AdminOverlayStyle(),
      segmented: segmented ?? const AdminSegmentedStyle(),
      selection: selection ?? const AdminSelectionStyle(),
      slider: slider ?? const AdminSliderStyle(),
      tabs: tabs ?? const AdminTabsStyle(),
      feedback: feedback ?? const AdminFeedbackStyle(),
      tag: tag ?? const AdminTagStyle(),
      notifications: notifications ?? const AdminNotificationStyle(),
      page: page ?? const AdminPageStyle(),
      card: card ?? const AdminCardStyle(),
      breakpoints: breakpoints ?? const AdminBreakpoints(),
    );
  }

  /// Rebrands this token set: [seed] becomes the primary colour and the
  /// primary roles are recomputed from it (see [AdminPalette.branded]), in
  /// the page's palette, in the [shell]'s own sidebar and top bar palettes
  /// and in the [feedback]'s toast palette. Surfaces, text, status, radii and
  /// typography are untouched —
  /// so any theme can be branded for a client by swapping just the accent.
  AdminTokens branded(Color seed) => copyWith(
    palette: palette.branded(seed),
    shell: shell.branded(seed),
    feedback: feedback.branded(seed),
  );

  /// A copy whose text also falls back to [families], in order, for the
  /// characters the theme's font has no glyph for: see
  /// [AdminTypography.withFontFallback]. This token set itself when it
  /// already lists them.
  AdminTokens withFontFallback(List<String> families) {
    final typography = this.typography.withFontFallback(families);
    if (identical(typography, this.typography)) return this;
    return copyWith(typography: typography);
  }

  /// A copy with the given members replaced.
  ///
  /// A new [palette] without a [typography] re-derives the typography from
  /// it, with the same [AdminTypography.spec], when the current typography is
  /// the one [AdminTypography.from] derives from the current palette — so its
  /// text colours follow the new palette. A typography built by hand is kept
  /// as it is.
  @override
  AdminTokens copyWith({
    AdminPalette? palette,
    AdminRadii? radii,
    AdminTypography? typography,
    AdminElevation? elevation,
    AdminFocusSpec? focus,
    AdminControlSizes? sizes,
    AdminTableMetrics? table,
    AdminMotion? motion,
    AdminStroke? stroke,
    AdminIconSizes? iconSizes,
    AdminIcons? icons,
    AdminFieldStyle? field,
    AdminButtonStyle? button,
    AdminShellStyle? shell,
    AdminOverlayStyle? overlay,
    AdminSegmentedStyle? segmented,
    AdminSelectionStyle? selection,
    AdminSliderStyle? slider,
    AdminTabsStyle? tabs,
    AdminFeedbackStyle? feedback,
    AdminTagStyle? tag,
    AdminNotificationStyle? notifications,
    AdminPageStyle? page,
    AdminCardStyle? card,
    AdminBreakpoints? breakpoints,
  }) {
    return AdminTokens(
      palette: palette ?? this.palette,
      radii: radii ?? this.radii,
      typography: typography ?? _typographyFor(palette),
      elevation: elevation ?? this.elevation,
      focus: focus ?? this.focus,
      sizes: sizes ?? this.sizes,
      table: table ?? this.table,
      motion: motion ?? this.motion,
      stroke: stroke ?? this.stroke,
      iconSizes: iconSizes ?? this.iconSizes,
      icons: icons ?? this.icons,
      field: field ?? this.field,
      button: button ?? this.button,
      shell: shell ?? this.shell,
      overlay: overlay ?? this.overlay,
      segmented: segmented ?? this.segmented,
      selection: selection ?? this.selection,
      slider: slider ?? this.slider,
      tabs: tabs ?? this.tabs,
      feedback: feedback ?? this.feedback,
      tag: tag ?? this.tag,
      notifications: notifications ?? this.notifications,
      page: page ?? this.page,
      card: card ?? this.card,
      breakpoints: breakpoints ?? this.breakpoints,
    );
  }

  /// [typography] for [newPalette]: re-derived when it was derived from
  /// [palette], otherwise kept.
  AdminTypography _typographyFor(AdminPalette? newPalette) {
    if (newPalette == null || newPalette == palette) return typography;
    final spec = typography.spec;
    if (typography != AdminTypography.from(palette, spec)) return typography;
    return AdminTypography.from(newPalette, spec);
  }

  @override
  AdminTokens lerp(ThemeExtension<AdminTokens>? other, double t) {
    if (other is! AdminTokens) return this;
    return AdminTokens(
      palette: AdminPalette.lerp(palette, other.palette, t),
      radii: AdminRadii.lerp(radii, other.radii, t),
      typography: AdminTypography.lerp(typography, other.typography, t),
      elevation: AdminElevation.lerp(elevation, other.elevation, t),
      focus: AdminFocusSpec.lerp(focus, other.focus, t),
      sizes: AdminControlSizes.lerp(sizes, other.sizes, t),
      table: AdminTableMetrics.lerp(table, other.table, t),
      motion: AdminMotion.lerp(motion, other.motion, t),
      stroke: AdminStroke.lerp(stroke, other.stroke, t),
      iconSizes: AdminIconSizes.lerp(iconSizes, other.iconSizes, t),
      icons: AdminIcons.lerp(icons, other.icons, t),
      field: AdminFieldStyle.lerp(field, other.field, t),
      button: AdminButtonStyle.lerp(button, other.button, t),
      shell: AdminShellStyle.lerp(shell, other.shell, t),
      overlay: AdminOverlayStyle.lerp(overlay, other.overlay, t),
      segmented: AdminSegmentedStyle.lerp(segmented, other.segmented, t),
      selection: AdminSelectionStyle.lerp(selection, other.selection, t),
      slider: AdminSliderStyle.lerp(slider, other.slider, t),
      tabs: AdminTabsStyle.lerp(tabs, other.tabs, t),
      feedback: AdminFeedbackStyle.lerp(feedback, other.feedback, t),
      tag: AdminTagStyle.lerp(tag, other.tag, t),
      notifications: AdminNotificationStyle.lerp(
        notifications,
        other.notifications,
        t,
      ),
      page: AdminPageStyle.lerp(page, other.page, t),
      card: AdminCardStyle.lerp(card, other.card, t),
      breakpoints: AdminBreakpoints.lerp(breakpoints, other.breakpoints, t),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AdminTokens &&
          other.palette == palette &&
          other.radii == radii &&
          other.typography == typography &&
          other.elevation == elevation &&
          other.focus == focus &&
          other.sizes == sizes &&
          other.table == table &&
          other.motion == motion &&
          other.stroke == stroke &&
          other.iconSizes == iconSizes &&
          other.icons == icons &&
          other.field == field &&
          other.button == button &&
          other.shell == shell &&
          other.overlay == overlay &&
          other.segmented == segmented &&
          other.selection == selection &&
          other.slider == slider &&
          other.tabs == tabs &&
          other.feedback == feedback &&
          other.tag == tag &&
          other.notifications == notifications &&
          other.page == page &&
          other.card == card &&
          other.breakpoints == breakpoints;

  @override
  int get hashCode => Object.hashAll([
    palette,
    radii,
    typography,
    elevation,
    focus,
    sizes,
    table,
    motion,
    stroke,
    iconSizes,
    icons,
    field,
    button,
    shell,
    overlay,
    segmented,
    selection,
    slider,
    tabs,
    feedback,
    tag,
    notifications,
    page,
    card,
    breakpoints,
  ]);
}

/// Iris's palette and metrics in the platform font, light: what the kit
/// draws with when no theme is above it. It names no font, so building it
/// never starts a font load, even offline. `irisTheme` is Iris proper, in
/// Inter.
final defaultTokens = AdminTokens.from(palette: irisPalette);

var _debugReportedMissingTokens = false;

/// Checks a lookup that found no [AdminTokens], in a debug build: throws when
/// no material_ui [Theme] is above [context] at all, and otherwise prints a
/// warning, once per isolate. Only this fallback path walks the tree.
bool _debugCheckMissingTokens(BuildContext context) {
  if (context.findAncestorWidgetOfExactType<Theme>() == null) {
    throw FlutterError.fromParts([
      ErrorSummary(
        'No material_ui Theme above ${context.widget.runtimeType} to read '
        'the AdminTokens from.',
      ),
      ErrorDescription(
        'admin_ui reads its design tokens from the AdminTokens extension of '
        'the enclosing Theme of package:material_ui. A MaterialApp from '
        "package:flutter/material.dart installs the SDK's own Theme, which "
        'the kit cannot see, so every colour, font and radius would silently '
        'be the Iris defaults.',
      ),
      ErrorHint(
        // Not user-facing: a developer error, like the summary above.
        'Build the app with the MaterialApp of package:material_ui and '
        '`theme: buildAppTheme(tokens)`. `AdminScope(tokens: …)` is no way '
        "round it: the kit's dialogs would still find no material_ui "
        'MaterialLocalizations, so an app on the MaterialApp of '
        'package:flutter/material.dart is not supported. A release build '
        'falls back to defaultTokens (Iris, light).',
      ),
      context.describeElement('The widget reading the tokens was'),
    ]);
  }
  if (!_debugReportedMissingTokens) {
    _debugReportedMissingTokens = true;
    debugPrint(
      'admin_ui: the Theme above ${context.widget.runtimeType} carries no '
      'AdminTokens, so the kit draws with defaultTokens (Iris, light). Build '
      "the app's material_ui theme with buildAppTheme(tokens), or wrap the "
      'kit in AdminScope(tokens: …). A route pushed above the home route is '
      'outside an AdminScope placed there, and needs its own. Reported once.',
    );
  }
  return true;
}

/// Reads the kit's [AdminTokens] from a [BuildContext].
///
/// It is separate from [AdminTokensContext], the short token getters, so an
/// app that hides those (`hide AdminTokensContext`, for a `colors` of its
/// own) still reaches the tokens.
extension AdminThemeContext on BuildContext {
  /// All admin design tokens for the active theme: the [AdminTokens]
  /// extension of the enclosing material_ui [Theme], which `buildAppTheme`
  /// installs.
  ///
  /// Without one it falls back to [defaultTokens], Iris light:
  ///
  /// - under a material_ui [Theme] that carries no tokens (a `MaterialApp`
  ///   given no `buildAppTheme` theme), with a warning the first time in a
  ///   debug build;
  /// - with no material_ui [Theme] above at all (an app built on
  ///   `package:flutter/material.dart`, whose [Theme] this lookup cannot see,
  ///   or on none), in a release build only: a debug build throws a
  ///   [FlutterError] that names the fix.
  AdminTokens get adminTokens {
    final tokens = Theme.of(this).extension<AdminTokens>();
    if (tokens != null) return tokens;
    assert(_debugCheckMissingTokens(this));
    return defaultTokens;
  }
}

/// The short token getters: `context.colors`, `context.type`, … Each reads
/// [AdminThemeContext.adminTokens]. They are the kit's one unprefixed
/// extension; an app whose own getters clash hides it.
extension AdminTokensContext on BuildContext {
  /// The active colour palette. `context.colors.primary`, …
  AdminPalette get colors => adminTokens.palette;

  /// The active corner radii. `context.radii.radius`, …
  AdminRadii get radii => adminTokens.radii;

  /// The active typography. `context.type.body`, …
  AdminTypography get type => adminTokens.typography;

  /// The active shadow set. `context.elevation.md`, …
  AdminElevation get elevation => adminTokens.elevation;

  /// The active focus-ring geometry. `context.focus.width`, … (its colour is
  /// `context.colors.focusRing`).
  AdminFocusSpec get focus => adminTokens.focus;

  /// The active control geometry. `context.sizes.medium`, …
  AdminControlSizes get sizes => adminTokens.sizes;

  /// The active data-table geometry. `context.tableMetrics.rowHeight(…)`, …
  AdminTableMetrics get tableMetrics => adminTokens.table;

  /// The active motion: `context.motion.medium`, `context.motion.enter`, …
  /// [AdminMotion.reduced] — every duration zero — while the platform asks
  /// for less motion ([MediaQuery.disableAnimations]), so an animation that
  /// reads its duration here lands on its end state at once.
  AdminMotion get motion {
    final motion = adminTokens.motion;
    return MediaQuery.maybeDisableAnimationsOf(this) ?? false
        ? motion.reduced
        : motion;
  }

  /// The active line widths. `context.stroke.fieldFocus`, …
  AdminStroke get stroke => adminTokens.stroke;

  /// The active glyph sizes. `context.iconSizes.md`, …
  AdminIconSizes get iconSizes => adminTokens.iconSizes;

  /// The glyphs the kit draws on its own. `context.icons.close`, …
  AdminIcons get icons => adminTokens.icons;

  /// The active field anatomy. `context.fieldStyle.variant`, … (resolved
  /// per state by `resolveFieldChrome`).
  AdminFieldStyle get fieldStyle => adminTokens.field;

  /// The active button anatomy. `context.buttonStyle.paddingOf(…)`, …
  AdminButtonStyle get buttonStyle => adminTokens.button;

  /// The active frame geometry. `context.shellStyle.sidebarWidth`, …
  AdminShellStyle get shellStyle => adminTokens.shell;

  /// The active tooltip and popover anatomy.
  /// `context.overlayStyle.arrowWidth`, …
  AdminOverlayStyle get overlayStyle => adminTokens.overlay;

  /// The active segmented-control anatomy. `context.segmentedStyle.variant`,
  /// …
  AdminSegmentedStyle get segmentedStyle => adminTokens.segmented;

  /// The active switch, checkbox and radio anatomy.
  /// `context.selectionStyle.checkSize`, …
  AdminSelectionStyle get selectionStyle => adminTokens.selection;

  /// The active slider anatomy. `context.sliderStyle.trackHeight`, …
  AdminSliderStyle get sliderStyle => adminTokens.slider;

  /// The active tab strip anatomy. `context.tabsStyle.heightOf(size)`, …
  AdminTabsStyle get tabsStyle => adminTokens.tabs;

  /// The active alert and toast anatomy. `context.feedbackStyle.alertFill`,
  /// …
  AdminFeedbackStyle get feedbackStyle => adminTokens.feedback;

  /// The active tag anatomy. `context.tagStyle.labelStyleOf(context.type)`,
  /// …
  AdminTagStyle get tagStyle => adminTokens.tag;

  /// The active notification row look.
  /// `context.notificationStyle.unreadFillOf(context.colors)`, …
  AdminNotificationStyle get notificationStyle => adminTokens.notifications;

  /// The active page spacing. `context.pageStyle.headerGap`, …
  AdminPageStyle get pageStyle => adminTokens.page;

  /// The active stat and chart card anatomy. `context.cardStyle.padding`, …
  AdminCardStyle get cardStyle => adminTokens.card;

  /// The active layout breakpoints. `context.breakpoints.medium`, … (the
  /// window's class is [AdminBreakpoint.of]).
  AdminBreakpoints get breakpoints => adminTokens.breakpoints;
}
