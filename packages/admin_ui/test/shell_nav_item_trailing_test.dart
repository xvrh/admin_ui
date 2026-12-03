import 'package:admin_ui/admin_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// A sidebar item ended by a widget of the app's in its badge's place.

const _counts = Key('counts');

void main() {
  Future<void> pump(WidgetTester tester, {bool collapsed = false}) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(defaultTokens),
        home: Scaffold(
          body: Row(
            children: [
              Sidebar(
                collapsed: collapsed,
                entries: [
                  NavItem(
                    'Inbox',
                    icon: Icons.inbox_outlined,
                    trailing: const Row(
                      key: _counts,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ColoredBox(color: Color(0xFFFF5F38), child: Text('2')),
                        SizedBox(width: 4),
                        Text('7'),
                      ],
                    ),
                    trailingLabel: '2 urgent, 7 to read',
                    onTap: () {},
                  ),
                  NavItem(
                    'Archive',
                    icon: Icons.archive_outlined,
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
  }

  testWidgets('it ends the row, after the label', (tester) async {
    await pump(tester);
    expect(find.byKey(_counts), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(_counts)).dx,
      greaterThanOrEqualTo(tester.getTopRight(find.text('Inbox')).dx),
    );
  });

  testWidgets('text in it that sets no colour takes the row\'s', (
    tester,
  ) async {
    await pump(tester);
    final colors = tester.element(find.byType(Sidebar)).colors;
    expect(
      DefaultTextStyle.of(tester.element(find.text('7'))).style.color,
      colors.foregroundSecondary,
    );
  });

  testWidgets('the row is read with what it shows', (tester) async {
    final semantics = tester.ensureSemantics();
    await pump(tester);
    expect(find.bySemanticsLabel('Inbox, 2 urgent, 7 to read'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('the collapsed rail hides it, as it hides a badge', (
    tester,
  ) async {
    await pump(tester, collapsed: true);
    expect(find.byKey(_counts), findsNothing);
  });

  test('an item takes a badge or a trailing widget, not both', () {
    expect(
      () => NavItem(
        'Both',
        icon: Icons.add,
        badge: '3',
        trailing: const Text('3'),
      ),
      throwsAssertionError,
    );
  });
}
