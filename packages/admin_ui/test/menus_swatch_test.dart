import 'package:admin_ui/admin_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _paper = Color(0xFFFCFCFD);
const _ink = Color(0xFF15181D);

void main() {
  Future<void> open(
    WidgetTester tester,
    List<MenuEntry> entries, {
    ThemeData? theme,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: theme ?? buildAppTheme(defaultTokens),
        home: Scaffold(
          body: Center(
            child: Menu(
              entries: entries,
              builder: (context, c) =>
                  TextButton(onPressed: c.toggle, child: const Text('Tint')),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Tint'));
    await tester.pumpAndSettle();
  }

  Finder swatch(Color fill) => find.byWidgetPredicate(
    (widget) =>
        widget is DecoratedBox &&
        widget.decoration is BoxDecoration &&
        (widget.decoration as BoxDecoration).color == fill,
  );

  testWidgets('labels line up beside a swatch, an icon or neither', (
    tester,
  ) async {
    await open(tester, [
      MenuItem('None', onSelect: () {}),
      MenuItem('Paper', swatch: _paper, onSelect: () {}),
      MenuItem('Edit tints', icon: Icons.palette_outlined, onSelect: () {}),
    ]);
    final left = tester.getRect(find.text('Paper')).left;
    expect(tester.getRect(find.text('None')).left, left);
    expect(tester.getRect(find.text('Edit tints')).left, left);
    expect(
      tester.getCenter(swatch(_paper)).dx,
      tester.getCenter(find.byIcon(Icons.palette_outlined)).dx,
    );
  });

  testWidgets('an icon widget takes an icon\'s place, size and colour', (
    tester,
  ) async {
    IconThemeData? glyph;
    await open(tester, [
      MenuItem(
        'Glyph',
        iconWidget: Builder(
          builder: (context) {
            glyph = IconTheme.of(context);
            return const Placeholder();
          },
        ),
        onSelect: () {},
      ),
      MenuItem('Edit tints', icon: Icons.palette_outlined, onSelect: () {}),
      MenuItem('None', onSelect: () {}),
    ]);
    final icon = find.byIcon(Icons.palette_outlined);
    expect(glyph!.size, tester.widget<Icon>(icon).size);
    expect(glyph!.color, tester.widget<Icon>(icon).color);
    expect(
      tester.getRect(find.byType(Placeholder)).left,
      tester.getRect(icon).left,
    );
    expect(tester.getSize(find.byType(Placeholder)), tester.getSize(icon));
    expect(
      tester.getRect(find.text('None')).left,
      tester.getRect(find.text('Glyph')).left,
    );
  });

  testWidgets('a swatch alone makes the column', (tester) async {
    await open(tester, [
      MenuItem('None', onSelect: () {}),
      MenuItem('Paper', swatch: _paper, onSelect: () {}),
    ]);
    expect(
      tester.getRect(find.text('None')).left,
      tester.getRect(find.text('Paper')).left,
    );
  });

  testWidgets('a checked item keeps its check at the end', (tester) async {
    String? picked;
    await open(tester, [
      MenuItem(
        'Paper',
        swatch: _paper,
        checked: true,
        onSelect: () => picked = 'Paper',
      ),
      MenuItem(
        'Ink',
        swatch: _ink,
        checked: false,
        onSelect: () => picked = 'Ink',
      ),
    ]);
    final check = find.byIcon(const AdminIcons().check);
    expect(check, findsOneWidget);
    expect(
      tester.getRect(check).left,
      greaterThan(tester.getRect(find.text('Paper')).right),
    );
    expect(
      tester.getCenter(check).dy,
      moreOrLessEquals(tester.getCenter(swatch(_paper)).dy, epsilon: 0.5),
    );
    await tester.tap(find.text('Ink'));
    await tester.pumpAndSettle();
    expect(picked, 'Ink');
  });

  for (final theme in adminThemes) {
    for (final tokens in [theme.tokens, theme.dark!]) {
      testWidgets('${theme.name} ${tokens.palette.brightness.name}: a fill of '
          "the menu's own colour is outlined", (tester) async {
        final menu = tokens.palette.popoverSurface;
        await open(tester, [
          MenuItem('Same', swatch: menu, onSelect: () {}),
        ], theme: buildAppTheme(tokens));
        final box = tester.widget<DecoratedBox>(
          find.descendant(
            of: find.ancestor(
              of: find.text('Same'),
              matching: find.byType(Row),
            ),
            matching: swatch(menu),
          ),
        );
        final outline = (box.decoration as BoxDecoration).border! as Border;
        expect(contrastRatio(outline.top.color, menu), greaterThan(1.4));
      });
    }
  }
}
