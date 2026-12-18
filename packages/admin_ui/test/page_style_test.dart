import 'package:admin_ui/admin_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// A theme's AdminPageStyle places a page: the gutter its header, tabs and
// body share, the room above and under the header, the gap under the tabs,
// the room under the body and how wide the page runs. Its AdminCardStyle
// pads a StatCard and a ChartCard.

const _body = Key('body');

const _roomy = AdminPageStyle(
  gutter: 32,
  compactGutter: 20,
  paddingTop: 32,
  headerGap: 12,
  tabsGap: 20,
  paddingBottom: 40,
);

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  AdminPageStyle page = const AdminPageStyle(),
  AdminCardStyle card = const AdminCardStyle(),
  double width = 1280,
}) async {
  tester.view.physicalSize = Size(width, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(
        AdminTokens.from(palette: irisPalette, page: page, card: card),
      ),
      home: Shell(
        topBar: const TopBar(title: 'Shop'),
        child: child,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Widget _page({bool tabs = false}) => PageScaffold(
  title: 'Orders',
  scrollable: false,
  tabs: tabs
      ? Tabs(
          tabs: const [TabItem('Open'), TabItem('Shipped')],
          selected: 0,
          onChanged: (_) {},
        )
      : null,
  body: const SizedBox.expand(key: _body),
);

/// Where the title, the tabs and the body lie, from the page's corner.
({Rect title, Rect header, Rect? tabs, Rect body, Rect page}) _layout(
  WidgetTester tester,
) {
  final page = tester.getRect(find.byType(PageScaffold));
  Rect at(Finder finder) => tester.getRect(finder).shift(-page.topLeft);
  final tabs = find.byType(Tabs);
  return (
    title: at(find.text('Orders')),
    header: at(find.byType(PageHeader)),
    tabs: tabs.evaluate().isEmpty ? null : at(tabs),
    body: at(find.byKey(_body)),
    page: page.shift(-page.topLeft),
  );
}

void main() {
  testWidgets('the default: 24 at the sides, 16 above the header and under '
      'it, 16 under the tabs and 24 under the body', (tester) async {
    await _pump(tester, _page(tabs: true));
    final l = _layout(tester);
    expect(l.title.topLeft, const Offset(24, 16));
    expect(l.header.bottom - l.title.bottom, 16);
    expect(l.tabs!.left, 24);
    expect(l.body.top - l.tabs!.bottom, 16);
    expect(l.body.left, 24);
    expect(l.page.right - l.body.right, 24);
    expect(l.page.bottom - l.body.bottom, 24);
  });

  testWidgets('a theme sets each', (tester) async {
    await _pump(tester, _page(tabs: true), page: _roomy);
    final l = _layout(tester);
    expect(l.title.topLeft, const Offset(32, 32));
    expect(l.header.bottom - l.title.bottom, 12);
    expect(l.tabs!.left, 32);
    expect(l.body.top - l.tabs!.bottom, 20);
    expect(l.body.left, 32);
    expect(l.page.right - l.body.right, 32);
    expect(l.page.bottom - l.body.bottom, 40);
  });

  testWidgets('without tabs, the body starts under the header gap', (
    tester,
  ) async {
    await _pump(tester, _page(), page: _roomy);
    final l = _layout(tester);
    expect(l.body.top, l.header.bottom);
    expect(l.header.bottom - l.title.bottom, 12);
  });

  testWidgets('a compact window takes the compact gutter', (tester) async {
    await _pump(tester, _page(), page: _roomy, width: 400);
    final l = _layout(tester);
    expect(l.title.left, 20);
    expect(l.body.left, 20);
    expect(l.page.right - l.body.right, 20);
    expect(PageHeader.gutterOf(tester.element(find.byType(PageHeader))), 20);
  });

  testWidgets('a page at most as wide as the theme says is centred, its '
      'gutters inside', (tester) async {
    await _pump(tester, _page(), page: const AdminPageStyle(maxWidth: 900));
    final area = tester.getRect(find.byType(PageScaffold));
    final body = tester.getRect(find.byKey(_body));
    final side = (area.width - 900) / 2;
    expect(body.left - area.left, side + 24);
    expect(area.right - body.right, side + 24);
    expect(tester.getTopLeft(find.text('Orders')).dx - area.left, side + 24);
  });

  group('cards', () {
    Future<Offset> inset(
      WidgetTester tester,
      Widget card,
      String text,
      AdminCardStyle style,
    ) async {
      await _pump(
        tester,
        Align(
          alignment: Alignment.topLeft,
          child: SizedBox(width: 320, child: card),
        ),
        card: style,
      );
      return tester.getTopLeft(find.text(text)) -
          tester.getTopLeft(find.byType(Panel));
    }

    testWidgets('a stat card is padded as the theme says', (tester) async {
      const card = StatCard(label: 'Revenue', value: '12,400');
      final kit = await inset(tester, card, 'Revenue', const AdminCardStyle());
      final roomy = await inset(
        tester,
        card,
        'Revenue',
        const AdminCardStyle(padding: 20),
      );
      expect(roomy - kit, const Offset(4, 4));
    });

    testWidgets('a chart card is padded as the theme says', (tester) async {
      const card = ChartCard(
        title: 'Orders a day',
        chart: SizedBox(height: 80),
      );
      final kit = await inset(
        tester,
        card,
        'Orders a day',
        const AdminCardStyle(),
      );
      final roomy = await inset(
        tester,
        card,
        'Orders a day',
        const AdminCardStyle(padding: 24),
      );
      expect(roomy - kit, const Offset(8, 8));
    });
  });
}
