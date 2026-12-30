import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// A page that scrolls moves its body, and does not paint it again.

class _Counter(final VoidCallback onPaint) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) => onPaint();

  @override
  bool shouldRepaint(_Counter old) => false;
}

void main() {
  const desktops = TargetPlatformVariant({
    TargetPlatform.macOS,
    TargetPlatform.windows,
  });

  Future<void> pump(
    WidgetTester tester,
    Widget page, {
    required bool footer,
  }) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(defaultTokens),
        home: Shell(
          topBar: const TopBar(title: 'Records'),
          footer: footer ? const Text('Small print') : null,
          child: page,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  ScrollPosition scrolled(WidgetTester tester) => tester
      .state<ScrollableState>(
        find.descendant(
          of: find.byType(PageScaffold),
          matching: find.byType(Scrollable),
        ),
      )
      .position;

  /// Turns the wheel over the page, a notch a frame.
  Future<void> wheel(WidgetTester tester, {int notches = 10}) async {
    final mouse = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(
      mouse.hover(tester.getCenter(find.byType(PageScaffold))),
    );
    await tester.pumpAndSettle();
    for (var i = 0; i < notches; i++) {
      await tester.sendEventToBinding(mouse.scroll(const Offset(0, 40)));
      await tester.pump(const Duration(milliseconds: 16));
    }
  }

  for (final footer in [false, true]) {
    final ending = footer ? 'with a footer' : 'without a footer';

    for (final maxWidth in [null, 600.0]) {
      testWidgets('a scroll paints nothing of the body again, $ending'
          '${maxWidth == null ? '' : ', narrowed'}', (tester) async {
        var paints = 0;
        await pump(
          tester,
          footer: footer,
          PageScaffold(
            title: 'Records',
            maxWidth: maxWidth,
            body: Column(
              children: [
                for (var i = 0; i < 20; i++)
                  Panel(
                    child: CustomPaint(
                      painter: _Counter(() => paints++),
                      child: const SizedBox(height: 200, width: 400),
                    ),
                  ),
              ],
            ),
          ),
        );
        expect(paints, 20);
        await wheel(tester);
        expect(scrolled(tester).pixels, 400);
        expect(paints, 20);
      }, variant: desktops);
    }

    testWidgets('the body is hit where a scroll moved it, and drawn past its '
        'edges, $ending', (tester) async {
      var taps = 0;
      const button = Key('button');
      await pump(
        tester,
        footer: footer,
        PageScaffold(
          title: 'Records',
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 100),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Button('Edit', key: button, onPressed: () => taps++),
              ),
              const SizedBox(height: 3000),
            ],
          ),
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      final box = tester.getRect(find.byKey(button));
      final page = tester.getRect(find.byType(PageScaffold));
      expect(box.left, PageHeader.gutterOf(tester.element(find.byKey(button))));
      expect(page.left, 0);
      // A focus ring in the gutter: nothing clips it nearer than the scroll
      // view does.
      for (
        RenderObject? o = tester.renderObject(find.byKey(button)).parent;
        o != null;
        o = o.parent
      ) {
        final clip = o.parent?.describeApproximatePaintClip(o);
        if (clip == null) continue;
        expect(clip.width, page.width);
        break;
      }
      await tester.tapAt(box.center, kind: PointerDeviceKind.mouse);
      expect(taps, 1);
      await wheel(tester, notches: 1);
      final moved = tester.getRect(find.byKey(button));
      expect(moved, box.shift(const Offset(0, -40)));
      await tester.tapAt(moved.center, kind: PointerDeviceKind.mouse);
      expect(taps, 2);
    }, variant: desktops);
  }

  testWidgets('of a page of slivers, a scroll paints the rows of a list no '
      'more, nor a box with a layer of its own', (tester) async {
    var rows = 0;
    var boxes = 0;
    Widget box(VoidCallback onPaint, double height) => CustomPaint(
      painter: _Counter(onPaint),
      child: SizedBox(height: height, width: 400),
    );
    await pump(
      tester,
      footer: true,
      PageScaffold.slivers(
        title: 'Records',
        slivers: [
          SliverToBoxAdapter(
            child: RepaintBoundary(child: box(() => boxes++, 600)),
          ),
          SliverList.list(
            children: [for (var i = 0; i < 40; i++) box(() => rows++, 40)],
          ),
        ],
      ),
    );
    expect(boxes, 1);
    await wheel(tester);
    expect(scrolled(tester).pixels, 400);
    expect(boxes, 1);
    expect(rows, lessThanOrEqualTo(40), reason: 'each once, as it comes');
  }, variant: desktops);
}
