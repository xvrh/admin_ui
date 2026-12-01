/// @docImport 'tokens.dart';
library;

import 'dart:ui' show FontWeight, lerpDouble;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show TextStyle;

import 'typography.dart';

/// The anatomy of a `Tag`'s label: its size and its weight. Provided via
/// [AdminTokens]; read through `context.tagStyle`.
///
/// The defaults are the kit's own: the caption, at semibold.
@immutable
class AdminTagStyle {
  /// The label's size; null is the theme's caption size.
  final double? labelSize;

  /// The label's weight.
  final FontWeight labelWeight;

  const AdminTagStyle({this.labelSize, this.labelWeight = FontWeight.w600});

  /// The label's style in [type], before its colour.
  TextStyle labelStyleOf(AdminTypography type) {
    final style = type.weighted(type.caption, labelWeight);
    return labelSize == null ? style : style.copyWith(fontSize: labelSize);
  }

  /// A copy with the given members replaced. [labelSize] cannot be cleared
  /// here; build a new style for that.
  AdminTagStyle copyWith({double? labelSize, FontWeight? labelWeight}) =>
      AdminTagStyle(
        labelSize: labelSize ?? this.labelSize,
        labelWeight: labelWeight ?? this.labelWeight,
      );

  /// Interpolates [labelSize] (a missing one stays missing); the weight comes
  /// from the side [t] is nearer.
  static AdminTagStyle lerp(AdminTagStyle a, AdminTagStyle b, double t) {
    final near = t < 0.5 ? a : b;
    return AdminTagStyle(
      labelSize: a.labelSize != null && b.labelSize != null
          ? lerpDouble(a.labelSize, b.labelSize, t)
          : near.labelSize,
      labelWeight: near.labelWeight,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AdminTagStyle &&
      other.labelSize == labelSize &&
      other.labelWeight == labelWeight;

  @override
  int get hashCode => Object.hash(labelSize, labelWeight);

  @override
  String toString() =>
      'AdminTagStyle(label ${labelSize ?? 'caption'} at '
      '${labelWeight.value})';
}
