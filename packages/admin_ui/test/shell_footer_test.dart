import 'package:admin_ui/admin_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// The shell's footer, which every page ends with.

const _notice = 'Not monitored continuously. Not for emergencies.';

void main() {
  Future<void> pump(
    WidgetTester tester, {
    required Widget page,
    Widget? footer = const Text(_notice),
  }) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(defaultTokens),
        home: Shell(
          topBar: const TopBar(title: 'Records'),
          footer: footer,
          child: page,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  PageScaffold page({double height = 100, bool scrollable = true}) =>
      PageScaffold(
        title: 'Records',
        scrollable: scrollable,
        body: SizedBox(key: const Key('body'), height: height),
      );

  testWidgets('a short page has it at the foot of the window', (tester) async {
    await pump(tester, page: page());
    expect(find.text(_notice), findsOneWidget);
    final bottom = tester.getBottomLeft(find.byType(PageScaffold)).dy;
    expect(
      tester.getBottomLeft(find.text(_notice)).dy,
      closeTo(bottom - AdminSpacing.lg, 1),
    );
  });

  testWidgets('a long page has it after its body, where it scrolls to', (
    tester,
  ) async {
    await pump(tester, page: page(height: 3000));
    expect(find.text(_notice), findsNothing, reason: 'below the window');

    await tester.scrollUntilVisible(
      find.text(_notice),
      500,
      scrollable: find.descendant(
        of: find.byType(PageScaffold),
        matching: find.byType(Scrollable),
      ),
    );
    expect(find.text(_notice), findsOneWidget);
    expect(
      tester.getTopLeft(find.text(_notice)).dy,
      greaterThan(tester.getBottomLeft(find.byKey(const Key('body'))).dy),
    );
  });

  testWidgets('a body that scrolls itself has it underneath', (tester) async {
    await pump(tester, page: page(scrollable: false));
    expect(
      tester.getTopLeft(find.text(_notice)).dy,
      greaterThan(tester.getBottomLeft(find.byKey(const Key('body'))).dy),
    );
  });

  testWidgets('its text is a muted caption, across the page', (tester) async {
    await pump(tester, page: page());
    final context = tester.element(find.text(_notice));
    final style = DefaultTextStyle.of(context).style;
    expect(style.color, context.colors.foregroundMuted);
    expect(style.fontSize, context.type.caption.fontSize);
    expect(
      tester
          .getSize(
            find
                .ancestor(
                  of: find.text(_notice),
                  matching: find.byType(Container),
                )
                .first,
          )
          .width,
      tester.getSize(find.byType(PageScaffold)).width,
    );
  });

  testWidgets('without one, a page ends with its body', (tester) async {
    await pump(tester, page: page(), footer: null);
    expect(find.text(_notice), findsNothing);
    expect(find.byType(CustomScrollView), findsNothing);
  });
}
