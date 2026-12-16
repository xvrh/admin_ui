import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/widgets.dart';

import '../breakpoints.dart';
import '../button_style.dart';
import '../card_style.dart';
import '../elevation.dart';
import '../feedback_style.dart';
import '../field_style.dart';
import '../focus.dart';
import '../icons.dart';
import '../motion.dart';
import '../notification_style.dart';
import '../overlay_style.dart';
import '../page_style.dart';
import '../palette.dart';
import '../radii.dart';
import '../segmented_style.dart';
import '../selection_style.dart';
import '../shell_style.dart';
import '../sizes.dart';
import '../slider_style.dart';
import '../stroke.dart';
import '../table_metrics.dart';
import '../tabs_style.dart';
import '../tag_style.dart';
import '../tokens.dart';
import '../typography.dart';

/// A named theme: a display [name] plus its [AdminTokens].
///
/// Themes are plain values, not a closed enum — define your own anywhere with
/// [AdminTheme.from] and hand it to whatever renders a theme list (e.g. the
/// catalog's `ThemableTestApp`). Nothing in this package needs to change to add
/// one. The shipped themes each live in their own file under `themes/`.
@immutable
class const AdminTheme({
  required final String name,

  /// Light token set.
  required final AdminTokens tokens,

  /// Optional dark token set; null if the theme is light-only.
  final AdminTokens? dark,
}) {
  /// Builds a theme from a light [palette] and an optional [dark] palette; both
  /// share the [radii], [type], [focus] ring, control [sizes] (left out,
  /// [defaultControlSizes]), [table] metrics (left out,
  /// [defaultTableMetrics]), [motion] (left out, [defaultMotion]), [stroke]
  /// widths, [iconSizes], the kit's [icons] (left out, [AdminIcons]'
  /// defaults), the [field], [button], [overlay], [segmented], [selection],
  /// [slider], [tabs], [tag], [page] and [card] anatomy, and the layout
  /// [breakpoints] (left out, [AdminBreakpoints]' defaults).
  /// The light set takes [elevation], [shell], [feedback] and
  /// [notifications], the dark set [darkElevation], [darkShell],
  /// [darkFeedback] and [darkNotifications]; left out, each mode gets the
  /// shadows that suit its palette's brightness ([defaultElevation] or
  /// [defaultDarkElevation]), and the dark set the light [shell] and
  /// [feedback], and the light [notifications]' time placement without its
  /// fill, which is a colour of the light palette's.
  ///
  /// The token sets are built the first time [tokens] or [dark] is read, not
  /// here: building typography is what calls `AdminFonts.resolver`, so
  /// listing themes (a picker, `adminThemes`) loads no font, and a resolver
  /// that fetches one does so only once something reads its tokens.
  factory AdminTheme.from({
    required String name,
    required AdminPalette palette,
    AdminPalette? dark,
    AdminRadii? radii,
    AdminTypeSpec? type,
    AdminElevation? elevation,
    AdminElevation? darkElevation,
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
    AdminShellStyle? darkShell,
    AdminOverlayStyle? overlay,
    AdminSegmentedStyle? segmented,
    AdminSelectionStyle? selection,
    AdminSliderStyle? slider,
    AdminTabsStyle? tabs,
    AdminFeedbackStyle? feedback,
    AdminFeedbackStyle? darkFeedback,
    AdminTagStyle? tag,
    AdminNotificationStyle? notifications,
    AdminNotificationStyle? darkNotifications,
    AdminPageStyle? page,
    AdminCardStyle? card,
    AdminBreakpoints? breakpoints,
  }) = _PaletteTheme;

  bool get hasDark => dark != null;

  /// The light palette, readable without building [tokens] (and so without
  /// loading the theme's font) — for swatches in a theme picker.
  AdminPalette get palette => tokens.palette;

  /// The dark palette, or null for a light-only theme; see [palette].
  AdminPalette? get darkPalette => dark?.palette;

  /// A copy rebranded with [seed] as the primary colour (see
  /// [AdminTokens.branded]), applied to both the light and dark token sets.
  AdminTheme branded(String name, Color seed) => AdminTheme(
    name: name,
    tokens: tokens.branded(seed),
    dark: dark?.branded(seed),
  );

  /// A copy whose text, light and dark, also falls back to [families], in
  /// order, for the characters the theme's font has no glyph for: a script
  /// it does not cover, in a face the app bundles under that family's name.
  ///
  /// A device finds a font of its own for such a character, a different one
  /// on each platform; a fallback draws it in one face everywhere.
  /// [AdminTypeSpec.fontFamilyFallback] says where the families go in a
  /// style's list.
  ///
  /// The copy keeps the [name], so it is equal to this theme: offer one or
  /// the other, and make the copy once (a top-level `final`), as each holds
  /// token sets of its own. A copy of a theme from [AdminTheme.from] builds
  /// its token sets when they are first read, as that theme does, and for
  /// the platform they are read on, whose UI font goes before the families:
  /// a test that overrides the platform draws with that platform's. This
  /// theme itself when it already lists them.
  AdminTheme withFontFallback(List<String> families) {
    final light = tokens.withFontFallback(families);
    final dark = this.dark?.withFontFallback(families);
    if (identical(light, tokens) && identical(dark, this.dark)) return this;
    return AdminTheme(name: name, tokens: light, dark: dark);
  }

  // [name] is the identity, on purpose: themes are equal iff their names
  // match, so a picker keyed by theme keeps its selection when the list is
  // rebuilt (a theme re-branded on every build included), and names must be
  // unique within a list. Compare [tokens] to ask whether two look the same.
  @override
  bool operator ==(Object other) => other is AdminTheme && other.name == name;

  @override
  int get hashCode => name.hashCode;
}

/// [AdminTheme.from]: holds the inputs and builds each token set on first read.
class _PaletteTheme implements AdminTheme {
  @override
  final String name;

  @override
  final AdminPalette palette;

  @override
  final AdminPalette? darkPalette;

  final AdminRadii? radii;
  final AdminTypeSpec? type;
  final AdminElevation? elevation;
  final AdminElevation? darkElevation;
  final AdminFocusSpec? focus;
  final AdminControlSizes? sizes;
  final AdminTableMetrics? table;
  final AdminMotion? motion;
  final AdminStroke? stroke;
  final AdminIconSizes? iconSizes;
  final AdminIcons? icons;
  final AdminFieldStyle? field;
  final AdminButtonStyle? button;
  final AdminShellStyle? shell;
  final AdminShellStyle? darkShell;
  final AdminOverlayStyle? overlay;
  final AdminSegmentedStyle? segmented;
  final AdminSelectionStyle? selection;
  final AdminSliderStyle? slider;
  final AdminTabsStyle? tabs;
  final AdminFeedbackStyle? feedback;
  final AdminFeedbackStyle? darkFeedback;
  final AdminTagStyle? tag;
  final AdminNotificationStyle? notifications;
  final AdminNotificationStyle? darkNotifications;
  final AdminPageStyle? page;
  final AdminCardStyle? card;
  final AdminBreakpoints? breakpoints;

  _PaletteTheme({
    required this.name,
    required this.palette,
    AdminPalette? dark,
    this.radii,
    this.type,
    this.elevation,
    this.darkElevation,
    this.focus,
    this.sizes,
    this.table,
    this.motion,
    this.stroke,
    this.iconSizes,
    this.icons,
    this.field,
    this.button,
    this.shell,
    this.darkShell,
    this.overlay,
    this.segmented,
    this.selection,
    this.slider,
    this.tabs,
    this.feedback,
    this.darkFeedback,
    this.tag,
    this.notifications,
    this.darkNotifications,
    this.page,
    this.card,
    this.breakpoints,
  }) : darkPalette = dark;

  /// The token sets built so far, by the platform they were built on where
  /// that changes them: a type spec with a fallback puts the platform's UI
  /// families before it (see [AdminTypeSpec.fontFamilyFallback]), so a test
  /// that overrides the platform reads that platform's sets, whichever were
  /// read first. Under the one key null where it does not.
  final _light = <TargetPlatform?, AdminTokens>{};
  final _dark = <TargetPlatform?, AdminTokens>{};

  TargetPlatform? get _platform =>
      type?.fontFamilyFallback == null ? null : defaultTargetPlatform;

  @override
  AdminTokens get tokens => _light[_platform] ??= _build(
    palette,
    elevation,
    shell,
    feedback,
    notifications,
  );

  @override
  AdminTokens? get dark => switch (darkPalette) {
    final p? => _dark[_platform] ??= _build(
      p,
      darkElevation,
      darkShell ?? shell,
      darkFeedback ?? feedback,
      darkNotifications ??
          switch (notifications) {
            final light? => AdminNotificationStyle(
              timestampPlacement: light.timestampPlacement,
            ),
            null => null,
          },
    ),
    null => null,
  };

  AdminTokens _build(
    AdminPalette palette,
    AdminElevation? elevation,
    AdminShellStyle? shell,
    AdminFeedbackStyle? feedback,
    AdminNotificationStyle? notifications,
  ) => AdminTokens.from(
    palette: palette,
    radii: radii,
    type: type,
    elevation: elevation,
    focus: focus,
    sizes: sizes,
    table: table,
    motion: motion,
    stroke: stroke,
    iconSizes: iconSizes,
    icons: icons,
    field: field,
    button: button,
    shell: shell,
    overlay: overlay,
    segmented: segmented,
    selection: selection,
    slider: slider,
    tabs: tabs,
    feedback: feedback,
    tag: tag,
    notifications: notifications,
    page: page,
    card: card,
    breakpoints: breakpoints,
  );

  @override
  bool get hasDark => darkPalette != null;

  /// Rebrands the palettes (the shell's own and a toast's included) only;
  /// the copy stays lazy.
  @override
  AdminTheme branded(String name, Color seed) => _with(
    name: name,
    palette: palette.branded(seed),
    dark: darkPalette?.branded(seed),
    shell: shell?.branded(seed),
    darkShell: darkShell?.branded(seed),
    feedback: feedback?.branded(seed),
    darkFeedback: darkFeedback?.branded(seed),
  );

  /// Adds [families] to the type spec only; the copy stays lazy.
  @override
  AdminTheme withFontFallback(List<String> families) {
    final spec = type ?? const AdminTypeSpec();
    final added = spec.withFontFallback(families);
    return identical(added, spec) ? this : _with(type: added);
  }

  /// A copy with the given inputs replaced, its token sets not built yet.
  _PaletteTheme _with({
    String? name,
    AdminPalette? palette,
    AdminPalette? dark,
    AdminTypeSpec? type,
    AdminShellStyle? shell,
    AdminShellStyle? darkShell,
    AdminFeedbackStyle? feedback,
    AdminFeedbackStyle? darkFeedback,
  }) => _PaletteTheme(
    name: name ?? this.name,
    palette: palette ?? this.palette,
    dark: dark ?? darkPalette,
    radii: radii,
    type: type ?? this.type,
    elevation: elevation,
    darkElevation: darkElevation,
    focus: focus,
    sizes: sizes,
    table: table,
    motion: motion,
    stroke: stroke,
    iconSizes: iconSizes,
    icons: icons,
    field: field,
    button: button,
    shell: shell ?? this.shell,
    darkShell: darkShell ?? this.darkShell,
    overlay: overlay,
    segmented: segmented,
    selection: selection,
    slider: slider,
    tabs: tabs,
    feedback: feedback ?? this.feedback,
    darkFeedback: darkFeedback ?? this.darkFeedback,
    tag: tag,
    notifications: notifications,
    darkNotifications: darkNotifications,
    page: page,
    card: card,
    breakpoints: breakpoints,
  );

  @override
  bool operator ==(Object other) => other is AdminTheme && other.name == name;

  @override
  int get hashCode => name.hashCode;
}
