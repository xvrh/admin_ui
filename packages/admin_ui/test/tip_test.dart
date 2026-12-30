import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'painted_ring.dart';

const _desktops = TargetPlatformVariant({
  TargetPlatform.macOS,
  TargetPlatform.windows,
});

Widget _host(Widget child) => MaterialApp(
  theme: buildAppTheme(defaultTokens),
  home: Scaffold(body: Center(child: child)),
);

void main() {
  testWidgets('wraps the child in a Tooltip carrying the message', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Tip(message: 'Settings', child: Icon(Icons.settings)),
        ),
      ),
    );

    expect(find.byIcon(Icons.settings), findsOneWidget);
    final tooltip = tester.widget<Tooltip>(find.byType(Tooltip));
    expect(tooltip.message, 'Settings');
  });

  testWidgets('keyboard focus inside the child opens it; leaving closes it', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Tip(
              message: 'Settings',
              child: Button('Open', onPressed: () {}),
            ),
            Tip(
              message: 'Help',
              child: Button('Help me', onPressed: () {}),
            ),
          ],
        ),
      ),
    );
    expect(find.text('Settings'), findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsNothing);
    expect(find.text('Help'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Help'), findsNothing);
  });

  testWidgets('focus without the keyboard highlight leaves it closed', (
    tester,
  ) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await tester.pumpWidget(
      _host(
        Tip(
          message: 'Settings',
          child: Focus(focusNode: node, child: const Icon(Icons.settings)),
        ),
      ),
    );
    await tester.tap(find.byIcon(Icons.settings));
    node.requestFocus();
    await tester.pumpAndSettle();
    expect(FocusManager.instance.highlightMode, FocusHighlightMode.touch);
    expect(find.text('Settings'), findsNothing);
  });

  testWidgets('a menu closed by a click gives the focus back and opens no '
      'tip; one closed by Escape does', (tester) async {
    await tester.pumpWidget(
      _host(
        MenuButton(
          icon: Icons.more_horiz,
          entries: [MenuItem('Copy', onSelect: () {})],
        ),
      ),
    );
    Future<void> click(Offset at) => clickAt(tester, at);

    final more = tester.getCenter(find.byType(MenuButton));
    await click(more);
    expect(find.text('Copy'), findsOneWidget);
    await click(const Offset(20, 20));
    expect(find.text('Copy'), findsNothing);
    expect(
      FocusManager.instance.primaryFocus!.context!
          .findAncestorWidgetOfExactType<MenuButton>(),
      isNotNull,
    );
    expect(find.text('More'), findsNothing);

    await click(more);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Copy'), findsNothing);
    expect(find.text('More'), findsOneWidget);

    // Given back later, with no key down any more, and by a click again.
    for (final byKey in [true, false]) {
      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pumpAndSettle();
      expect(find.text('More'), findsNothing);
      byKey
          ? await tester.sendKeyEvent(LogicalKeyboardKey.enter)
          : await click(const Offset(20, 20));
      // As for a switch to another window.
      await tester.sendKeyEvent(LogicalKeyboardKey.metaLeft);
      await tester.pump(const Duration(seconds: 1));
      Focus.of(tester.element(find.byIcon(Icons.more_horiz))).requestFocus();
      await tester.pumpAndSettle();
      expect(find.text('More'), byKey ? findsOneWidget : findsNothing);
    }
  }, variant: _desktops);

  testWidgets('a menu closed by a click opens no tip in an app that always '
      'shows the focus, and one closed by Escape does', (tester) async {
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
    await tester.pumpWidget(
      _host(
        MenuButton(
          icon: Icons.more_horiz,
          entries: [MenuItem('Copy', onSelect: () {})],
        ),
      ),
    );
    final more = find.byIcon(Icons.more_horiz);
    for (final byClick in [true, false]) {
      await clickOn(tester, more);
      expect(find.text('Copy'), findsOneWidget);
      byClick
          ? await clickAt(tester, const Offset(20, 20))
          : await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Copy'), findsNothing);
      expect(Focus.of(tester.element(more)).hasFocus, isTrue);
      expect(find.text('More'), byClick ? findsNothing : findsOneWidget);
    }
  }, variant: _desktops);

  testWidgets('a message that comes while the keyboard is on the child opens '
      'it', (tester) async {
    Widget tip(String message) => _host(
      Tip(
        message: message,
        child: Button('Open', onPressed: () {}),
      ),
    );
    await tester.pumpWidget(tip(''));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    for (final message in ['Settings', 'Help']) {
      await tester.pumpWidget(tip(message));
      await tester.pumpAndSettle();
      expect(find.text(message), findsOneWidget);
      expect(Focus.of(tester.element(find.text('Open'))).hasFocus, isTrue);
      await tester.pumpWidget(tip(''));
      await tester.pumpAndSettle();
      expect(find.text(message), findsNothing);
    }
  });

  testWidgets('excludeFromSemantics keeps the message out of the tree', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const Tip(
          message: 'Settings',
          excludeFromSemantics: true,
          child: Icon(Icons.settings),
        ),
      ),
    );
    expect(
      tester.widget<Tooltip>(find.byType(Tooltip)).excludeFromSemantics,
      isTrue,
    );
  });

  testWidgets('a long message wraps within 280px', (tester) async {
    const long =
        'A longer explanation that runs onto more than one line to show the '
        'padding, radius and maximum width of the tooltip chip.';
    await tester.pumpWidget(
      _host(
        Tip(
          message: long,
          child: Button('Open', onPressed: () {}),
        ),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();

    final text = tester.getSize(find.text(long));
    expect(text.width, lessThanOrEqualTo(280));
    expect(text.height, greaterThan(20), reason: 'wraps onto more lines');
    expect(
      buildAppTheme(defaultTokens).tooltipTheme.constraints?.maxWidth,
      280,
    );
  });
}
