/// @docImport 'themes/admin_theme.dart';
/// @docImport 'tokens.dart';
library;

import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';

import 'palette.dart';

/// Where a notification row's time goes; see
/// [AdminNotificationStyle.timestampPlacement].
enum NotificationTimestampPlacement {
  /// Under the title and body, on a line of its own, in the micro type.
  below,

  /// At the row's end, on the title's first line, before the unread dot and
  /// the row's menu: muted, in the caption's type and in tabular figures.
  /// The title and body wrap beside it, and every row keeps the dot's slot,
  /// so the times of a list line up. A time that would take more than a
  /// third of the row (a long one, or text scaled up) goes under the title
  /// and body instead, in the same type, so the title keeps the row's width.
  end,
}

/// The look of a `NotificationInbox`'s rows, a `NotificationCenter`'s
/// included: what an unread row is filled with, and where each row's time
/// goes. Provided via [AdminTokens]; read through `context.notificationStyle`.
///
/// The defaults are the kit's own: an unread row on
/// [AdminPalette.primaryFaint], its time under its text.
@immutable
class AdminNotificationStyle {
  /// An unread row's fill; null is [AdminPalette.primaryFaint]. A
  /// translucent one is laid over the surface. The title, body, time and
  /// unread dot are shaded until they read on it, the text at 4.5:1 and the
  /// dot at 3:1, and the inline action is drawn in a palette held to it; a
  /// row's `leading` widget is the app's, drawn as it is given. A fill is a
  /// colour of one mode, light on a light palette and dark on a dark one,
  /// which debug builds assert: [AdminTheme.from] takes the dark set's as
  /// `darkNotifications`, and gives the dark set none of the light one's.
  /// [AdminTokens.branded] keeps it.
  final Color? unreadFill;

  /// Where each row's time goes.
  final NotificationTimestampPlacement timestampPlacement;

  const AdminNotificationStyle({
    this.unreadFill,
    this.timestampPlacement = NotificationTimestampPlacement.below,
  });

  /// An unread row's fill in [colors].
  Color unreadFillOf(AdminPalette colors) => unreadFill ?? colors.primaryFaint;

  /// A copy with the given members replaced. [unreadFill] cannot be cleared
  /// here; build a new style for that.
  AdminNotificationStyle copyWith({
    Color? unreadFill,
    NotificationTimestampPlacement? timestampPlacement,
  }) => AdminNotificationStyle(
    unreadFill: unreadFill ?? this.unreadFill,
    timestampPlacement: timestampPlacement ?? this.timestampPlacement,
  );

  /// Interpolates [unreadFill] (a missing one stays missing); the placement
  /// comes from the side [t] is nearer.
  static AdminNotificationStyle lerp(
    AdminNotificationStyle a,
    AdminNotificationStyle b,
    double t,
  ) {
    final near = t < 0.5 ? a : b;
    return AdminNotificationStyle(
      unreadFill: a.unreadFill != null && b.unreadFill != null
          ? Color.lerp(a.unreadFill, b.unreadFill, t)
          : near.unreadFill,
      timestampPlacement: near.timestampPlacement,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AdminNotificationStyle &&
      other.unreadFill == unreadFill &&
      other.timestampPlacement == timestampPlacement;

  @override
  int get hashCode => Object.hash(unreadFill, timestampPlacement);

  @override
  String toString() =>
      'AdminNotificationStyle(unread on ${unreadFill ?? 'primaryFaint'}, '
      'time ${timestampPlacement.name})';
}
