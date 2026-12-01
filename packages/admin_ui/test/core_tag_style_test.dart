import 'package:admin_ui/admin_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// A tag's label, set by the theme.

Future<void> _pump(WidgetTester tester, AdminTokens tokens, Widget child) =>
    tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(tokens),
        themeAnimationDuration: Duration.zero,
        home: Scaffold(body: Center(child: child)),
      ),
    );

TextStyle _label(WidgetTester tester, String text) =>
    tester.widget<Text>(find.text(text)).style!;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test("the defaults are the kit's own: the caption at semibold", () {
    const style = AdminTagStyle();
    expect(style.labelSize, isNull);
    expect(style.labelWeight, FontWeight.w600);
    for (final theme in adminThemes) {
      for (final tokens in [theme.tokens, ?theme.dark]) {
        final type = tokens.typography;
        expect(tokens.tag, style, reason: theme.name);
        expect(
          style.labelStyleOf(type),
          type.weighted(type.caption, FontWeight.w600),
          reason: theme.name,
        );
      }
    }
  });

  testWidgets("every shipped theme's tags are set as they were", (
    tester,
  ) async {
    for (final theme in adminThemes) {
      final tokens = theme.tokens;
      final type = tokens.typography;
      await _pump(tester, tokens, const Tag('Shipped', dot: true));
      final label = _label(tester, 'Shipped');
      final before = type.weighted(type.caption, FontWeight.w600);
      expect(
        (label.fontSize, label.fontWeight, label.fontFamily, label.height),
        (before.fontSize, before.fontWeight, before.fontFamily, before.height),
        reason: theme.name,
      );
    }
  });

  testWidgets("a theme's size and weight reach the label, and the pill "
      'follows it', (tester) async {
    await _pump(tester, defaultTokens, const Tag('Draft'));
    final caption = _label(tester, 'Draft');
    final before = tester.getSize(find.byType(Tag));

    const small = AdminTagStyle(labelSize: 10, labelWeight: FontWeight.w700);
    await _pump(
      tester,
      defaultTokens.copyWith(tag: small),
      const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Tag('Draft'),
          Tag('Removable', onRemove: _noop),
          Tag('Solid', variant: TagVariant.solid),
        ],
      ),
    );
    for (final text in ['Draft', 'Removable', 'Solid']) {
      final label = _label(tester, text);
      expect(label.fontSize, 10, reason: text);
      expect(label.fontWeight, FontWeight.w700, reason: text);
      expect(label.fontFamily, caption.fontFamily, reason: text);
    }
    final after = tester.getSize(find.byType(Tag).first);
    expect(after.height, lessThan(before.height));
    expect(after.width, lessThan(before.width));
  });

  test('value semantics', () {
    const style = AdminTagStyle();
    const small = AdminTagStyle(labelSize: 10, labelWeight: FontWeight.w700);
    expect(style.copyWith(), style);
    expect(style.copyWith().hashCode, style.hashCode);
    expect(style.copyWith(labelSize: 10, labelWeight: FontWeight.w700), small);
    expect(small, isNot(style));
    expect(AdminTagStyle.lerp(style, small, 0.5).labelSize, 10);
    expect(
      AdminTagStyle.lerp(small, small.copyWith(labelSize: 12), 0.5).labelSize,
      11,
    );
    expect(AdminTagStyle.lerp(style, small, 0.4).labelWeight, FontWeight.w600);
    expect('$small', allOf(contains('10'), contains('700')));
  });

  test('AdminTokens and AdminTheme.from carry it', () {
    const small = AdminTagStyle(labelSize: 10);
    final plain = AdminTokens.from(palette: irisPalette);
    final tokens = AdminTokens.from(palette: irisPalette, tag: small);
    expect(plain.tag, const AdminTagStyle());
    expect(tokens.tag, small);
    expect(plain.copyWith(tag: small), tokens);
    expect(tokens.hashCode, plain.copyWith(tag: small).hashCode);
    expect(tokens.branded(const Color(0xFF0D9488)).tag, small);
    expect(plain.lerp(tokens, 0.5).tag, small);

    final theme = AdminTheme.from(
      name: 'Test',
      palette: irisPalette,
      dark: irisDarkPalette,
      tag: small,
    );
    expect(theme.tokens.tag, small);
    expect(theme.dark!.tag, small);
    expect(theme.branded('Teal', const Color(0xFF0D9488)).dark!.tag, small);
  });
}

void _noop() {}
