import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// Actions at a sidebar's foot, drawn as its items are.

void main() {
  late List<String> ran;

  Future<void> pumpSidebar(WidgetTester tester, {bool collapsed = false}) {
    ran = [];
    return tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(irisTheme.tokens),
        home: Scaffold(
          body: Row(
            children: [
              Sidebar(
                collapsed: collapsed,
                entries: const [
                  NavItem('Pages', icon: Icons.description_outlined),
                ],
                footer: SidebarActions([
                  SidebarAction(
                    'Collapse',
                    icon: Icons.keyboard_double_arrow_left,
                    onTap: () => ran.add('Collapse'),
                  ),
                  SidebarAction(
                    'Sign out',
                    icon: Icons.logout,
                    onTap: () => ran.add('Sign out'),
                  ),
                ]),
              ),
            ],
          ),
        ),
      ),
    );
  }

  testWidgets('expanded, each action is a row with its label that runs it', (
    tester,
  ) async {
    await pumpSidebar(tester);
    expect(find.text('Collapse'), findsOneWidget);
    await tester.tap(find.text('Sign out'));
    expect(ran, ['Sign out']);
  });

  testWidgets("an action's row is a nav item's height, at its left edge", (
    tester,
  ) async {
    await pumpSidebar(tester);
    final item = find.ancestor(
      of: find.text('Pages'),
      matching: find.byType(Tappable),
    );
    final action = find.ancestor(
      of: find.text('Sign out'),
      matching: find.byType(Tappable),
    );
    expect(tester.getSize(action).height, tester.getSize(item).height);
    expect(tester.getTopLeft(action).dx, tester.getTopLeft(item).dx);
    expect(
      tester.getTopLeft(find.text('Sign out')).dx,
      tester.getTopLeft(find.text('Pages')).dx,
    );
  });

  testWidgets('in the rail, an action is its icon, named by its tooltip and '
      'for assistive technology', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpSidebar(tester, collapsed: true);
    expect(find.text('Sign out'), findsNothing);
    expect(find.byIcon(Icons.logout), findsOneWidget);
    expect(find.bySemanticsLabel('Sign out'), findsOneWidget);
    expect(
      find.ancestor(of: find.byIcon(Icons.logout), matching: find.byType(Tip)),
      findsOneWidget,
    );
    await tester.tap(find.byIcon(Icons.keyboard_double_arrow_left));
    expect(ran, ['Collapse']);
    semantics.dispose();
  });

  testWidgets('Tab reaches each action in turn', (tester) async {
    await pumpSidebar(tester);
    final focused = <String>[];
    for (var i = 0; i < 4; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final label = FocusManager.instance.primaryFocus?.debugLabel;
      if (label != null) focused.add(label);
    }
    expect(focused, containsAllInOrder(['SidebarAction 0', 'SidebarAction 1']));
  });
}
