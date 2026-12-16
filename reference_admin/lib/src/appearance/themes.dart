import 'package:admin_ui/theme.dart';
import 'package:flutter/widgets.dart';

/// The house theme, built as the kit's README shows a theme of your own:
/// Iris with a garden green, softer corners and Inter, and a chart series
/// of its own on each palette, which leads with the green.
final greenhouseTheme = AdminTheme.from(
  name: 'Greenhouse',
  palette: irisPalette.copyWith(
    primary: const Color(0xFF2F7D4F),
    primaryStrong: const Color(0xFF256640),
    primarySubtle: const Color(0xFFD7EEDF),
    primaryFaint: const Color(0xFFEFF8F2),
    chart: _greenhouseChartLight,
  ),
  dark: irisDarkPalette
      .branded(const Color(0xFF4CB47A))
      .copyWith(chart: _greenhouseChartDark),
  radii: const AdminRadii(radiusSmall: 6, radius: 10, radiusLarge: 16),
  type: const AdminTypeSpec(fontFamily: 'Inter', uppercaseLabels: false),
);

// Iris' ramp with the garden green first and Iris' indigo last, neighbours
// still apart in hue and warmth, each at 3:1 on the surfaces.
const _greenhouseChartLight = [
  Color(0xFF2F7D4F),
  Color(0xFFF06403),
  Color(0xFF0090FF),
  Color(0xFFB68805),
  Color(0xFFAB4ABA),
  Color(0xFF04A190),
  Color(0xFFE93D82),
  Color(0xFF5B5BD6),
];
const _greenhouseChartDark = [
  Color(0xFF4CB47A),
  Color(0xFFF76B15),
  Color(0xFF0090FF),
  Color(0xFFFAC037),
  Color(0xFFAB4ABA),
  Color(0xFF12A594),
  Color(0xFFE93D82),
  Color(0xFF5C5CD7),
];

/// The family every theme falls back to for Arabic, which none of the
/// theme fonts covers.
const arabicFallback = 'Noto Naskh Arabic';

/// The six kit themes and the house one, in the order pickers list them,
/// each with the Arabic fallback: the themes the app draws with.
final appThemes = <AdminTheme>[
  for (final theme in [...adminThemes, greenhouseTheme])
    theme.withFontFallback(const [arabicFallback]),
];

/// The app's theme named [name], or its Iris.
AdminTheme themeNamed(String? name) => appThemes.firstWhere(
  (t) => t.name == name,
  orElse: () => appThemes.firstWhere((t) => t == irisTheme),
);

/// The token set the app renders [theme] with, whether it is the kit's or
/// one of [appThemes]: its light or dark set, branded by [accent] when
/// there is one, with the Arabic fallback.
AdminTokens appTokens(AdminTheme theme, {bool dark = false, Color? accent}) {
  var tokens = dark ? (theme.dark ?? theme.tokens) : theme.tokens;
  if (accent != null) tokens = tokens.branded(accent);
  return tokens.withFontFallback(const [arabicFallback]);
}
