import 'package:admin_ui/admin_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// A sidebar item led by a widget of the app's in its icon's place.

const _small = Key('small');
const _wide = Key('wide');

void main() {
  late AdminPalette colors;

  /// An item led by an icon, one by a box as wide as the icon, one by a
  /// 24px avatar, and an inert one led by text.
  Future<void> pump(
    WidgetTester tester, {
    bool collapsed = false,
    Object? selected,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(defaultTokens),
        home: Scaffold(
          body: Row(
            children: [
              Sidebar(
                collapsed: collapsed,
                selected: selected,
                entries: [
                  NavItem(
                    'Overview',
                    icon: Icons.dashboard_outlined,
                    value: 'overview',
                    onTap: () {},
                  ),
                  NavItem(
                    'Reports',
                    leading: const Icon(Icons.bar_chart, key: _small),
                    value: 'reports',
                    onTap: () {},
                  ),
                  NavItem(
                    'Acme Labs',
                    leading: const Avatar(
                      key: _wide,
                      name: 'Acme Labs',
                      size: 24,
                    ),
                    value: 'acme',
                    onTap: () {},
                  ),
                  const NavItem('Archive', leading: Text('AR')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    colors = tester.element(find.byType(Sidebar)).colors;
  }

  double glyphOf(WidgetTester tester) => tester
      .element(find.byType(Sidebar))
      .shellStyle
      .itemIconSizeOf(tester.element(find.byType(Sidebar)).iconSizes);

  Color? iconColor(WidgetTester tester, Key key) =>
      IconTheme.of(tester.element(find.byKey(key))).color;

  testWidgets('it stands in the icon\'s place, and one as wide as the icon '
      'lines its label up with the icons\'', (tester) async {
    await pump(tester);
    final overview = tester.getTopLeft(find.text('Overview')).dx;
    expect(tester.getTopLeft(find.text('Reports')).dx, overview);
    expect(
      tester.getTopLeft(find.byKey(_small)).dx,
      tester.getTopLeft(find.byIcon(Icons.dashboard_outlined)).dx,
    );
    expect(tester.getSize(find.byKey(_small)).width, glyphOf(tester));
  });

  testWidgets('a wider one keeps its width, and its label follows it', (
    tester,
  ) async {
    await pump(tester);
    expect(tester.getSize(find.byKey(_wide)), const Size(24, 24));
    final overview = tester.getTopLeft(find.text('Overview')).dx;
    expect(
      tester.getTopLeft(find.text('Acme Labs')).dx,
      overview + 24 - glyphOf(tester),
    );
  });

  testWidgets('its icon takes the row\'s glyph size and colour, current or '
      'not', (tester) async {
    await pump(tester, selected: 'reports');
    expect(
      IconTheme.of(tester.element(find.byKey(_small))).size,
      glyphOf(tester),
    );
    expect(iconColor(tester, _small), colors.navSelectedText);

    await pump(tester, selected: 'overview');
    expect(iconColor(tester, _small), colors.foregroundSecondary);
    expect(
      tester.widget<Icon>(find.byIcon(Icons.dashboard_outlined)).color,
      colors.navSelectedText,
    );
  });

  testWidgets('text in it takes the row\'s colour, inert too', (tester) async {
    await pump(tester);
    expect(
      DefaultTextStyle.of(tester.element(find.text('AR'))).style.color,
      colors.foregroundSubtle,
    );
  });

  testWidgets('no taller than its row', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(defaultTokens),
        home: Scaffold(
          body: Row(
            children: [
              Sidebar(
                entries: [
                  NavItem(
                    'Tall',
                    leading: const SizedBox(key: _wide, width: 80, height: 80),
                    onTap: () {},
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final style = tester.element(find.byType(Sidebar)).shellStyle;
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byKey(_wide)), Size.square(style.itemHeight));
  });

  testWidgets('in the rail it is the row, centred, its label in the tip', (
    tester,
  ) async {
    await pump(tester, collapsed: true);
    expect(find.text('Acme Labs'), findsNothing);
    final avatar = tester.getCenter(find.byKey(_wide)).dx;
    final icon = tester.getCenter(find.byIcon(Icons.dashboard_outlined)).dx;
    expect(avatar, closeTo(icon, 0.01));
    expect(
      find.byWidgetPredicate((w) => w is Tip && w.message == 'Acme Labs'),
      findsOne,
    );
  });

  testWidgets('the row is named by its label alone', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester);
    expect(find.bySemanticsLabel('Acme Labs'), findsOne);
    expect(find.bySemanticsLabel('AR'), findsNothing);
    semantics.dispose();
  });

  test('it takes an icon or a leading widget, one of the two', () {
    expect(() => NavItem('None'), throwsAssertionError);
    expect(
      () => NavItem('Both', icon: Icons.add, leading: const Text('B')),
      throwsAssertionError,
    );
  });
}
