import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A menu with no trigger of its own, opened by a shortcut around a caret,
/// as a text editor opens its block menu.
void main() {
  late PopoverController menu;
  final opened = <bool>[];
  final chosen = <String>[];

  Future<void> pump(WidgetTester tester) async {
    opened.clear();
    chosen.clear();
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(defaultTokens),
        home: Scaffold(
          body: CallbackShortcuts(
            bindings: {
              const SingleActivator(
                LogicalKeyboardKey.slash,
                control: true,
              ): () =>
                  menu.openAt(const Rect.fromLTWH(120, 500, 2, 20)),
            },
            child: Stack(
              children: [
                const TextField(autofocus: true),
                Menu(
                  onOpenChanged: opened.add,
                  entries: [
                    MenuSubmenu(
                      'Turn into',
                      entries: [
                        for (final name in ['Text', 'Heading', 'Quote'])
                          MenuItem(name, onSelect: () => chosen.add(name)),
                      ],
                    ),
                    MenuItem('Duplicate', onSelect: () => chosen.add('dup')),
                    MenuItem('Delete', onSelect: () => chosen.add('del')),
                  ],
                  builder: (context, c) {
                    menu = c;
                    return const SizedBox.shrink();
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> shortcut(WidgetTester tester) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.slash);
    await tester.pumpAndSettle();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.slash);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
  }

  testWidgets('opens around the caret, on its first item, from the keys', (
    tester,
  ) async {
    await pump(tester);
    await shortcut(tester);

    expect(opened, [true]);
    final surface = tester.getRect(find.byType(PopoverMenuSurface));
    // Too little room below the caret's line: above its top, lined up with
    // its start.
    expect(surface.bottom, lessThanOrEqualTo(500));
    expect(surface.left, 120);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(chosen, ['dup']);
    expect(opened, [true, false]);
  });

  testWidgets('a submenu opening leaves its parent where it is', (
    tester,
  ) async {
    await pump(tester);
    await shortcut(tester);
    final parent = tester.getRect(find.byType(PopoverMenuSurface));

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(find.text('Heading'), findsOneWidget);
    expect(tester.getRect(find.byType(PopoverMenuSurface).first), parent);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(chosen, ['Heading']);
  });

  testWidgets('Escape closes it and tells the host', (tester) async {
    await pump(tester);
    await shortcut(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(PopoverMenuSurface), findsNothing);
    expect(opened, [true, false]);
    expect(chosen, isEmpty);
  });
}
