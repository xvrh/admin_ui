// The fallback sample under "Fonts" in README.md, verbatim below the
// imports. docs_barrels_readme_test.dart fails when the two differ, and
// theme_font_fallback_test.dart runs it.

import 'package:admin_ui/theme.dart';

/// The themes the app offers, each drawing Arabic in a face the app bundles.
final themes = [
  for (final theme in adminThemes)
    theme.withFontFallback(const ['Noto Naskh Arabic']),
];
