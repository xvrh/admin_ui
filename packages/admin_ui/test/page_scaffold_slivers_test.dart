import 'package:admin_ui/admin_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// A page whose body is slivers lays them out where a body would be.

const _notice = 'Not monitored continuously. Not for emergencies.';
const _content = Key('content');

void main() {
  Future<void> pump(WidgetTester tester, Widget page, {Size? size}) async {
    tester.view.physicalSize = size ?? const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(defaultTokens),
        home: Shell(
          topBar: const TopBar(title: 'Records'),
          footer: const Text(_notice),
          child: page,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Widget box(double height) =>
      SizedBox(key: _content, width: double.infinity, height: height);

  for (final (name, maxWidth) in [('full width', null), ('narrowed', 600.0)]) {
    testWidgets('$name, they lie where a body does', (tester) async {
      await pump(
        tester,
        PageScaffold(title: 'Records', maxWidth: maxWidth, body: box(200)),
      );
      final body = tester.getRect(find.byKey(_content));

      await pump(
        tester,
        PageScaffold.slivers(
          title: 'Records',
          maxWidth: maxWidth,
          slivers: [SliverToBoxAdapter(child: box(200))],
        ),
      );
      expect(tester.getRect(find.byKey(_content)), body);
    });
  }

  testWidgets('a short page has the footer at the foot of the window', (
    tester,
  ) async {
    await pump(
      tester,
      PageScaffold.slivers(
        title: 'Records',
        slivers: [SliverToBoxAdapter(child: box(100))],
      ),
    );
    final bottom = tester.getBottomLeft(find.byType(PageScaffold)).dy;
    expect(
      tester.getBottomLeft(find.text(_notice)).dy,
      closeTo(bottom - AdminSpacing.lg, 1),
    );
  });

  testWidgets('a long page has the footer after its slivers, scrolled to', (
    tester,
  ) async {
    await pump(
      tester,
      PageScaffold.slivers(
        title: 'Records',
        slivers: [
          SliverList.builder(
            itemCount: 100,
            itemBuilder: (context, i) =>
                SizedBox(height: 40, child: Text('$i')),
          ),
        ],
      ),
    );
    expect(find.text(_notice), findsNothing, reason: 'below the window');

    await tester.scrollUntilVisible(
      find.text(_notice),
      500,
      scrollable: find.descendant(
        of: find.byType(PageScaffold),
        matching: find.byType(Scrollable),
      ),
    );
    expect(
      tester.getTopLeft(find.text(_notice)).dy,
      greaterThan(tester.getBottomLeft(find.text('99')).dy),
    );
  });

  testWidgets('a table among them keeps its header under the page’s', (
    tester,
  ) async {
    await pump(
      tester,
      PageScaffold.slivers(
        title: 'Records',
        slivers: [
          SliverToBoxAdapter(child: box(300)),
          SliverPanel(
            sliver: SliverCollectionTable<int>(
              rows: [for (var i = 0; i < 60; i++) i],
              rowKey: (i) => i,
              columns: [
                TableColumn<int>(label: 'Entry', cell: (i) => Text('Row $i')),
              ],
            ),
          ),
        ],
      ),
    );
    final page = find.descendant(
      of: find.byType(PageScaffold),
      matching: find.byType(CustomScrollView),
    );
    final top = tester.getTopLeft(page).dy;

    await tester.drag(page, const Offset(0, -1200));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Entry')).dy, closeTo(top, 20));
    expect(find.text('Row 0'), findsNothing, reason: 'scrolled past');
  });
}
