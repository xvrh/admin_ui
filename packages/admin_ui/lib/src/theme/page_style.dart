/// @docImport '../shell/ui/page_header.dart';
/// @docImport '../shell/ui/page_scaffold.dart';
/// @docImport '../shell/ui/save_bar.dart';
/// @docImport '../shell/ui/top_bar.dart';
/// @docImport 'tokens.dart';
library;

import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';

import 'breakpoints.dart';

/// The space around a page and between its parts: the gutter its header,
/// tabs and body share with the [TopBar]'s end and the [SaveBar], the room
/// above and under the [PageHeader], the gap under a [PageScaffold]'s tabs,
/// the room under its body and how wide it runs. Provided via [AdminTokens];
/// read through `context.pageStyle`.
///
/// The defaults are the kit's own: a 24px gutter, 16 in a compact window,
/// 16 above the header and 16 under it, 16 under the tabs and 24 under the
/// body, as wide as the window.
@immutable
class const AdminPageStyle({
  /// The gutter from the medium breakpoint up.
  final double gutter = 24,

  /// The gutter in a compact window.
  final double compactGutter = 16,

  /// Above the page header, under the top bar.
  final double paddingTop = 16,

  /// Under the page header, above the tabs or the body.
  final double headerGap = 16,

  /// Under a tab strip, above the body.
  final double tabsGap = 16,

  /// Under the body, above the footer.
  final double paddingBottom = 24,

  /// The widest a page runs, its gutters included, centred in what the
  /// shell leaves it; null runs it to the window's edge. A page's own
  /// `maxWidth` narrows its content further.
  final double? maxWidth,
}) {
  /// The gutter at a window [width], in a theme's [breakpoints].
  double gutterAt(double width, AdminBreakpoints breakpoints) =>
      width < breakpoints.medium ? compactGutter : gutter;

  /// A copy with the given members replaced. A null argument keeps the
  /// current value, so [maxWidth] cannot be cleared here; build a new style
  /// for that.
  AdminPageStyle copyWith({
    double? gutter,
    double? compactGutter,
    double? paddingTop,
    double? headerGap,
    double? tabsGap,
    double? paddingBottom,
    double? maxWidth,
  }) => AdminPageStyle(
    gutter: gutter ?? this.gutter,
    compactGutter: compactGutter ?? this.compactGutter,
    paddingTop: paddingTop ?? this.paddingTop,
    headerGap: headerGap ?? this.headerGap,
    tabsGap: tabsGap ?? this.tabsGap,
    paddingBottom: paddingBottom ?? this.paddingBottom,
    maxWidth: maxWidth ?? this.maxWidth,
  );

  /// Interpolates the lengths; a [maxWidth] set on one side only comes from
  /// the side [t] is nearer.
  static AdminPageStyle lerp(AdminPageStyle a, AdminPageStyle b, double t) {
    double d(double x, double y) => lerpDouble(x, y, t)!;
    return AdminPageStyle(
      gutter: d(a.gutter, b.gutter),
      compactGutter: d(a.compactGutter, b.compactGutter),
      paddingTop: d(a.paddingTop, b.paddingTop),
      headerGap: d(a.headerGap, b.headerGap),
      tabsGap: d(a.tabsGap, b.tabsGap),
      paddingBottom: d(a.paddingBottom, b.paddingBottom),
      maxWidth: a.maxWidth != null && b.maxWidth != null
          ? d(a.maxWidth!, b.maxWidth!)
          : (t < 0.5 ? a.maxWidth : b.maxWidth),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AdminPageStyle &&
      other.gutter == gutter &&
      other.compactGutter == compactGutter &&
      other.paddingTop == paddingTop &&
      other.headerGap == headerGap &&
      other.tabsGap == tabsGap &&
      other.paddingBottom == paddingBottom &&
      other.maxWidth == maxWidth;

  @override
  int get hashCode => Object.hash(
    gutter,
    compactGutter,
    paddingTop,
    headerGap,
    tabsGap,
    paddingBottom,
    maxWidth,
  );

  @override
  String toString() =>
      'AdminPageStyle(gutter $gutter / $compactGutter compact, '
      '$paddingTop above the header, $headerGap under it, $tabsGap under '
      'the tabs, $paddingBottom under the body'
      '${maxWidth == null ? '' : ', at most $maxWidth wide'})';
}
