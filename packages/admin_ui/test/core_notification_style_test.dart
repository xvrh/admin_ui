import 'package:admin_ui/admin_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// The look of an inbox's rows, set by the theme.

const _tint = Color(0xFFEAF2FD);
const _night = Color(0xFF172554);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test("the defaults are the kit's own, in every shipped theme: an unread "
      'row on primaryFaint, its time under its text', () {
    const style = AdminNotificationStyle();
    expect(style.unreadFill, isNull);
    expect(style.timestampPlacement, NotificationTimestampPlacement.below);
    for (final theme in adminThemes) {
      for (final tokens in [theme.tokens, ?theme.dark]) {
        expect(tokens.notifications, style, reason: theme.name);
        expect(
          style.unreadFillOf(tokens.palette),
          tokens.palette.primaryFaint,
          reason: theme.name,
        );
      }
    }
    expect(defaultTokens.notifications, style);
  });

  test('value semantics', () {
    const style = AdminNotificationStyle();
    const themed = AdminNotificationStyle(
      unreadFill: _tint,
      timestampPlacement: NotificationTimestampPlacement.end,
    );
    expect(style.copyWith(), style);
    expect(style.copyWith().hashCode, style.hashCode);
    expect(
      style.copyWith(
        unreadFill: _tint,
        timestampPlacement: NotificationTimestampPlacement.end,
      ),
      themed,
    );
    expect(themed, isNot(style));
    expect(themed.hashCode, isNot(style.hashCode));
    expect(themed.unreadFillOf(irisPalette), _tint);

    expect(AdminNotificationStyle.lerp(style, themed, 0.5).unreadFill, _tint);
    expect(
      AdminNotificationStyle.lerp(
        themed,
        themed.copyWith(unreadFill: _night),
        0.5,
      ).unreadFill,
      Color.lerp(_tint, _night, 0.5),
    );
    expect(
      AdminNotificationStyle.lerp(style, themed, 0.4).timestampPlacement,
      NotificationTimestampPlacement.below,
    );
    expect(
      AdminNotificationStyle.lerp(style, themed, 0.6).timestampPlacement,
      NotificationTimestampPlacement.end,
    );
    expect('$style', allOf(contains('primaryFaint'), contains('below')));
    expect('$themed', contains('end'));
  });

  test('AdminTokens and AdminTheme.from carry it, a dark set its own', () {
    const light = AdminNotificationStyle(
      unreadFill: _tint,
      timestampPlacement: NotificationTimestampPlacement.end,
    );
    const dark = AdminNotificationStyle(
      unreadFill: _night,
      timestampPlacement: NotificationTimestampPlacement.end,
    );
    final plain = AdminTokens.from(palette: irisPalette);
    final tokens = AdminTokens.from(palette: irisPalette, notifications: light);
    expect(plain.notifications, const AdminNotificationStyle());
    expect(tokens.notifications, light);
    expect(plain.copyWith(notifications: light), tokens);
    expect(tokens.hashCode, plain.copyWith(notifications: light).hashCode);
    expect(tokens, isNot(plain));
    expect(tokens.branded(const Color(0xFF0D9488)).notifications, light);
    expect(plain.lerp(tokens, 0.5).notifications, light);

    final both = AdminTheme.from(
      name: 'Both',
      palette: irisPalette,
      dark: irisDarkPalette,
      notifications: light,
      darkNotifications: dark,
    );
    expect(both.tokens.notifications, light);
    expect(both.dark!.notifications, dark);
    final branded = both.branded('Teal', const Color(0xFF0D9488));
    expect(branded.tokens.notifications, light);
    expect(branded.dark!.notifications, dark);

    final lightOnly = AdminTheme.from(
      name: 'Light only',
      palette: irisPalette,
      dark: irisDarkPalette,
      notifications: light,
    );
    // A fill is a colour of the light palette's: the dark set takes only
    // where the time goes.
    expect(
      lightOnly.dark!.notifications,
      const AdminNotificationStyle(
        timestampPlacement: NotificationTimestampPlacement.end,
      ),
    );
  });

  testWidgets('context.notificationStyle reads the theme', (tester) async {
    const style = AdminNotificationStyle(unreadFill: _tint);
    late AdminNotificationStyle read;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(defaultTokens.copyWith(notifications: style)),
        home: Builder(
          builder: (context) {
            read = context.notificationStyle;
            return const SizedBox();
          },
        ),
      ),
    );
    expect(read, style);
  });
}
