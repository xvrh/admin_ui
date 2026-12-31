import 'dart:math' as math;

import 'package:admin_ui/admin_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'shipped_palettes.dart';

const _white = Color(0xFFFFFFFF);
const _black = Color(0xFF000000);
const _nearBlack = Color(0xFF18181B);

/// The client accents the catalog's Brand control offers.
const _demoSeeds = [
  Color(0xFFE11D48),
  Color(0xFF7C3AED),
  Color(0xFF0D9488),
  Color(0xFFD97706),
];

/// The palettes a theme draws its toasts in, where they are not the page's.
/// Such a toast draws its action's label from the brand, and no button.
final _toastPalettes = {
  for (final theme in adminThemes) ...{
    '${theme.name} Light toast': ?theme.tokens.feedback.toastPalette,
    '${theme.name} Dark toast': ?theme.dark?.feedback.toastPalette,
  },
};

/// Brand colours so dark that they merge with a dark page.
const _darkSeeds = [
  Color(0xFF111827),
  Color(0xFF0A2540),
  _black,
  Color(0xFF4A154B),
  Color(0xFF1E3A8A),
  Color(0xFF14532D),
  Color(0xFF7F1D1D),
];

/// Brand colours so pale that they merge with a light page.
const _paleSeeds = [
  _white,
  Color(0xFFF5F5F5),
  Color(0xFFFEF9C3),
  Color(0xFFE0F2FE),
  Color(0xFFD1FAE5),
  Color(0xFFFCE7F3),
  Color(0xFFEDE9FE),
  Color(0xFFFFE4C4),
];

/// Light ones that their hue sets apart from a white page, at a low contrast.
const _brightSeeds = [
  Color(0xFFFFFC00),
  Color(0xFFFFE600),
  Color(0xFFFDE047),
  Color(0xFFFFCC00),
  Color(0xFF00FFFF),
  Color(0xFF00FF7F),
  Color(0xFFFDA4AF),
];

void main() {
  final palettes = shippedPalettes;
  final themed = {
    for (final (i, MapEntry(:key, :value)) in palettes.entries.indexed)
      key: AdminTokens.from(
        palette: value,
        radii: AdminRadii(radiusSmall: i / 2, radius: i + 2.0, radiusLarge: 12),
      ),
  };
  final random = math.Random(20260927);
  final seeds = [
    ..._demoSeeds,
    ..._darkSeeds,
    ..._paleSeeds,
    ..._brightSeeds,
    for (var i = 0; i < 50; i++) Color(0xFF000000 | random.nextInt(0x1000000)),
  ];

  testWidgets('weighted re-applies a resolved font for the new weight', (
    tester,
  ) async {
    // A resolver that names a family per weight, as Google Fonts does.
    AdminFonts.resolver = (family, style) => style.copyWith(
      fontFamily: '${family}_${style.fontWeight?.value ?? 400}',
    );
    addTearDown(() => AdminFonts.resolver = null);
    final type = AdminTypography.from(
      irisPalette,
      const AdminTypeSpec(fontFamily: 'Roboto'),
    );
    expect(type.fieldMessage.fontFamily, isNot(type.caption.fontFamily));
    final message = type.weighted(type.fieldMessage, type.caption.fontWeight!);
    expect(message.fontFamily, type.caption.fontFamily);
    expect(message.fontWeight, type.caption.fontWeight);
    expect(message.fontSize, type.fieldMessage.fontSize);
    expect(message.height, type.fieldMessage.height);
    final copied = type.fieldMessage.copyWith(
      fontWeight: type.caption.fontWeight,
    );
    expect(copied.fontFamily, type.fieldMessage.fontFamily);
  });

  test(
    'FieldOutlineBorder equality follows its states, not the resting side',
    () {
      const p = irisPalette;
      FieldOutlineBorder border({bool invalid = false, Color? ring}) =>
          FieldOutlineBorder(
            side: (states) => fieldBorderSide(
              ring == null ? p : p.copyWith(focusRing: ring),
              {...states, if (invalid) WidgetState.error},
              stroke: const AdminStroke(),
            ),
          );
      expect(border(), border());
      expect(border().hashCode, border().hashCode);
      expect(border(), isNot(border(invalid: true)));
      // Same resting outline, another focus ring.
      final accent = border(ring: const Color(0xFF0D9488));
      expect(accent.borderSide, border().borderSide);
      expect(accent, isNot(border()));
    },
  );

  group('contrastRatio', () {
    for (final (fg, bg, ratio) in const [
      (_black, _white, 21.0),
      (_white, _white, 1.0),
      (Color(0xFF767676), _white, 4.54),
      (Color(0xFF777777), _white, 4.48),
      (Color(0xFF595959), _white, 7.0),
      (Color(0xFFFF0000), _white, 4.0),
      (Color(0xFF0000FF), _white, 8.59),
      (Color(0xFFFFFF00), _black, 19.56),
    ]) {
      test('${_hex(fg)} on ${_hex(bg)} is $ratio', () {
        expect(contrastRatio(fg, bg), closeTo(ratio, 0.01));
        expect(contrastRatio(bg, fg), contrastRatio(fg, bg));
      });
    }

    test('composites a translucent foreground over the background', () {
      final veil = _black.withValues(alpha: 0.5);
      expect(
        contrastRatio(veil, _white),
        contrastRatio(Color.alphaBlend(veil, _white), _white),
      );
      expect(contrastRatio(_white.withValues(alpha: 0), _black), 1);
    });

    test('takes the background as opaque', () {
      expect(contrastRatio(_black, _white.withValues(alpha: 0)), 21);
    });

    test('relativeLuminance follows WCAG 2.x', () {
      expect(relativeLuminance(_black), 0);
      expect(relativeLuminance(_white), 1);
      expect(relativeLuminance(const Color(0xFF808080)), closeTo(0.2159, 1e-4));
    });
  });

  group('foregroundOn', () {
    final palette = palettes.values.first;
    for (final (fill, expected) in const [
      (_white, _nearBlack),
      (_black, _white),
      (Color(0xFFFAFAFA), _nearBlack),
      (Color(0xFF8B8BF0), _nearBlack),
      (Color(0xFF5B5BD6), _white),
      (Color(0xFFD97706), _nearBlack),
      (Color(0xFFE11D48), _white),
    ]) {
      test('on ${_hex(fill)} is ${_hex(expected)}', () {
        expect(palette.foregroundOn(fill), expected);
      });
    }

    test('picks whichever candidate has the higher ratio', () {
      for (final fill in seeds) {
        final chosen = palette.foregroundOn(fill);
        final other = chosen == _white ? _nearBlack : _white;
        expect(
          contrastRatio(chosen, fill),
          greaterThanOrEqualTo(contrastRatio(other, fill)),
          reason: _hex(fill),
        );
      }
    });
  });

  group('readableOn', () {
    test('returns an accent that already passes unchanged', () {
      final iris = palettes['Iris Light']!;
      expect(iris.readableOn(iris.primary), iris.primary);
    });

    test('reaches the target on every surface, keeping the hue', () {
      for (final MapEntry(key: name, value: p) in palettes.entries) {
        for (final accent in seeds) {
          for (final min in const [3.0, 4.5]) {
            final surfaces = [p.surface, p.background];
            final readable = p.readableOn(accent, minContrast: min);
            for (final surface in surfaces) {
              expect(
                contrastRatio(readable, surface),
                greaterThanOrEqualTo(min),
                reason: '$name ${_hex(accent)} → ${_hex(readable)}',
              );
            }
            final from = HSLColor.fromColor(accent);
            final to = HSLColor.fromColor(readable);
            if (from.saturation > 0.1 &&
                to.lightness > 0.15 &&
                to.lightness < 0.9) {
              expect(
                _hueGap(from.hue, to.hue),
                lessThan(3),
                reason: '$name ${_hex(accent)} → ${_hex(readable)}',
              );
            }
          }
        }
      }
    });

    test('caches its answers, for explicit surfaces too', () {
      final p = palettes['Iris Light']!;
      const accent = Color(0xFFB0B0F0);
      final surfaces = [p.surface, p.statusFill(p.danger)];
      final first = p.readableOn(accent, surfaces: surfaces);
      expect(first, isNot(accent));
      expect(
        identical(p.readableOn(accent, surfaces: [...surfaces]), first),
        isTrue,
      );
      surfaces.add(_black);
      expect(
        p.readableOn(accent, surfaces: [p.surface, p.statusFill(p.danger)]),
        first,
        reason: 'mutating the caller\'s list does not touch the cache',
      );
    });

    test('moves toward whichever extreme contrasts with the surfaces', () {
      final p = palettes['Iris Light']!;
      const accent = Color(0xFF9090F0);
      final onLight = p.readableOn(accent, surfaces: const [_white]);
      final onDark = p.readableOn(accent, surfaces: const [Color(0xFF7070A0)]);
      expect(relativeLuminance(onLight), lessThan(relativeLuminance(accent)));
      expect(relativeLuminance(onDark), greaterThan(relativeLuminance(accent)));
    });
  });

  group('derived roles', () {
    for (final MapEntry(key: name, value: shipped) in palettes.entries) {
      // Only the base colours, so every optional role takes its derived value.
      final p = _baseOf(shipped);

      test('$name: on-fill colours are the higher-contrast candidate', () {
        expect(p.onPrimary, p.foregroundOn(p.primary));
        expect(p.onDanger, p.foregroundOn(p.danger));
        expect(p.onSuccess, p.foregroundOn(p.success));
        expect(p.onWarning, p.foregroundOn(p.warning));
        expect(p.onInfo, p.foregroundOn(p.info));
      });

      test('$name: text-safe accents reach 4.5:1 on their surfaces', () {
        _expectAtLeast(p.primaryText, [
          p.surface,
          p.background,
          p.primarySubtle,
        ], 4.5);
        for (final (accent, text) in [
          (p.danger, p.dangerText),
          (p.success, p.successText),
          (p.info, p.infoText),
        ]) {
          _expectAtLeast(text, [
            p.surface,
            p.background,
            p.statusFill(accent),
          ], 4.5);
        }
      });

      test('$name: control chrome reaches its WCAG target', () {
        expect(p.focusRing.a, 1);
        _expectAtLeast(p.focusRing, [p.surface, p.background], 3);
        _expectAtLeast(p.controlBorder, [p.surface, p.background], 3);
        _expectAtLeast(p.controlAccent, [p.surface, p.background], 3);
        _expectAtLeast(p.onControlAccent, [
          p.controlAccent,
          p.controlAccentHover,
        ], 3);
        _expectAtLeast(p.placeholder, [p.surface], 4.5);
        _expectAtLeast(p.foregroundMutedOnTint, _tints(p), 4.5);
      });

      test('$name: fill states keep their content legible', () {
        for (final (fill, on, states) in [
          (p.primary, p.onPrimary, [p.primaryHover, p.primaryActive]),
          (p.danger, p.onDanger, [p.dangerHover, p.dangerActive]),
        ]) {
          final floor = math.min(4.5, contrastRatio(on, fill));
          for (final state in states) {
            expect(state, isNot(fill));
            expect(
              contrastRatio(on, state),
              greaterThanOrEqualTo(floor - 0.01),
              reason: '${_hex(on)} on ${_hex(state)}',
            );
          }
        }
      });

      test('$name: hover and pressed step a fill one way, gently under dark '
          'content', () {
        double lum(Color c) => relativeLuminance(c);
        for (final (fill, on, hover, active) in [
          (p.primary, p.onPrimary, p.primaryHover, p.primaryActive),
          (p.danger, p.onDanger, p.dangerHover, p.dangerActive),
        ]) {
          final why = '${_hex(fill)}: ${_hex(hover)}, ${_hex(active)}';
          final toHover = lum(hover) - lum(fill);
          final toActive = lum(active) - lum(fill);
          expect(toHover.sign, toActive.sign, reason: why);
          expect(toActive.abs(), greaterThan(toHover.abs()), reason: why);
          if (lum(on) < lum(fill)) {
            // A state layer, not a new colour.
            expect(contrastRatio(active, fill), lessThan(1.4), reason: why);
          }
        }
      });

      test(
        '$name: scrim, shadow and image roles are black- or white-based',
        () {
          final dark = p.brightness == Brightness.dark;
          expect(p.scrim.withValues(alpha: 1), _black);
          expect(p.scrim.a, closeTo(dark ? 0.6 : 0.45, 0.01));
          expect(p.shadow, _black);
          expect(p.onImage, _white);
          expect(p.imageScrim, _black.withValues(alpha: 0.6));
        },
      );

      test('$name: chart is 8+ categorical colours at 3:1', () {
        expect(p.chart.length, greaterThanOrEqualTo(8));
        expect(p.chart.toSet().length, p.chart.length);
        for (final c in p.chart) {
          _expectAtLeast(c, [p.surface, p.background], 3);
        }
        expect(p.branded(_demoSeeds.first).chart, p.chart);
      });

      test('$name: syntax colours are text-safe on surface and background', () {
        final s = p.syntax;
        for (final c in [
          s.key,
          s.string,
          s.number,
          s.literal,
          s.punctuation,
          s.comment,
        ]) {
          _expectAtLeast(c, [p.surface, p.background], 4.5);
        }
      });
    }

    test('an authored role wins over the derived one', () {
      final p = _baseOf(palettes.values.first);
      const x = Color(0xFF123456);
      const chart = [x, _white];
      final authored = p.copyWith(
        onPrimary: x,
        onDanger: x,
        onSuccess: x,
        onWarning: x,
        onInfo: x,
        primaryText: x,
        dangerText: x,
        successText: x,
        infoText: x,
        primaryHover: x,
        primaryActive: x,
        dangerHover: x,
        dangerActive: x,
        focusRing: x,
        controlBorder: x,
        controlAccent: x,
        placeholder: x,
        scrim: x,
        shadow: x,
        chart: chart,
        listHighlight: x,
        separator: x,
        navSelectedFill: x,
        navHoverFill: x,
        navSelectedText: x,
        navIndicator: x,
        fieldFill: x,
        fieldFillHover: x,
        fieldRule: x,
        softFill: x,
        onSoft: x,
        neutralFill: x,
        neutralFillHover: x,
        neutralFillActive: x,
        onNeutralFill: x,
      );
      for (final MapEntry(key: role, value: read) in _authoredRoles.entries) {
        expect(read(authored), role == 'chart' ? chart : x, reason: role);
        expect(read(p), isNot(read(authored)), reason: role);
      }
    });
  });

  group('branded', () {
    for (final MapEntry(key: name, value: palette) in palettes.entries) {
      test('$name × ${seeds.length} seeds keeps every pairing legible', () {
        final dark = palette.brightness == Brightness.dark;
        for (final seed in seeds) {
          final p = palette.branded(seed);
          final why = '$name + ${_hex(seed)}';
          _expectAtLeast(p.onPrimary, [p.primary], 4.5, why);
          _expectAtLeast(
            p.foreground,
            [p.primarySubtle, p.primaryFaint],
            4.5,
            why,
          );
          _expectAtLeast(
            p.primaryText,
            [p.surface, p.background, p.primarySubtle],
            4.5,
            why,
          );
          _expectAtLeast(p.focusRing, [p.surface, p.fieldFill], 3, why);
          _expectAtLeast(
            p.controlAccent,
            [p.surface, p.background, p.fieldFill],
            3,
            why,
          );
          _expectAtLeast(p.onSoft, [p.softFill], 4.5, why);
          _expectAtLeast(
            p.onControlAccent,
            [p.controlAccent, p.controlAccentHover],
            3,
            why,
          );
          _expectAtLeast(p.foregroundMutedOnTint, _tints(p), 4.5, why);
          expect(
            (relativeLuminance(p.primaryHover) - relativeLuminance(p.primary))
                .sign,
            (relativeLuminance(p.primaryActive) - relativeLuminance(p.primary))
                .sign,
            reason: '$why: hover and pressed step the same way',
          );
          expect(
            _distance(p.primaryFaint, p.surface),
            lessThan(_distance(p.primarySubtle, p.surface)),
            reason: why,
          );
          if (dark) {
            expect(
              relativeLuminance(p.primarySubtle),
              lessThan(0.2),
              reason: why,
            );
            expect(
              relativeLuminance(p.primaryFaint),
              lessThan(0.2),
              reason: why,
            );
            _expectStandsOff(p, palette, _buttonSurfaces(p), why);
            expect(
              contrastRatio(p.tableRowSelected, p.surface),
              greaterThan(1.25),
              reason: '$why: the selected row on its card',
            );
          } else {
            _expectLooksApart(p, _buttonSurfaces(p), why);
            if (contrastRatio(p.foregroundOn(seed), seed) >= 4.5 &&
                _buttonSurfaces(p).every((s) => _unlike(seed, s) >= 0.15)) {
              expect(p.primary, seed, reason: why);
            }
          }
        }
      });

      if (palette.brightness == Brightness.dark) {
        test('$name: a button stands off under the pointer too', () {
          var (lifted, kept) = (0, 0);
          for (var hue = 0.0; hue < 360; hue += 15) {
            for (final saturation in const [0.15, 0.6, 1.0]) {
              for (final lightness in const [0.03, 0.1, 0.2, 0.25, 0.3]) {
                final seed = HSLColor.fromAHSL(
                  1,
                  hue,
                  saturation,
                  lightness,
                ).toColor();
                final p = palette.branded(seed);
                final why = '$name + ${_hex(seed)}';
                for (final surface in _buttonSurfaces(p)) {
                  final own = contrastRatio(palette.primary, surface);
                  final least = math.min(1.6, 0.56 * own);
                  _expectAtLeast(p.primaryHover, [surface], least, why);
                  _expectAtLeast(p.primaryActive, [surface], least, why);
                }
                if (relativeLuminance(p.primary) > relativeLuminance(seed)) {
                  lifted++;
                } else if (p.primaryActive != _baseOf(p).primaryActive) {
                  kept++;
                } else {
                  continue;
                }
                _expectSmallSteps(p, palette, why);
              }
            }
          }
          expect(lifted, greaterThan(150));
          expect(kept, greaterThan(10), reason: 'seeds that need no lift');
        });
      }
    }

    for (final MapEntry(key: name, value: palette) in {
      ...palettes,
      ..._toastPalettes,
    }.entries) {
      test('$name keeps the kit accents and its own primary', () {
        // Violet is lost on the two toasts a light page draws on a dark grey,
        // so it moves there, by a hair.
        const violet = Color(0xFF7C3AED);
        final moved = {
          'Material Light toast': const Color(0xFF8243EE),
          'Carbon Light toast': const Color(0xFF874AEE),
        }[name];
        for (final seed in [...adminAccents.values, palette.primary]) {
          final fill = seed == violet ? moved ?? seed : seed;
          final branded = palette.branded(seed);
          expect(branded.primary, fill, reason: _hex(seed));
          expect(branded.branded(seed).primary, fill, reason: _hex(seed));
          if (fill != seed) continue;
          // A toast draws no button. Fluent's own dark blue would press into
          // its card, and goes lighter, as the hover Fluent gives it does.
          if (_toastPalettes.containsKey(name)) continue;
          if (name == 'Fluent Dark' && seed == palette.primary) {
            expect(
              relativeLuminance(branded.primaryHover),
              greaterThan(relativeLuminance(seed)),
            );
            _expectSmallSteps(branded, palette, _hex(seed));
            continue;
          }
          final derived = _baseOf(branded);
          expect(branded.primaryHover, derived.primaryHover);
          expect(branded.primaryActive, derived.primaryActive);
        }
      });
    }

    final lightPalettes = {
      for (final MapEntry(:key, :value) in palettes.entries)
        if (value.brightness == Brightness.light) key: value,
    };

    test(
      'a light palette moves a seed that is not pale for its text alone',
      () {
        for (final MapEntry(key: name, value: palette)
            in lightPalettes.entries) {
          for (final (seed, fill) in const [
            (Color(0xFF808080), Color(0xFF818181)),
            (Color(0xFF1E8E3E), Color(0xFF1D883B)),
            (Color(0xFF2E8B57), Color(0xFF2C8553)),
          ]) {
            expect(palette.branded(seed).primary, fill, reason: name);
          }
          for (final seed in [..._brightSeeds, ..._darkSeeds]) {
            expect(palette.branded(seed).primary, seed, reason: name);
          }
          for (final seed in seeds) {
            final p = palette.branded(seed);
            final why = '$name + ${_hex(seed)}';
            expect(p.primaryHover, _baseOf(p).primaryHover, reason: why);
            expect(p.primaryActive, _baseOf(p).primaryActive, reason: why);
          }
        }
      },
    );

    test('a light palette darkens a pale seed the least, in its hue', () {
      for (final (seed, fill) in const [
        (_white, Color(0xFFC6C6C6)),
        (Color(0xFFF5F5F5), Color(0xFFC6C6C6)),
        // Near white, HSL calls a slight tint fully saturated.
        (Color(0xFFFFFFFE), Color(0xFFC7C7C1)),
        (Color(0xFFF5F5FF), Color(0xFFC5C5EA)),
        (Color(0xFFF8FAFC), Color(0xFFC4C7CA)),
        (Color(0xFFFAF5FF), Color(0xFFD5C0EA)),
        (Color(0xFFFDF2F8), Color(0xFFE8BAD3)),
        (Color(0xFFFFF7ED), Color(0xFFE5C69E)),
        (Color(0xFFFFF8E1), Color(0xFFFFDE73)),
        (Color(0xFFFEF9C3), Color(0xFFFDF175)),
        (Color(0xFFE0F2FE), Color(0xFF9BD5FC)),
        (Color(0xFFD1FAE5), Color(0xFF8EF3BF)),
        (Color(0xFFFCE7F3), Color(0xFFF6B7DB)),
        (Color(0xFFEDE9FE), Color(0xFFCFC4FC)),
        (Color(0xFFFFE4C4), Color(0xFFFFC989)),
        (Color(0xFFD4D4D4), Color(0xFFC6C6C6)),
      ]) {
        final p = irisPalette.branded(seed);
        expect(_hex(p.primary), _hex(fill), reason: _hex(seed));
        expect(p.branded(seed).primary, p.primary, reason: _hex(seed));
        expect(p.onPrimary, p.foregroundOn(p.primary), reason: _hex(seed));
        if (HSLColor.fromColor(p.primary).saturation > 0.1) {
          expect(
            _hueGap(
              HSLColor.fromColor(p.primary).hue,
              HSLColor.fromColor(seed).hue,
            ),
            lessThan(1),
            reason: _hex(seed),
          );
        }
      }
    });

    for (final MapEntry(key: name, value: palette) in lightPalettes.entries) {
      test('$name: a pale button stands off under the pointer too', () {
        var darker = 0;
        for (var hue = 0.0; hue < 360; hue += 15) {
          for (final saturation in const [0.0, 0.15, 0.6, 1.0]) {
            for (final lightness in const [0.7, 0.8, 0.88, 0.94, 0.98]) {
              final seed = HSLColor.fromAHSL(
                1,
                hue,
                saturation,
                lightness,
              ).toColor();
              final p = palette.branded(seed);
              final why = '$name + ${_hex(seed)}: ${_hex(p.primary)}';
              _expectLooksApart(p, _buttonSurfaces(p), why);
              // A darker yellow is a little less of a yellow.
              for (final fill in [p.primaryHover, p.primaryActive]) {
                for (final surface in _buttonSurfaces(p)) {
                  expect(
                    _unlike(fill, surface),
                    greaterThan(0.145),
                    reason: why,
                  );
                }
              }
              _expectAtLeast(
                p.onPrimary,
                [p.primary, p.primaryHover, p.primaryActive],
                4.5,
                why,
              );
              if (p.primary == seed) continue;
              darker++;
              expect(
                relativeLuminance(p.primary),
                lessThan(relativeLuminance(seed)),
                reason: why,
              );
              expect(
                relativeLuminance(p.primaryHover),
                lessThan(relativeLuminance(p.primary)),
                reason: why,
              );
            }
          }
        }
        expect(darker, greaterThan(150));
      });
    }

    test('a dark palette lifts a dark seed the least, in its hue', () {
      for (final (seed, fill) in const [
        (Color(0xFF111827), Color(0xFF435E99)),
        (Color(0xFF1F2937), Color(0xFF496182)),
        (Color(0xFF1A1A2E), Color(0xFF58589B)),
        (Color(0xFF0A2540), Color(0xFF1A61A8)),
        (Color(0xFF4A154B), Color(0xFF9D2C9F)),
        (Color(0xFF1E3A8A), Color(0xFF2D56CD)),
        (Color(0xFF14532D), Color(0xFF1A6E3B)),
        (Color(0xFF7F1D1D), Color(0xFFB52929)),
        (_black, Color(0xFF606060)),
        // Near black, HSL calls a slight tint fully saturated.
        (Color(0xFF000001), Color(0xFF5E5E68)),
        (Color(0xFF00000A), Color(0xFF5E5E68)),
        (Color(0xFF00000B), Color(0xFF5E5E6D)),
        (Color(0xFF030712), Color(0xFF545F7E)),
        (Color(0xFF100000), Color(0xFF835252)),
      ]) {
        final p = irisDarkPalette.branded(seed);
        expect(p.primary, fill, reason: _hex(seed));
        _expectSmallSteps(p, irisDarkPalette, _hex(seed));
      }
    });

    test('a dark seed that needs no lift takes the small steps too', () {
      final dark = shippedDarkPalettes;
      for (final (palette, seed, hover, pressed) in [
        (dark['Iris']!, 0xFF00704A, 0xFF007D52, 0xFF008457),
        (dark['shadcn']!, 0xFF00695C, 0xFF007667, 0xFF007D6E),
        (dark['Ant']!, 0xFF0F766E, 0xFF0E6B63, 0xFF0C625B),
        (dark['Fluent']!, 0xFF9F05B4, 0xFFB106C8, 0xFFBB06D4),
        // The fill #111827 is lifted to: it steps as it did there.
        (dark['Iris']!, 0xFF435E99, 0xFF4A68A9, 0xFF506FB2),
      ]) {
        final p = palette.branded(Color(seed));
        final why = _hex(p.primary);
        expect(p.primary, Color(seed));
        expect(_hex(p.primaryHover), _hex(Color(hover)), reason: why);
        expect(_hex(p.primaryActive), _hex(Color(pressed)), reason: why);
        _expectSmallSteps(p, palette, why);
      }
    });

    test('a checked control hovers lighter under a lifted brand alone', () {
      final brand = irisDarkPalette.branded(const Color(0xFF111827));
      expect(_hex(brand.controlAccentHover), '#FF5675B5');
      for (final (palette, hover) in [
        (irisPalette.branded(const Color(0x52FC2E6F)), '#52121212'),
        (irisDarkPalette.branded(const Color(0xE40A1111)), '#E43C6666'),
        // A palette's own lighter hover is its button's.
        (
          irisDarkPalette.copyWith(
            primary: const Color(0xFF4338CA),
            primaryHover: const Color(0xFF4F46E5),
          ),
          '#FF483ECB',
        ),
      ]) {
        expect(_hex(palette.controlAccentHover), hover);
      }
    });

    test('dark seeds one step apart are lifted to fills close by', () {
      for (var i = 0; i < 4000; i++) {
        final most = const [12, 24, 48, 96][i % 4];
        final channels = [for (var c = 0; c < 3; c++) random.nextInt(most)];
        Color branded() => irisDarkPalette
            .branded(Color.fromARGB(255, channels[0], channels[1], channels[2]))
            .primary;
        final before = branded();
        channels[random.nextInt(3)]++;
        expect(
          _distance(before, branded()),
          lessThan(0.08),
          reason: '$channels: ${_hex(before)}, ${_hex(branded())}',
        );
      }
    });

    for (final MapEntry(key: name, value: palette) in lightPalettes.entries) {
      test('$name: a selection in a light brand is a tint, not the button', () {
        const lime = Color(0xFF84CC16);
        for (final seed in [..._brightSeeds, ..._paleSeeds, lime]) {
          final p = palette.branded(seed);
          final hovered = Color.alphaBlend(p.tableRowHover, p.tableRowStripe);
          final items = _baseOf(p);
          for (final (what, fill, under, hover) in [
            ('row', p.tableRowSelected, p.surface, hovered),
            ('item', items.navSelectedFill, p.background, items.navHoverFill),
          ]) {
            final why = '$name + ${_hex(seed)}: $what ${_hex(fill)}';
            final stands = _unlike(fill, under);
            expect(stands, lessThan(0.085), reason: why);
            expect(stands, lessThan(_unlike(p.primary, under)), reason: why);
            // As clear as a hovered one: by its contrast, or by its hue.
            if (contrastRatio(fill, under) < contrastRatio(hover, under)) {
              expect(stands, greaterThan(0.079), reason: why);
              expect(_unlike(fill, hover), greaterThan(0.05), reason: why);
            }
          }
        }
      });
    }

    test('a selection in most brands goes by contrast alone', () {
      for (final (palette, row, item) in [
        (irisPalette, '#FFEAEAFA', '#FFEBEBFA'),
        (irisPalette.branded(const Color(0xFF2563EB)), '#FFE5ECFD', null),
        (
          irisPalette.branded(const Color(0xFFDC2626)),
          '#FFFBE7E7',
          '#FFFBE5E5',
        ),
        (
          irisPalette.branded(const Color(0xFF16A34A)),
          '#FFDCF1E4',
          '#FFDDF1E4',
        ),
        // And a yellow by its hue.
        (
          irisPalette.branded(const Color(0xFFFFE600)),
          '#FFFFF9BE',
          '#FFFFF8BC',
        ),
      ]) {
        expect(_hex(palette.tableRowSelected), row);
        expect(_hex(palette.navSelectedFill), item ?? row);
      }
    });

    test('a selection reads over a stronger hover of the app', () {
      final ink = irisPalette.foreground;
      final strong = irisPalette.copyWith(
        tableRowHover: ink.withValues(alpha: 0.1),
        navHoverFill: Color.alphaBlend(
          ink.withValues(alpha: 0.12),
          irisPalette.background,
        ),
      );
      for (final seed in [
        ..._demoSeeds,
        ..._brightSeeds,
        _black,
        _white,
        const Color(0xFF2563EB),
      ]) {
        final p = strong.branded(seed);
        final stripe = Color.alphaBlend(p.tableRowHover, p.tableRowStripe);
        for (final (fill, hover, under) in [
          (p.tableRowSelected, stripe, p.surface),
          (p.navSelectedFill, p.navHoverFill, p.background),
        ]) {
          final why = '${_hex(seed)}: ${_hex(fill)} beside ${_hex(hover)}';
          expect(
            _unlike(fill, under),
            greaterThan(_unlike(hover, under)),
            reason: why,
          );
          expect(_hex(fill), isNot(_hex(p.primary)), reason: why);
        }
        expect(
          _unlike(p.tableRowSelected, stripe),
          greaterThan(0.01),
          reason: _hex(seed),
        );
      }
    });

    test('a translucent surface counts as opaque under a selection', () {
      final glass = irisPalette.copyWith(surface: const Color(0x40FFFFFF));
      final p = glass.branded(const Color(0xFFFFE600));
      expect(_hex(p.tableRowSelected), '#94FFF48F');
    });

    test('a selection in a dark palette goes by contrast alone', () {
      final p = irisDarkPalette.branded(const Color(0xFFFFE600));
      expect(_hex(p.tableRowSelected), '#FF474424');
      expect(_hex(p.navSelectedFill), '#FF4B4823');
    });

    test('pale seeds one step apart are darkened to fills close by', () {
      for (var i = 0; i < 4000; i++) {
        final most = const [12, 24, 48, 96][i % 4];
        final channels = [
          for (var c = 0; c < 3; c++) 255 - random.nextInt(most),
        ];
        Color branded() => irisPalette
            .branded(Color.fromARGB(255, channels[0], channels[1], channels[2]))
            .primary;
        final before = branded();
        channels[random.nextInt(3)]--;
        expect(
          _distance(before, branded()),
          lessThan(0.08),
          reason: '$channels: ${_hex(before)}, ${_hex(branded())}',
        );
      }
    });

    test('a bright seed is as it was where the raised fills are light', () {
      // A dark page and card over light menus, dialogs and sheets.
      final p = materialPalette.copyWith(
        surface: const Color(0xFF1E212C),
        background: const Color(0xFF15171F),
      );
      expect(p.brightness, Brightness.dark);
      expect(p.popoverSurface.computeLuminance(), greaterThan(0.8));
      for (final seed in const [
        Color(0xFFFACC15),
        Color(0xFFFDE68A),
        Color(0xFF86EFAC),
        _white,
      ]) {
        final branded = p.branded(seed);
        expect(branded.primary, seed);
        expect(branded.primaryHover, _baseOf(branded).primaryHover);
        expect(branded.primaryActive, _baseOf(branded).primaryActive);
      }
    });

    test('a translucent seed is not lifted, and keeps the usual steps', () {
      for (final seed in const [
        Color(0xF200704A),
        Color(0x80111827),
        Color(0xCC111827),
        Color(0xB3000000),
      ]) {
        final p = irisDarkPalette.branded(seed);
        expect(p.primary, seed);
        expect(p.primaryHover, _baseOf(p).primaryHover);
        expect(p.primaryActive, _baseOf(p).primaryActive);
      }
      for (final seed in const [Color(0xF2FEF9C3), Color(0x80FFFFFF)]) {
        expect(irisPalette.branded(seed).primary, seed);
      }
    });

    test('a primary that merges with its own palette is kept', () {
      for (final (palette, primary) in const [
        (irisDarkPalette, Color(0xFF111827)),
        (irisPalette, Color(0xFFFEF9C3)),
      ]) {
        final p = palette.copyWith(primary: primary);
        expect(p.branded(primary).primary, primary);
      }
      // A translucent one counts as it shows.
      final p = irisPalette.copyWith(primary: const Color(0x40155EEF));
      expect(_hex(p.branded(_white).primary), '#FFCCCCCC');
    });

    test('a light palette leaves a dark seed on its dark surfaces', () {
      for (final p in [
        irisPalette.copyWith(popoverSurface: const Color(0xFF1F2937)),
        irisPalette.copyWith(popoverSurface: const Color(0xFF18181B)),
        irisPalette.copyWith(background: const Color(0xFF111827)),
      ]) {
        expect(p.brightness, Brightness.light);
        for (final seed in _darkSeeds) {
          expect(p.branded(seed).primary, seed);
        }
        expect(p.branded(_white).primary, isNot(_white));
      }
    });

    test('a light palette with fairly dark surfaces', () {
      final sand = irisPalette.copyWith(
        background: const Color(0xFFC9C2B4),
        surface: const Color(0xFFD9D3C7),
        popoverSurface: const Color(0xFFE6E1D8),
      );
      expect(sand.brightness, Brightness.light);
      for (final seed in seeds) {
        final p = sand.branded(seed);
        _expectAtLeast(p.onPrimary, [p.primary], 4.5, _hex(seed));
        _expectLooksApart(p, _buttonSurfaces(p), _hex(seed));
      }

      // Text barely reads on what stands off a mid grey.
      const grey = Color(0xFFA0A0A0);
      final mid = irisPalette.copyWith(background: grey, surface: grey);
      expect(mid.brightness, Brightness.light);
      for (final seed in [...seeds, const Color(0xFF53B7B7)]) {
        final p = mid.branded(seed);
        _expectAtLeast(p.onPrimary, [p.primary], 4.5, _hex(seed));
      }
      // Never lighter, though that is nearer.
      final sage = mid.branded(const Color(0xFFC3CFC9));
      expect(relativeLuminance(sage.primary), lessThan(0.2));
    });

    test('a dark palette with fairly light surfaces', () {
      final slate = irisDarkPalette.copyWith(
        primary: const Color(0xFFA5B4FC),
        background: const Color(0xFF374151),
        surface: const Color(0xFF4B5563),
        popoverSurface: const Color(0xFF6B7280),
      );
      expect(slate.brightness, Brightness.dark);
      for (final seed in seeds) {
        final p = slate.branded(seed);
        _expectAtLeast(p.onPrimary, [p.primary], 4.5, _hex(seed));
        _expectStandsOff(p, slate, _buttonSurfaces(p), _hex(seed));
      }
    });

    test('a translucent raised fill counts as it shows over a card', () {
      const veil = Color(0x14FFFFFF);
      const glass = Color(0xCC2B2F3E);
      final translucent = irisDarkPalette.copyWith(
        popoverSurface: veil,
        modalSurface: glass,
      );
      final opaque = irisDarkPalette.copyWith(
        popoverSurface: Color.alphaBlend(veil, irisDarkPalette.surface),
        modalSurface: Color.alphaBlend(glass, irisDarkPalette.surface),
      );
      for (final seed in seeds) {
        final p = translucent.branded(seed);
        expect(p.primary, opaque.branded(seed).primary, reason: _hex(seed));
        _expectStandsOff(p, opaque, _buttonSurfaces(opaque), _hex(seed));
      }
    });

    test('the text reads where no fill also stands off every surface', () {
      // Only a mid grey, on which no text reads, stands off both.
      final p = irisDarkPalette.copyWith(
        primary: const Color(0xFF7A7A7A),
        background: const Color(0xFF3D3D3D),
        surface: const Color(0xFF3D3D3D),
        sheetSurface: const Color(0xFFCBCBCB),
      );
      for (final seed in seeds) {
        final branded = p.branded(seed);
        _expectAtLeast(branded.onPrimary, [branded.primary], 4.5, _hex(seed));
      }
      expect(p.branded(_darkSeeds.first).primary, _darkSeeds.first);
    });

    test('keeps a seed that already carries AA text', () {
      const violet = Color(0xFF7C3AED);
      expect(palettes.values.first.branded(violet).primary, violet);
    });

    test('re-derives the authored primary roles from the seed', () {
      const x = Color(0xFF123456);
      final authored = palettes.values.first.copyWith(
        onPrimary: x,
        primaryText: x,
        primaryHover: x,
        primaryActive: x,
        focusRing: x,
        controlAccent: x,
        onDanger: x,
      );
      final p = authored.branded(const Color(0xFF0D9488));
      expect(p.onPrimary, p.foregroundOn(p.primary));
      expect(p.primaryText, isNot(x));
      expect(p.primaryHover, isNot(x));
      expect(p.primaryActive, isNot(x));
      expect(p.focusRing, isNot(x));
      expect(p.controlAccent, p.primary);
      expect(p.onDanger, x);
    });
  });

  final light = _baseOf(palettes['Iris Light']!);

  group('copyWith and lerp', () {
    final dark = palettes['Iris Dark']!.copyWith(
      onPrimary: const Color(0xFF101010),
      focusRing: const Color(0xFFABCDEF),
      controlAccent: const Color(0xFFC4B5FD),
      chart: const [Color(0xFF111111), Color(0xFF222222), Color(0xFF333333)],
    );

    for (final MapEntry(key: name, value: p) in {
      ...palettes,
      'authored': dark,
    }.entries) {
      test('$name: copyWith() keeps every field', () {
        _expectSameFields(p.copyWith(), p);
      });
    }

    test('lerp returns the endpoints at t=0 and t=1', () {
      for (final (a, b) in [(light, dark), (dark, light)]) {
        _expectSameFields(AdminPalette.lerp(a, b, 0), a);
        _expectSameFields(AdminPalette.lerp(a, b, 1), b);
      }
    });

    test('a role neither side authored stays derived', () {
      final mid = AdminPalette.lerp(light, _baseOf(dark), 0.5);
      expect(mid.onPrimary, mid.foregroundOn(mid.primary));
      expect(
        mid.primaryText,
        mid.readableOn(
          mid.primary,
          surfaces: [mid.surface, mid.background, mid.primarySubtle],
        ),
      );
    });
  });

  group('tokens', () {
    test('elevation defaults by brightness, focus to 2/2', () {
      for (final MapEntry(key: name, value: p) in palettes.entries) {
        final tokens = AdminTokens.from(palette: p);
        expect(
          tokens.elevation,
          p.brightness == Brightness.dark
              ? defaultDarkElevation
              : defaultElevation,
          reason: name,
        );
        expect(tokens.focus, const AdminFocusSpec(width: 2, offset: 2));
      }
      const custom = AdminFocusSpec(width: 3, offset: 1);
      expect(AdminTokens.from(palette: light, focus: custom).focus, custom);
    });

    test('focus lerps with the tokens', () {
      final a = AdminTokens.from(palette: light);
      final b = a.copyWith(focus: const AdminFocusSpec(width: 4, offset: 0));
      expect(a.lerp(b, 0.5).focus, const AdminFocusSpec(width: 3, offset: 1));
    });

    testWidgets('context.focus reads the active tokens', (tester) async {
      const focus = AdminFocusSpec(width: 3, offset: 1);
      final tokens = AdminTokens.from(palette: light, focus: focus);
      late AdminFocusSpec read;
      await tester.pumpWidget(
        Theme(
          data: buildAppTheme(tokens),
          child: Builder(
            builder: (context) {
              read = context.focus;
              return const SizedBox();
            },
          ),
        ),
      );
      expect(read, focus);
    });
  });

  group('buildAppTheme', () {
    for (final MapEntry(key: name, value: tokens) in themed.entries) {
      test('$name maps the full scheme from the palette', () {
        final p = tokens.palette;
        final theme = buildAppTheme(tokens);
        final scheme = theme.colorScheme;
        expect(scheme.brightness, p.brightness);
        expect(scheme.primary, p.primary);
        expect(scheme.onPrimary, p.onPrimary);
        expect(scheme.surface, p.surface);
        expect(scheme.onSurface, p.foreground);
        expect(scheme.onSurfaceVariant, p.foregroundMuted);
        expect(scheme.outline, p.controlBorder);
        expect(scheme.outlineVariant, p.border);
        expect(scheme.inverseSurface, p.inverseSurface);
        expect(scheme.onInverseSurface, p.onInverseSurface);
        expect(scheme.error, p.danger);
        expect(scheme.onError, p.onDanger);
        expect(scheme.primaryContainer, p.primarySubtle);
        expect(scheme.onPrimaryContainer, p.primaryText);
        expect(scheme.secondaryContainer, p.softFill);
        expect(scheme.onSecondaryContainer, p.onSoft);
        expect(scheme.scrim, p.scrim);
        expect(scheme.shadow, p.shadow);
        expect(
          {
            scheme.surfaceContainerLowest,
            scheme.surfaceContainer,
            scheme.surfaceContainerHighest,
          },
          {p.surface, p.background, p.surfaceMuted},
        );
        expect(theme.textTheme.bodyMedium!.color, p.foreground);
        expect(theme.textTheme.displayLarge!.color, p.foreground);
        expect(theme.dividerTheme.color, p.border);
        expect(theme.cardTheme.color, p.surface);
        expect(theme.cardTheme.elevation, 0);
        expect(theme.snackBarTheme.backgroundColor, p.inverseSurface);
        expect(theme.visualDensity, VisualDensity.standard);
        expect(theme.materialTapTargetSize, MaterialTapTargetSize.shrinkWrap);
        expect(theme.extension<AdminTokens>(), same(tokens));
      });
    }

    for (final MapEntry(key: name, value: tokens) in themed.entries) {
      testWidgets('$name: the input theme and fieldInputDecoration agree', (
        tester,
      ) async {
        final theme = buildAppTheme(tokens);
        final spec = theme.inputDecorationTheme;
        late InputDecoration plain, invalid, chromeless;
        await tester.pumpWidget(
          Theme(
            data: theme,
            child: Builder(
              builder: (context) {
                plain = fieldInputDecoration(context, hint: 'Hint');
                invalid = fieldInputDecoration(context, invalid: true);
                return ChromelessFieldScope(
                  child: Builder(
                    builder: (context) {
                      chromeless = fieldInputDecoration(context);
                      return const SizedBox();
                    },
                  ),
                );
              },
            ),
          ),
        );

        final p = tokens.palette;
        final radius = tokens.radii.radius;
        InputBorder? themed(Set<WidgetState> states) =>
            WidgetStateProperty.resolveAs(spec.border, states);
        InputBorder? field(InputDecoration d, Set<WidgetState> states) =>
            WidgetStateProperty.resolveAs(d.border, states);
        const hovered = {WidgetState.hovered};
        const focused = {WidgetState.focused};
        const disabled = {WidgetState.disabled};
        const error = {WidgetState.error};
        const focusedError = {WidgetState.error, WidgetState.focused};

        expect(themed({}), _outline(p.controlBorder, 1, radius));
        expect(
          themed(hovered),
          _outline(
            Color.alphaBlend(
              p.foreground.withValues(alpha: 0.3),
              p.controlBorder,
            ),
            1,
            radius,
          ),
        );
        expect(themed(focused), _outline(p.focusRing, 1.5, radius));
        expect(
          themed(disabled),
          _outline(Color.lerp(p.border, p.controlBorder, 0.5)!, 1, radius),
        );
        expect(themed(error), _outline(p.danger, 1.5, radius));
        expect(themed(focusedError), _outline(p.danger, 1.5, radius));

        // One stateful border, so the theme's hover reaches kit fields; no
        // per-state border that would pin a state's look.
        for (final states in [
          <WidgetState>{},
          hovered,
          focused,
          disabled,
          error,
          focusedError,
        ]) {
          expect(field(plain, states), themed(states), reason: '$states');
        }
        for (final d in [plain, invalid]) {
          expect(d.enabledBorder, isNull);
          expect(d.focusedBorder, isNull);
          expect(d.disabledBorder, isNull);
          expect(d.errorBorder, isNull);
          expect(d.focusedErrorBorder, isNull);
        }
        expect(field(invalid, {}), themed(error));
        expect(field(invalid, hovered), themed(error));
        expect(field(invalid, focused), themed(focusedError));

        expect(plain.contentPadding, spec.contentPadding);
        expect(
          plain.contentPadding,
          const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        );
        Color? fill(InputDecoration d, Set<WidgetState> states) =>
            WidgetStateProperty.resolveAs(d.fillColor, states);
        expect(fill(plain, {}), p.fieldFill);
        expect(fill(plain, disabled), fieldFillColor(p, disabled));
        expect(WidgetStateProperty.resolveAs(spec.fillColor, {}), p.fieldFill);
        expect(plain.filled, spec.filled);
        expect(plain.isDense, spec.isDense);
        expect(plain.hintStyle!.color, spec.hintStyle!.color);
        expect(plain.hintStyle!.color, p.placeholder);
        expect(plain.hintStyle!.fontSize, tokens.typography.fieldText.fontSize);

        for (final border in [
          chromeless.border,
          chromeless.enabledBorder,
          chromeless.focusedBorder,
          chromeless.disabledBorder,
          chromeless.errorBorder,
          chromeless.focusedErrorBorder,
        ]) {
          expect(border, InputBorder.none);
        }
        expect(chromeless.filled, isFalse);
      });
    }

    testWidgets("a field's own border is not overridden by the theme", (
      tester,
    ) async {
      final tokens = themed['Iris Light']!;
      final own = OutlineInputBorder(borderRadius: BorderRadius.circular(3));
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(tokens),
          home: Material(
            child: Column(
              children: [
                const TextField(
                  autofocus: true,
                  decoration: InputDecoration(border: InputBorder.none),
                ),
                TextField(decoration: InputDecoration(border: own)),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      final decorations = [
        for (final d in tester.widgetList<InputDecorator>(
          find.byType(InputDecorator),
        ))
          d.decoration,
      ];
      expect(decorations[0].border, InputBorder.none);
      expect(decorations[0].focusedBorder, isNull);
      expect(decorations[0].enabledBorder, isNull);
      expect(decorations[1].border, own);
      expect(decorations[1].focusedBorder, isNull);
      expect(decorations[1].enabledBorder, isNull);
    });
  });

  testWidgets('severityStyleOf fills the text-safe and on-accent roles', (
    tester,
  ) async {
    final tokens = themed['Iris Light']!;
    final p = tokens.palette;
    final styles = <Severity, SeverityStyle>{};
    await tester.pumpWidget(
      Theme(
        data: buildAppTheme(tokens),
        child: Builder(
          builder: (context) {
            for (final s in Severity.values) {
              styles[s] = severityStyleOf(context, s);
            }
            return const SizedBox();
          },
        ),
      ),
    );
    for (final (severity, accent, foreground, onAccent) in [
      (Severity.info, p.info, p.infoText, p.onInfo),
      (Severity.success, p.success, p.successText, p.onSuccess),
      (Severity.warning, p.warning, p.warningText, p.onWarning),
      (Severity.danger, p.danger, p.dangerText, p.onDanger),
    ]) {
      final style = styles[severity]!;
      expect(style.accent, accent);
      expect(style.surface, p.statusFill(accent));
      expect(style.border, p.statusBorder(accent));
      expect(style.foreground, foreground);
      expect(style.onAccent, onAccent);
    }
  });
}

/// Every optional role, read through its resolving getter.
final _authoredRoles = <String, Object Function(AdminPalette)>{
  'onPrimary': (p) => p.onPrimary,
  'onDanger': (p) => p.onDanger,
  'onSuccess': (p) => p.onSuccess,
  'onWarning': (p) => p.onWarning,
  'onInfo': (p) => p.onInfo,
  'primaryText': (p) => p.primaryText,
  'dangerText': (p) => p.dangerText,
  'successText': (p) => p.successText,
  'infoText': (p) => p.infoText,
  'primaryHover': (p) => p.primaryHover,
  'primaryActive': (p) => p.primaryActive,
  'dangerHover': (p) => p.dangerHover,
  'dangerActive': (p) => p.dangerActive,
  'focusRing': (p) => p.focusRing,
  'controlBorder': (p) => p.controlBorder,
  'controlAccent': (p) => p.controlAccent,
  'placeholder': (p) => p.placeholder,
  'scrim': (p) => p.scrim,
  'shadow': (p) => p.shadow,
  'chart': (p) => p.chart,
  'listHighlight': (p) => p.listHighlight,
  'separator': (p) => p.separator,
  'navSelectedFill': (p) => p.navSelectedFill,
  'navHoverFill': (p) => p.navHoverFill,
  'navSelectedText': (p) => p.navSelectedText,
  'navIndicator': (p) => p.navIndicator,
  'fieldFill': (p) => p.fieldFill,
  'fieldFillHover': (p) => p.fieldFillHover,
  'fieldRule': (p) => p.fieldRule,
  'softFill': (p) => p.softFill,
  'onSoft': (p) => p.onSoft,
  'neutralFill': (p) => p.neutralFill,
  'neutralFillHover': (p) => p.neutralFillHover,
  'neutralFillActive': (p) => p.neutralFillActive,
  'onNeutralFill': (p) => p.onNeutralFill,
};

/// Every colour a palette exposes: the base fields, then the optional roles.
final _fields = <String, Object Function(AdminPalette)>{
  'primary': (p) => p.primary,
  'primaryStrong': (p) => p.primaryStrong,
  'primarySubtle': (p) => p.primarySubtle,
  'primaryFaint': (p) => p.primaryFaint,
  'surface': (p) => p.surface,
  'background': (p) => p.background,
  'surfaceMuted': (p) => p.surfaceMuted,
  'foreground': (p) => p.foreground,
  'foregroundSecondary': (p) => p.foregroundSecondary,
  'foregroundMuted': (p) => p.foregroundMuted,
  'foregroundSubtle': (p) => p.foregroundSubtle,
  'foregroundFaint': (p) => p.foregroundFaint,
  'border': (p) => p.border,
  'borderSubtle': (p) => p.borderSubtle,
  'success': (p) => p.success,
  'warning': (p) => p.warning,
  'danger': (p) => p.danger,
  'warningText': (p) => p.warningText,
  'info': (p) => p.info,
  'highlight': (p) => p.highlight,
  'modifiedFill': (p) => p.modifiedFill,
  'tabDivider': (p) => p.tabDivider,
  ..._authoredRoles,
  'onControlAccent': (p) => p.onControlAccent,
  'controlAccentHover': (p) => p.controlAccentHover,
  'foregroundMutedOnTint': (p) => p.foregroundMutedOnTint,
  'syntax': (p) => p.syntax,
};

/// The tinted fills supporting text sits on: [AdminPalette.foregroundMutedOnTint]
/// reaches 4.5:1 on each.
List<Color> _tints(AdminPalette p) => [
  p.surface,
  p.background,
  p.surfaceMuted,
  p.primarySubtle,
  p.primaryFaint,
  p.listHighlight,
  p.tableRowSelected,
  p.tableRowSelectedHover,
  Color.alphaBlend(p.hoverOverlay, p.surface),
];

void _expectSameFields(AdminPalette actual, AdminPalette expected) {
  for (final MapEntry(key: name, value: read) in _fields.entries) {
    expect(read(actual), read(expected), reason: name);
  }
}

/// [p]'s base colours alone, with every optional role left to derive.
AdminPalette _baseOf(AdminPalette p) => AdminPalette(
  primary: p.primary,
  primaryStrong: p.primaryStrong,
  primarySubtle: p.primarySubtle,
  primaryFaint: p.primaryFaint,
  surface: p.surface,
  background: p.background,
  surfaceMuted: p.surfaceMuted,
  foreground: p.foreground,
  foregroundSecondary: p.foregroundSecondary,
  foregroundMuted: p.foregroundMuted,
  foregroundSubtle: p.foregroundSubtle,
  foregroundFaint: p.foregroundFaint,
  border: p.border,
  borderSubtle: p.borderSubtle,
  success: p.success,
  warning: p.warning,
  danger: p.danger,
  warningText: p.warningText,
  info: p.info,
  highlight: p.highlight,
  modifiedFill: p.modifiedFill,
  tabDivider: p.tabDivider,
);

void _expectAtLeast(
  Color color,
  List<Color> surfaces,
  double min, [
  String why = '',
]) {
  for (final surface in surfaces) {
    expect(
      contrastRatio(color, surface),
      greaterThanOrEqualTo(min),
      reason: '$why ${_hex(color)} on ${_hex(surface)}',
    );
  }
}

/// What a button lies on: the page, a card, a menu, a dialog and a sheet.
List<Color> _buttonSurfaces(AdminPalette p) => [
  p.background,
  p.surface,
  p.popoverSurface,
  p.modalSurface,
  p.sheetSurface,
];

/// [branded]'s primary has with each of [surfaces] the contrast [base]'s own
/// has, 2.5:1 at most.
void _expectStandsOff(
  AdminPalette branded,
  AdminPalette base,
  List<Color> surfaces,
  String why,
) {
  for (final surface in surfaces) {
    final floor = math.min(2.5, contrastRatio(base.primary, surface));
    _expectAtLeast(branded.primary, [surface], floor, why);
  }
}

/// [branded]'s primary still stands off when hovered and pressed, as far as
/// [base]'s own does or by 2:1 and 1.7:1. Both steps go one way, can be seen
/// and carry the text, and so does the control accent when hovered.
void _expectSmallSteps(AdminPalette branded, AdminPalette base, String why) {
  final AdminPalette(:primary, :primaryHover, :primaryActive) = branded;
  final steps =
      '$why: ${_hex(primary)}, ${_hex(primaryHover)}, '
      '${_hex(primaryActive)}';
  for (final surface in _buttonSurfaces(base)) {
    for (final (fill, own, floor) in [
      (primaryHover, base.primaryHover, 2.0),
      (primaryActive, base.primaryActive, 1.7),
    ]) {
      final least = math.min(floor, contrastRatio(own, surface));
      _expectAtLeast(fill, [surface], least, steps);
    }
  }
  _expectAtLeast(branded.onPrimary, [primaryHover, primaryActive], 4.5, steps);
  // The smallest steps a shipped palette's own primary takes.
  _expectAtLeast(primaryHover, [primary], 1.12, steps);
  _expectAtLeast(primaryActive, [primaryHover], 1.03, steps);

  double sign(Color from, Color to) =>
      (relativeLuminance(to) - relativeLuminance(from)).sign;
  final way = sign(primary, primaryHover);
  expect(sign(primaryHover, primaryActive), way, reason: steps);

  // A picked day's number is drawn on the accent, and a checked box beside a
  // button that gets lighter stays as clear as it.
  final AdminPalette(:controlAccent, :controlAccentHover) = branded;
  final accent = '$steps; ${_hex(controlAccent)}, ${_hex(controlAccentHover)}';
  _expectAtLeast(branded.onControlAccent, [controlAccentHover], 4.5, accent);
  if (way > 0) {
    _expectAtLeast(
      controlAccentHover,
      [branded.surface, branded.background],
      2.5,
      accent,
    );
  }
}

OutlineInputBorder _outline(Color color, double width, double radius) =>
    OutlineInputBorder(
      borderRadius: BorderRadius.circular(radius),
      borderSide: BorderSide(color: color, width: width),
      gapPadding: 0,
    );

double _distance(Color a, Color b) => math.sqrt(
  math.pow(a.r - b.r, 2) + math.pow(a.g - b.g, 2) + math.pow(a.b - b.b, 2),
);

/// [p]'s primary looks as unlike each of [surfaces] as #CDCDCD does white.
void _expectLooksApart(AdminPalette p, Iterable<Color> surfaces, String why) {
  for (final surface in surfaces) {
    expect(
      _unlike(p.primary, surface),
      greaterThanOrEqualTo(0.15),
      reason: '$why: ${_hex(p.primary)} on ${_hex(surface)}',
    );
  }
}

/// The distance of two opaque colours in Oklab.
double _unlike(Color a, Color b) {
  List<double> lab(Color c) {
    final rgb = [
      for (final v in [c.r, c.g, c.b])
        v <= 0.04045 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4),
    ];
    List<double> times(List<List<double>> rows, List<num> by) => [
      for (final row in rows) row[0] * by[0] + row[1] * by[1] + row[2] * by[2],
    ];
    final cones = times(const [
      [0.4122214708, 0.5363325363, 0.0514459929],
      [0.2119034982, 0.6806995451, 0.1073969566],
      [0.0883024619, 0.2817188376, 0.6299787005],
    ], rgb);
    return times(
      const [
        [0.2104542553, 0.7936177850, -0.0040720468],
        [1.9779984951, -2.4285922050, 0.4505937099],
        [0.0259040371, 0.7827717662, -0.8086757660],
      ],
      [for (final v in cones) math.pow(v, 1 / 3)],
    );
  }

  final (x, y) = (lab(a), lab(b));
  return math.sqrt(
    [for (var i = 0; i < 3; i++) math.pow(x[i] - y[i], 2)]
        .reduce((a, b) => a + b),
  );
}

double _hueGap(double a, double b) {
  final gap = (a - b).abs() % 360;
  return math.min(gap, 360 - gap);
}

String _hex(Color c) =>
    '#${c.toARGB32().toRadixString(16).padLeft(8, '0').toUpperCase()}';
