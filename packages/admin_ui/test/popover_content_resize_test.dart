import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// An open popover whose content changes size, as a search list does while it
// loads, fills and filters, keeps the side it opened on.

/// An 800×600 window with a 100×40 trigger at [at]. At the default, the
/// popover has 96 below the trigger and 436 above it.
Future<void> _pump(
  WidgetTester tester, {
  required Widget popover,
  Offset at = const Offset(300, 450),
  AdminTokens? tokens,
}) async {
  tester.view.physicalSize = const Size(800, 600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(tokens ?? defaultTokens),
      home: Scaffold(
        body: Stack(
          children: [
            Positioned(
              left: at.dx,
              top: at.dy,
              width: 100,
              height: 40,
              child: popover,
            ),
          ],
        ),
      ),
    ),
  );
}

/// A popover of [rows] rows, each 40 tall, on a surface capped to the room
/// the popover has. The rows change without the surface being built again.
Widget _popover(ValueListenable<int> rows, {VoidCallback? onBuild}) => Popover(
  anchor: (context, c) =>
      TextButton(onPressed: c.toggle, child: const Text('Open')),
  content: (context, c) {
    onBuild?.call();
    return PopoverMenuSurface(
      width: 200,
      maxHeight: 1000,
      fitAvailableHeight: true,
      child: ValueListenableBuilder(
        valueListenable: rows,
        builder: (context, count, _) => ListView(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          children: [
            for (var i = 0; i < count; i++)
              SizedBox(height: 40, child: Text('Row $i')),
          ],
        ),
      ),
    );
  },
);

Rect _surface(WidgetTester tester) =>
    tester.getRect(find.byType(PopoverMenuSurface));

Future<void> _toggle(WidgetTester tester) async {
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}

ValueNotifier<int> _rows(int count) {
  final rows = ValueNotifier(count);
  addTearDown(rows.dispose);
  return rows;
}

void main() {
  testWidgets('grown past the room below, it stays below, capped to it, and '
      'scrolls', (tester) async {
    final rows = _rows(1);
    await _pump(tester, popover: _popover(rows));
    await _toggle(tester);
    expect(_surface(tester), const Rect.fromLTWH(300, 496, 200, 40));

    rows.value = 8;
    await tester.pumpAndSettle();
    expect(
      _surface(tester),
      const Rect.fromLTWH(300, 496, 200, 96),
      reason: 'not flipped above, where the 320 would fit',
    );
    final list = tester
        .state<ScrollableState>(
          find.descendant(
            of: find.byType(PopoverMenuSurface),
            matching: find.byType(Scrollable),
          ),
        )
        .position;
    expect(list.maxScrollExtent, 320 - 96);

    rows.value = 2;
    await tester.pumpAndSettle();
    expect(_surface(tester), const Rect.fromLTWH(300, 496, 200, 80));
  });

  testWidgets('opened above, it stays above as its content shrinks', (
    tester,
  ) async {
    final rows = _rows(8);
    await _pump(tester, popover: _popover(rows));
    await _toggle(tester);
    expect(_surface(tester), const Rect.fromLTWH(300, 124, 200, 320));

    rows.value = 1;
    await tester.pumpAndSettle();
    expect(
      _surface(tester),
      const Rect.fromLTWH(300, 404, 200, 40),
      reason: 'not back below, where the 40 would fit',
    );
  });

  testWidgets('built again by what holds it, as by a search kept above it, '
      'it stays below', (tester) async {
    await _pump(tester, popover: _popover(_rows(1)));
    await _toggle(tester);

    var builds = 0;
    await _pump(tester, popover: _popover(_rows(8), onBuild: () => builds++));
    await tester.pumpAndSettle();
    expect(builds, isPositive);
    expect(_surface(tester), const Rect.fromLTWH(300, 496, 200, 96));
  });

  testWidgets('opening again and the trigger moving decide the side again', (
    tester,
  ) async {
    final rows = _rows(1);
    await _pump(tester, popover: _popover(rows));
    await _toggle(tester);
    rows.value = 8;
    await tester.pumpAndSettle();
    expect(_surface(tester), const Rect.fromLTWH(300, 496, 200, 96));

    await _toggle(tester);
    await _toggle(tester);
    expect(
      _surface(tester),
      const Rect.fromLTWH(300, 124, 200, 320),
      reason: 'opened again, above, where it fits',
    );

    rows.value = 1;
    await tester.pumpAndSettle();
    expect(_surface(tester), const Rect.fromLTWH(300, 404, 200, 40));

    // 10 higher: 106 below the trigger, which the one row fits.
    await _pump(tester, popover: _popover(rows), at: const Offset(300, 440));
    await tester.pumpAndSettle();
    expect(_surface(tester), const Rect.fromLTWH(300, 486, 200, 40));
  });

  testWidgets('its content changing size neither builds the popover again '
      'nor plays its arrival again', (tester) async {
    final rows = _rows(1);
    var builds = 0;
    await _pump(
      tester,
      tokens: AdminTokens.from(
        palette: irisPalette,
        overlay: const AdminOverlayStyle(
          popoverMotion: AdminOverlayMotion(
            slide: 20,
            duration: Duration(milliseconds: 200),
            curve: Curves.linear,
            reverseCurve: Curves.linear,
          ),
        ),
      ),
      popover: _popover(rows, onBuild: () => builds++),
    );
    double opacity() => tester
        .widget<FadeTransition>(
          find
              .ancestor(
                of: find.byType(PopoverMenuSurface),
                matching: find.byType(FadeTransition),
              )
              .first,
        )
        .opacity
        .value;

    await tester.tap(find.text('Open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(opacity(), closeTo(0.5, 0.001));
    final opened = builds;

    rows.value = 8;
    await tester.pump(const Duration(milliseconds: 20));
    expect(opacity(), closeTo(0.6, 0.001), reason: 'still on its way in');
    expect(builds, opened);

    await tester.pumpAndSettle();
    rows.value = 2;
    await tester.pumpAndSettle();
    expect(opacity(), 1);
    expect(builds, opened);
    expect(_surface(tester), const Rect.fromLTWH(300, 496, 200, 80));
  });
}
