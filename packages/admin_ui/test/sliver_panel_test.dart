import 'dart:ui' as ui;

import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// A Panel around a sliver, drawn as a Panel is around a box.

/// What the shot holds where nothing is drawn.
const _ground = Color(0x00000000);
const _content = Color(0xFFE00000);
const _shot = Key('shot');

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(400, 400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(defaultTokens),
      home: Align(
        alignment: Alignment.topLeft,
        child: RepaintBoundary(
          key: _shot,
          child: SizedBox(width: 200, height: 300, child: child),
        ),
      ),
    ),
  );
}

/// Every pixel of the shot, by its offset.
Future<Color Function(int x, int y)> _pixels(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(_shot),
  );
  final (data, width) = (await tester.runAsync(() async {
    final image = await boundary.toImage();
    final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
    final width = image.width;
    image.dispose();
    return (data!, width);
  }))!;
  return (x, y) {
    final i = (y * width + x) * 4;
    return Color.fromARGB(
      data.getUint8(i + 3),
      data.getUint8(i),
      data.getUint8(i + 1),
      data.getUint8(i + 2),
    );
  };
}

Widget _flush(double height) => SizedBox(
  height: height,
  child: const ColoredBox(color: _content),
);

Widget _page(ScrollController controller, {double after = 0}) =>
    CustomScrollView(
      controller: controller,
      slivers: [
        SliverPanel(sliver: SliverToBoxAdapter(child: _flush(400))),
        SliverToBoxAdapter(child: SizedBox(height: after)),
      ],
    );

void main() {
  testWidgets('it draws as a Panel around the same content does', (
    tester,
  ) async {
    await _pump(
      tester,
      Align(
        alignment: Alignment.topCenter,
        child: SizedBox(width: 200, child: Panel(child: _flush(200))),
      ),
    );
    final panel = await _pixels(tester);

    await _pump(
      tester,
      CustomScrollView(
        slivers: [SliverPanel(sliver: SliverToBoxAdapter(child: _flush(200)))],
      ),
    );
    final sliver = await _pixels(tester);

    for (var y = 0; y < 300; y++) {
      for (var x = 0; x < 200; x++) {
        expect(sliver(x, y), panel(x, y), reason: 'at ($x, $y)');
      }
    }
  });

  testWidgets('its corners clip flush content, its border is over it', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await _pump(tester, _page(controller));
    final colors = tester.element(find.byType(SliverPanel)).colors;
    final at = await _pixels(tester);

    expect(at(0, 0), _ground, reason: 'outside the top left corner');
    expect(at(199, 0), _ground, reason: 'outside the top right corner');
    expect(at(100, 0), colors.border, reason: 'the top edge');
    expect(at(0, 150), colors.border, reason: 'the left edge');
    expect(at(100, 150), _content);
  });

  testWidgets('scrolled into, it keeps the sides and the end still in view', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await _pump(tester, _page(controller, after: 400));
    controller.jumpTo(200);
    await tester.pump();
    final colors = tester.element(find.byType(SliverPanel)).colors;
    final at = await _pixels(tester);

    expect(at(100, 0), _content, reason: 'its top edge went with the scroll');
    expect(at(0, 0), colors.border, reason: 'its sides stay');
    expect(at(100, 199), colors.border, reason: 'its bottom edge, in view');
    expect(at(0, 199), _ground, reason: 'outside the bottom left corner');
    expect(at(100, 250), _ground, reason: 'the page after it');
  });

  testWidgets('a table scrolled into keeps its header in view inside it', (
    tester,
  ) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    final tapped = <int>[];
    await _pump(
      tester,
      CustomScrollView(
        controller: controller,
        slivers: [
          SliverPanel(
            sliver: SliverCollectionTable<int>(
              rows: [for (var i = 0; i < 40; i++) i],
              rowKey: (i) => i,
              rowHeight: 40,
              headerHeight: 40,
              onRowTap: tapped.add,
              columns: [
                TableColumn<int>(label: 'Row', cell: (i) => Text('$i')),
              ],
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 400)),
        ],
      ),
    );
    controller.jumpTo(400);
    await tester.pump();
    await tester.pump();
    final colors = tester.element(find.byType(SliverPanel)).colors;

    expect(tester.getTopLeft(find.text('Row')).dy, lessThan(40));
    final at = await _pixels(tester);
    expect(at(0, 20), colors.border, reason: 'its side, over the header');

    await tester.tap(find.text('12'));
    expect(tapped, [12]);
  });

  testWidgets('it takes the theme’s fill and corners, or its own', (
    tester,
  ) async {
    await _pump(
      tester,
      const CustomScrollView(
        slivers: [
          SliverPanel(
            color: Color(0xFF0000E0),
            radius: 20,
            sliver: SliverToBoxAdapter(child: SizedBox(height: 100)),
          ),
        ],
      ),
    );
    final at = await _pixels(tester);
    expect(at(100, 50), const Color(0xFF0000E0));
    expect(at(3, 3), _ground, reason: 'outside a 20 point corner');
  });
}
