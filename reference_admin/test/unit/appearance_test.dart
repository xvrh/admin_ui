// The app draws every theme with a bundled Arabic face behind its own font:
// the themes it offers carry the fallback, and so does every token set the
// appearance controller hands the app, from the sign-in page on.

import 'package:admin_ui/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:reference_admin/src/api/shop_api.dart';
import 'package:reference_admin/src/appearance/appearance_controller.dart';
import 'package:reference_admin/src/appearance/themes.dart';

List<String>? _fallback(AdminTokens tokens) =>
    tokens.typography.spec.fontFamilyFallback;

void main() {
  test('every theme the app offers falls back to the Arabic face', () {
    expect(
      [for (final theme in appThemes) theme.name],
      [for (final theme in adminThemes) theme.name, greenhouseTheme.name],
    );
    for (final theme in appThemes) {
      for (final tokens in [theme.tokens, ?theme.dark]) {
        expect(_fallback(tokens), [arabicFallback], reason: theme.name);
      }
    }
  });

  test('a theme the app does not have is its Iris', () {
    final iris = themeNamed('Gone');
    expect(iris.name, irisTheme.name);
    expect(appThemes, contains(same(iris)));
    expect(themeNamed(null), same(iris));
    expect(themeNamed('Carbon').name, 'Carbon');
  });

  test('the controller draws with the fallback before anyone signs in, and '
      'whatever is picked', () {
    final appearance = AppearanceController();
    void check(String when) {
      for (final tokens in [appearance.lightTokens, appearance.darkTokens]) {
        expect(_fallback(tokens), [arabicFallback], reason: when);
      }
    }

    check('before anyone signs in');
    expect(appearance.lightTokens, appTokens(irisTheme));
    expect(appearance.darkTokens, appTokens(irisTheme, dark: true));

    appearance.setTheme('Carbon');
    check('another theme');
    const teal = Color(0xFF0E7C86);
    appearance.setLook(appearance.look.copyWith(accent: teal));
    check('an accent');
    expect(
      appearance.darkTokens,
      appTokens(carbonTheme, dark: true, accent: teal),
    );

    appearance.apply(const UserPrefs(theme: 'Greenhouse'));
    check('prefs that name the house theme');
    appearance.apply(const UserPrefs(theme: 'Gone'));
    expect(appearance.themeName, irisTheme.name);
    check('prefs that name a theme the app no longer has');
  });
}
