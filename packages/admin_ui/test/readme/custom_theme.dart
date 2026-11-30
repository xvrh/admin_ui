// The sample under "A theme of your own" in README.md, verbatim below the
// imports. docs_barrels_readme_test.dart fails when the two differ.

import 'package:admin_ui/admin_ui.dart';
import 'package:material_ui/material_ui.dart';

final acmeTheme = AdminTheme.from(
  name: 'Acme',
  palette: irisPalette.copyWith(
    primary: const Color(0xFF2563EB),
    primaryStrong: const Color(0xFF1D4ED8),
    primarySubtle: const Color(0xFFDBEAFE),
    primaryFaint: const Color(0xFFEFF6FF),
    chart: _acmeChart,
  ),
  dark: irisDarkPalette
      .branded(const Color(0xFF2563EB))
      .copyWith(chart: _acmeChartDark),
  radii: const AdminRadii(radiusSmall: 4, radius: 6, radiusLarge: 10),
  type: const AdminTypeSpec(fontFamily: 'Inter', uppercaseLabels: false),
  sizes: const AdminControlSizes(small: 28, medium: 36, large: 44),
  table: const AdminTableMetrics(
    rowCompact: 36,
    rowStandard: 48,
    rowComfortable: 60,
    headerHeight: 44,
    cellPaddingX: 12,
    selectionColumnWidth: 44,
  ),
);

// The colours a chart draws its series in, Acme's blue first.
const _acmeChart = [
  Color(0xFF2563EB),
  Color(0xFFEA580C),
  Color(0xFF0D9488),
  Color(0xFFE11D48),
  Color(0xFF7C3AED),
  Color(0xFF16A34A),
  Color(0xFFC026D3),
  Color(0xFFB45309),
];
const _acmeChartDark = [
  Color(0xFF60A5FA),
  Color(0xFFFB923C),
  Color(0xFF2DD4BF),
  Color(0xFFFB7185),
  Color(0xFFA78BFA),
  Color(0xFF4ADE80),
  Color(0xFFE879F9),
  Color(0xFFFBBF24),
];
