// withFontFallback: a type spec, a typography, a token set and a theme each
// give a copy whose text also falls back to the families an app names, for a
// script the theme's font does not cover.

import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/foundation.dart'
    show debugDefaultTargetPlatformOverride;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'readme/font_fallback.dart' as readme;

const _arabic = 'Noto Naskh Arabic';
const _cjk = 'Noto Sans JP';

/// The light and dark token sets of every theme the kit ships.
final _sets = <String, AdminTokens>{
  for (final theme in adminThemes) ...{
    theme.name: theme.tokens,
    '${theme.name}, dark': ?theme.dark,
  },
};

/// [body] on [platform], which is reset before a test's own checks run.
T _on<T>(TargetPlatform platform, T Function() body) {
  debugDefaultTargetPlatformOverride = platform;
  try {
    return body();
  } finally {
    debugDefaultTargetPlatformOverride = null;
  }
}

/// What `AdminTypography.from` builds for [tokens] with [families] after
/// the fallback its spec already has.
AdminTypography _built(AdminTokens tokens, List<String> families) {
  final spec = tokens.typography.spec;
  return AdminTypography.from(
    tokens.palette,
    spec.copyWith(
      fontFamilyFallback: [...?spec.fontFamilyFallback, ...families],
    ),
  );
}

void main() {
  tearDown(() => AdminFonts.resolver = null);

  group('a type spec', () {
    test('lists the families after its own, in order', () {
      const spec = AdminTypeSpec(
        fontFamily: 'Inter',
        fontFamilyFallback: ['Symbols'],
      );
      expect(spec.withFontFallback(const [_arabic, _cjk]).fontFamilyFallback, [
        'Symbols',
        _arabic,
        _cjk,
      ]);
      expect(
        const AdminTypeSpec().withFontFallback(const [_cjk, _arabic]),
        const AdminTypeSpec(fontFamilyFallback: [_cjk, _arabic]),
      );
    });

    test('leaves a family it already lists where it is', () {
      const spec = AdminTypeSpec(fontFamilyFallback: [_arabic, 'Symbols']);
      expect(
        spec.withFontFallback(const [_cjk, _arabic, _cjk]).fontFamilyFallback,
        [_arabic, 'Symbols', _cjk],
      );
    });

    test('changes nothing else', () {
      const spec = AdminTypeSpec(
        scale: 0.95,
        fontFamily: 'Inter',
        heading: FontWeight.w600,
        tracking: -0.2,
        uppercaseLabels: false,
      );
      expect(
        spec.withFontFallback(const [_arabic]),
        spec.copyWith(fontFamilyFallback: const [_arabic]),
      );
    });

    test('is itself when that adds no family', () {
      const spec = AdminTypeSpec(fontFamilyFallback: [_arabic]);
      expect(spec.withFontFallback(const [_arabic]), same(spec));
      expect(spec.withFontFallback(const []), same(spec));
      const plain = AdminTypeSpec();
      expect(plain.withFontFallback(const []), same(plain));
    });
  });

  group('a typography', () {
    for (final MapEntry(key: name, value: tokens) in _sets.entries) {
      test('of $name is what its spec with the families builds', () {
        final copy = tokens.typography.withFontFallback(const [_arabic]);
        expect(copy.spec.fontFamilyFallback, [_arabic]);
        expect(copy, _built(tokens, const [_arabic]));
      });
    }

    test('adds to a fallback it already has', () {
      final tokens = AdminTokens.from(
        palette: irisPalette,
        type: const AdminTypeSpec(
          fontFamily: 'Inter',
          fontFamilyFallback: ['Symbols'],
        ),
      );
      final copy = tokens.typography.withFontFallback(const [_arabic]);
      expect(copy, _built(tokens, const [_arabic]));
      expect(copy.body.fontFamilyFallback, ['Roboto', 'Symbols', _arabic]);
      expect(copy.mono.fontFamilyFallback!.last, _arabic);
    });

    test('resolves no font again', () {
      final asked = <String>[];
      AdminFonts.resolver = (family, style) {
        asked.add(family);
        return style.copyWith(
          fontFamily: '${family}_${style.fontWeight?.value}',
          fontFamilyFallback: [family],
        );
      };
      final tokens = AdminTokens.from(
        palette: irisPalette,
        type: const AdminTypeSpec(fontFamily: 'Inter'),
      );
      expect(asked, isNotEmpty);
      asked.clear();
      final copy = tokens.typography.withFontFallback(const [_arabic]);
      expect(asked, isEmpty);
      // The resolver's own families stay first.
      expect(copy.body.fontFamily, startsWith('Inter_'));
      expect(copy.body.fontFamilyFallback, ['Inter', 'Roboto', _arabic]);
      expect(copy, _built(tokens, const [_arabic]));
    });

    test('built by hand keeps its styles', () {
      final from = irisTheme.tokens.typography;
      const display = TextStyle(
        fontFamily: 'Display',
        fontFamilyFallback: ['Georgia'],
        fontSize: 31,
        letterSpacing: -0.6,
      );
      const bare = TextStyle(fontSize: 12.5);
      final byHand = AdminTypography(
        sizeDisplayLarge: from.sizeDisplayLarge,
        sizeDisplayMedium: from.sizeDisplayMedium,
        sizeDisplaySmall: from.sizeDisplaySmall,
        sizeHeadlineMedium: from.sizeHeadlineMedium,
        sizeHeadlineSmall: from.sizeHeadlineSmall,
        sizeTitleLarge: from.sizeTitleLarge,
        fieldLabel: from.fieldLabel,
        fieldText: from.fieldText,
        fieldMessage: from.fieldMessage,
        pageTitle: display,
        heading: from.heading,
        sectionLabel: from.sectionLabel,
        body: from.body,
        bodyStrong: from.bodyStrong,
        bodyMuted: from.bodyMuted,
        bodySmall: from.bodySmall,
        caption: bare,
        micro: from.micro,
        button: from.button,
        spec: from.spec,
      );
      final copy = byHand.withFontFallback(const [_arabic]);
      expect(
        copy.pageTitle,
        display.copyWith(fontFamilyFallback: ['Georgia', 'Roboto', _arabic]),
      );
      // A style that names no family carries none: see
      // AdminTypeSpec.fontFamilyFallback.
      expect(copy.caption, bare);
      expect(copy.fieldDescription, bare);
      expect(copy.body.fontFamilyFallback, ['Roboto', _arabic]);
      expect(copy.spec, from.spec.withFontFallback(const [_arabic]));
    });

    test('is itself when its spec already lists the families', () {
      final type = irisTheme.tokens.typography;
      expect(type.withFontFallback(const []), same(type));
      final copy = type.withFontFallback(const [_arabic]);
      expect(copy, isNot(same(type)));
      expect(copy.withFontFallback(const [_arabic]), same(copy));
    });
  });

  group('a token set', () {
    test('changes its typography alone', () {
      final tokens = carbonTheme.dark!;
      final copy = tokens.withFontFallback(const [_arabic]);
      expect(copy.typography, _built(tokens, const [_arabic]));
      expect(copy, isNot(tokens));
      expect(copy.copyWith(typography: tokens.typography), tokens);
    });

    test('is itself when it already lists the families', () {
      final tokens = irisTheme.tokens;
      expect(tokens.withFontFallback(const []), same(tokens));
      final copy = tokens.withFontFallback(const [_arabic]);
      expect(copy.withFontFallback(const [_arabic]), same(copy));
    });

    test('keeps the fallback when it is branded', () {
      const seed = Color(0xFF0E7C86);
      for (final tokens in _sets.values) {
        final branded = tokens.withFontFallback(const [_arabic]).branded(seed);
        expect(branded.typography.spec.fontFamilyFallback, [_arabic]);
        expect(branded, tokens.branded(seed).withFontFallback(const [_arabic]));
      }
    });

    test('puts the families on the Material text theme', () {
      for (final MapEntry(key: name, value: tokens) in _sets.entries) {
        final copy = tokens.withFontFallback(const [_arabic, _cjk]);
        final text = buildAppTheme(copy).textTheme;
        for (final style in [text.bodyMedium!, text.titleLarge!]) {
          expect(style.fontFamily, isNotNull, reason: name);
          expect(
            style.fontFamilyFallback,
            containsAllInOrder([_arabic, _cjk]),
            reason: name,
          );
        }
      }
    });

    for (final theme in [irisTheme, antTheme]) {
      testWidgets('draws ${theme.name}\'s text with the families behind its '
          'own', (tester) async {
        final plain = theme.tokens;
        final tokens = plain.withFontFallback(const [_arabic]);
        Future<List<TextStyle>> stylesUnder(AdminTokens tokens) async {
          await tester.pumpWidget(
            MaterialApp(
              // A new app each time: one that stays animates to its theme.
              key: ObjectKey(tokens),
              theme: buildAppTheme(tokens),
              home: Scaffold(
                body: Column(
                  children: [
                    const Text('مرحبا'),
                    Button('حفظ', onPressed: () {}),
                    const Tag('جديد'),
                  ],
                ),
              ),
            ),
          );
          return [
            for (final text in tester.widgetList<RichText>(
              find.byType(RichText),
            ))
              text.text.style!,
          ];
        }

        final before = await stylesUnder(plain);
        final after = await stylesUnder(tokens);
        expect(after, hasLength(3));
        for (final (i, style) in after.indexed) {
          expect(style.fontFamily, isNotNull);
          expect(before[i].fontFamilyFallback, isNull);
          expect(style.fontFamilyFallback!.last, _arabic);
          // Its family, size, weight and colour are what they were.
          expect(
            style.copyWith(fontFamilyFallback: const []),
            before[i].copyWith(fontFamilyFallback: const []),
          );
        }
      });
    }
  });

  group('a theme', () {
    for (final theme in adminThemes) {
      test('${theme.name} keeps its name, with the families in both sets', () {
        final copy = theme.withFontFallback(const [_arabic]);
        expect(copy.name, theme.name);
        expect(copy, theme);
        expect(copy.palette, theme.palette);
        expect(copy.darkPalette, theme.darkPalette);
        expect(copy.tokens, theme.tokens.withFontFallback(const [_arabic]));
        expect(copy.hasDark, theme.hasDark);
        expect(copy.dark, theme.dark?.withFontFallback(const [_arabic]));
      });
    }

    test('with no dark set has none', () {
      final theme = AdminTheme.from(name: 'Day', palette: irisPalette);
      final copy = theme.withFontFallback(const [_arabic]);
      expect(copy.hasDark, isFalse);
      expect(copy.dark, isNull);
      expect(copy.tokens.typography.spec.fontFamilyFallback, [_arabic]);
    });

    test('adds to the fallback its type spec names', () {
      final theme = AdminTheme.from(
        name: 'House',
        palette: irisPalette,
        dark: irisDarkPalette,
        type: const AdminTypeSpec(
          fontFamily: 'Inter',
          fontFamilyFallback: ['Symbols'],
          uppercaseLabels: false,
        ),
      );
      final copy = theme.withFontFallback(const [_arabic]);
      for (final tokens in [copy.tokens, copy.dark!]) {
        expect(tokens.typography.spec.fontFamilyFallback, ['Symbols', _arabic]);
        expect(tokens.typography.spec.uppercaseLabels, isFalse);
      }
      expect(copy.tokens, theme.tokens.withFontFallback(const [_arabic]));
    });

    test('builds no token set, and loads no font, until one is read', () {
      final asked = <String>[];
      AdminFonts.resolver = (family, style) {
        asked.add(family);
        return null;
      };
      final theme = AdminTheme.from(
        name: 'House',
        palette: irisPalette,
        dark: irisDarkPalette,
        type: const AdminTypeSpec(fontFamily: 'Inter'),
      );
      final copy = theme.withFontFallback(const [_arabic]);
      final branded = copy.branded('House, teal', const Color(0xFF0E7C86));
      expect(copy.palette, irisPalette);
      expect(branded.darkPalette, isNotNull);
      expect(asked, isEmpty);
      expect(copy.tokens.typography.spec.fontFamilyFallback, [_arabic]);
      expect(asked, isNotEmpty);
    });

    test('keeps the fallback when it is branded, whichever comes first', () {
      const seed = Color(0xFF0E7C86);
      for (final theme in adminThemes) {
        final a = theme.withFontFallback(const [_arabic]).branded('B', seed);
        final b = theme.branded('B', seed).withFontFallback(const [_arabic]);
        expect(a.name, 'B');
        expect(a.tokens.typography.spec.fontFamilyFallback, [_arabic]);
        expect(a.tokens, b.tokens);
        expect(a.dark, b.dark);
        // The brand reaches what it reached before: both palettes, and
        // the shell's and a toast's own.
        expect(a.tokens.palette, theme.tokens.palette.branded(seed));
        expect(a.dark?.palette, theme.dark?.palette.branded(seed));
        expect(a.tokens.shell, theme.tokens.shell.branded(seed));
        expect(a.dark?.shell, theme.dark?.shell.branded(seed));
        expect(a.tokens.feedback, theme.tokens.feedback.branded(seed));
        expect(a.dark?.feedback, theme.dark?.feedback.branded(seed));
      }
    });

    test('from palettes keeps the anatomy no kit theme sets, branded too', () {
      // The kit's themes leave these at their defaults, so a copy of one
      // cannot tell an input kept from one dropped.
      final theme = AdminTheme.from(
        name: 'House',
        palette: irisPalette,
        dark: irisDarkPalette,
        icons: const AdminIcons().copyWith(close: Icons.cancel),
        tag: const AdminTagStyle(labelSize: 13),
        notifications: const AdminNotificationStyle(
          unreadFill: Color(0xFFEEF2FF),
        ),
        darkNotifications: const AdminNotificationStyle(
          unreadFill: Color(0xFF1E1B4B),
        ),
        page: const AdminPageStyle(gutter: 32, maxWidth: 1200),
        card: const AdminCardStyle(padding: 20),
        breakpoints: const AdminBreakpoints(medium: 700, expanded: 1300),
      );
      expect(theme.tokens.icons.close, Icons.cancel);
      expect(theme.tokens.tag.labelSize, 13);
      expect(theme.tokens.notifications.unreadFill, const Color(0xFFEEF2FF));
      expect(theme.dark!.notifications.unreadFill, const Color(0xFF1E1B4B));
      expect(theme.tokens.page.gutter, 32);
      expect(theme.tokens.card.padding, 20);
      expect(theme.tokens.breakpoints.medium, 700);

      const seed = Color(0xFF0E7C86);
      for (final copy in [
        theme.withFontFallback(const [_arabic]),
        theme.branded('House, teal', seed),
        theme.withFontFallback(const [_arabic]).branded('House, teal', seed),
      ]) {
        for (final (tokens, from) in [
          (copy.tokens, theme.tokens),
          (copy.dark!, theme.dark!),
        ]) {
          expect(tokens.icons, from.icons);
          expect(tokens.tag, from.tag);
          expect(tokens.notifications, from.notifications);
          expect(tokens.page, from.page);
          expect(tokens.card, from.card);
          expect(tokens.breakpoints, from.breakpoints);
        }
      }
    });

    test('made of two token sets takes them in both', () {
      final theme = AdminTheme(
        name: 'Pair',
        tokens: irisTheme.tokens,
        dark: carbonTheme.dark,
      );
      final copy = theme.withFontFallback(const [_arabic]);
      expect(copy.name, 'Pair');
      expect(copy.tokens, irisTheme.tokens.withFontFallback(const [_arabic]));
      expect(copy.dark, carbonTheme.dark!.withFontFallback(const [_arabic]));
      final light = AdminTheme(name: 'Light', tokens: irisTheme.tokens);
      expect(light.withFontFallback(const [_arabic]).dark, isNull);
    });

    test('is itself when it already lists the families', () {
      final copy = irisTheme.withFontFallback(const [_arabic]);
      expect(copy, isNot(same(irisTheme)));
      expect(copy.withFontFallback(const [_arabic]), same(copy));
      expect(irisTheme.withFontFallback(const []), same(irisTheme));
      final pair = AdminTheme(name: 'Pair', tokens: copy.tokens);
      expect(pair.withFontFallback(const [_arabic]), same(pair));
    });

    // The platform's UI font goes before the families, so a set is one
    // platform's. A theme is made once and a test overrides the platform
    // after that: it draws with the platform of the moment.
    test('from palettes builds its sets for the platform they are read '
        'on', () {
      final themes = [
        irisTheme.withFontFallback(const [_arabic]),
        AdminTheme.from(
          name: 'House',
          palette: irisPalette,
          dark: irisDarkPalette,
          type: const AdminTypeSpec(
            fontFamily: 'Inter',
            fontFamilyFallback: [_arabic],
          ),
        ),
      ];
      for (final theme in themes) {
        List<String>? families(AdminTokens tokens) =>
            tokens.typography.body.fontFamilyFallback;
        // Read first on the test platform, Android.
        final android = (theme.tokens, theme.dark!);
        expect(families(android.$1), ['Roboto', _arabic]);
        expect(families(android.$2), ['Roboto', _arabic]);

        final mac = _on(
          TargetPlatform.macOS,
          () => (theme.tokens, theme.dark!),
        );
        expect(families(mac.$1), ['.AppleSystemUIFont', _arabic]);
        expect(families(mac.$2), ['.AppleSystemUIFont', _arabic]);
        expect(
          mac.$1,
          _on(
            TargetPlatform.macOS,
            () => AdminTokens.from(
              palette: irisPalette,
              type: const AdminTypeSpec(
                fontFamily: 'Inter',
                fontFamilyFallback: [_arabic],
              ),
            ),
          ),
        );

        // Each platform's sets are built once.
        expect(theme.tokens, same(android.$1));
        expect(theme.dark, same(android.$2));
        _on(TargetPlatform.macOS, () {
          expect(theme.tokens, same(mac.$1));
          expect(theme.dark, same(mac.$2));
        });
      }
    });

    test('with no fallback has one light set and one dark, whatever the '
        'platform', () {
      final theme = AdminTheme.from(
        name: 'House',
        palette: irisPalette,
        dark: irisDarkPalette,
        type: const AdminTypeSpec(fontFamily: 'Inter'),
      );
      final (light, dark) = (theme.tokens, theme.dark);
      _on(TargetPlatform.macOS, () {
        expect(theme.tokens, same(light));
        expect(theme.dark, same(dark));
      });
      // The kit's themes name none.
      for (final theme in adminThemes) {
        final (light, dark) = (theme.tokens, theme.dark);
        _on(TargetPlatform.windows, () {
          expect(theme.tokens, same(light));
          expect(theme.dark, same(dark));
        });
      }
    });

    test('gives an appearance the sets of the platform it draws on', () {
      final theme = carbonTheme.withFontFallback(const [_arabic]);
      const accent = Color(0xFF0E7C86);
      for (final look in [
        AdminAppearance(theme: theme),
        AdminAppearance(theme: theme, accent: accent),
      ]) {
        for (final brightness in Brightness.values) {
          final android = look.tokens(brightness);
          expect(android.typography.body.fontFamilyFallback, [
            'Roboto',
            _arabic,
          ]);
          final windows = _on(
            TargetPlatform.windows,
            () => look.tokens(brightness),
          );
          expect(windows.typography.body.fontFamilyFallback, [
            'Segoe UI',
            _arabic,
          ]);
          expect(windows.palette, android.palette);
          _on(TargetPlatform.windows, () {
            final plain = brightness == Brightness.dark
                ? carbonTheme.dark!
                : carbonTheme.tokens;
            final own = look.accent == null ? plain : plain.branded(accent);
            expect(windows, own.withFontFallback(const [_arabic]));
            expect(look.tokens(brightness), same(windows));
          });
          expect(look.tokens(brightness), same(android));
        }
      }
    });

    test('gives an appearance its token sets, accent and all', () {
      final theme = carbonTheme.withFontFallback(const [_arabic]);
      const accent = Color(0xFF0E7C86);
      final look = AdminAppearance(theme: theme, accent: accent);
      for (final brightness in Brightness.values) {
        final tokens = look.tokens(brightness);
        final own = brightness == Brightness.dark
            ? carbonTheme.dark!
            : carbonTheme.tokens;
        expect(tokens, own.branded(accent).withFontFallback(const [_arabic]));
        expect(look.tokens(brightness), same(tokens));
        expect(
          look.themeData(brightness).textTheme.bodyMedium!.fontFamilyFallback,
          contains(_arabic),
        );
      }
      // The theme it was copied from keeps token sets of its own.
      final plain = AdminAppearance(theme: carbonTheme, accent: accent);
      expect(
        plain.tokens(Brightness.light).typography.spec.fontFamilyFallback,
        isNull,
      );
    });
  });

  test('the README\'s themes are the kit\'s, each with the fallback', () {
    expect(readme.themes, adminThemes);
    for (final theme in readme.themes) {
      for (final tokens in [theme.tokens, ?theme.dark]) {
        expect(tokens.typography.spec.fontFamilyFallback, [_arabic]);
      }
    }
  });
}
