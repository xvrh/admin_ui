/// @docImport '../common/ui/chart.dart';
/// @docImport '../common/ui/stat_card.dart';
/// @docImport 'tokens.dart';
library;

import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart';

/// The anatomy of the cards the kit lays out itself, a [StatCard] and a
/// [ChartCard]. Provided via [AdminTokens]; read through
/// `context.cardStyle`.
///
/// The default is the kit's own: 16 inside the border on every side.
@immutable
class const AdminCardStyle({
  /// Between the card's border and its content, on every side.
  final double padding = 16,
}) {
  /// A copy with the given members replaced.
  AdminCardStyle copyWith({double? padding}) =>
      AdminCardStyle(padding: padding ?? this.padding);

  /// Interpolates the lengths.
  static AdminCardStyle lerp(AdminCardStyle a, AdminCardStyle b, double t) =>
      AdminCardStyle(padding: lerpDouble(a.padding, b.padding, t)!);

  @override
  bool operator ==(Object other) =>
      other is AdminCardStyle && other.padding == padding;

  @override
  int get hashCode => padding.hashCode;

  @override
  String toString() => 'AdminCardStyle(padding $padding)';
}
