import 'package:admin_ui/src/common/ui/popover_menu.dart';
import 'package:admin_ui/src/fields/ui/history_button.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _versions = [
  FieldVersion(
    label: 'Editing now',
    author: 'You',
    initials: 'Yo',
    color: Color(0xFF5b5bd6),
    time: 'live',
    current: true,
  ),
  FieldVersion(
    label: 'Published v3',
    author: 'Marina',
    initials: 'MC',
    color: Color(0xFF9333a8),
    time: 'Yesterday',
  ),
];

Widget _host(HistoryButton button) => MaterialApp(
  home: Scaffold(body: Center(child: button)),
);

/// A long history under a button near the top of a page that scrolls.
Widget _long({int versions = 40}) => MaterialApp(
  home: Scaffold(
    body: SingleChildScrollView(
      child: SizedBox(
        height: 2000,
        child: Align(
          alignment: const Alignment(0.8, -0.9),
          child: HistoryButton(
            draft: 'new draft',
            baseline: 'old published',
            versions: [
              for (var i = versions; i > 0; i--)
                FieldVersion(
                  label: 'Published v$i',
                  author: 'Marina',
                  initials: 'MC',
                  color: const Color(0xFF9333a8),
                  time: 'Yesterday',
                ),
            ],
          ),
        ),
      ),
    ),
  ),
);

void main() {
  group('a long history', () {
    void window(WidgetTester tester, Size size) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }

    for (final height in [360.0, 720.0, 900.0]) {
      testWidgets('stays on a $height pixel screen, and its oldest version '
          'is a scroll away', (tester) async {
        window(tester, Size(1200, height));
        await tester.pumpWidget(_long());
        await tester.tap(find.text('Edited'));
        await tester.pumpAndSettle();
        final surface = tester.getRect(find.byType(PopoverMenuSurface));
        expect(surface.top, greaterThanOrEqualTo(8));
        expect(surface.bottom, lessThanOrEqualTo(height - 8));

        final heading = find.byWidgetPredicate(
          (w) => w is Text && w.semanticsLabel == 'Version history',
        );
        final headingAt = tester.getRect(heading);
        final pointer = TestPointer(1, PointerDeviceKind.mouse)
          ..hover(surface.center);
        await tester.sendEventToBinding(pointer.scroll(const Offset(0, 9000)));
        await tester.pumpAndSettle();
        expect(find.text('Published v1').hitTestable(), findsOneWidget);
        // The heading stays over them.
        expect(tester.getRect(heading), headingAt);
      });
    }

    testWidgets('scrolls with the keyboard, not the page under it', (
      tester,
    ) async {
      window(tester, const Size(1200, 720));
      await tester.pumpWidget(_long());
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('Published v1').hitTestable(), findsNothing);
      for (var i = 0; i < 6; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
        await tester.pumpAndSettle();
      }
      expect(find.text('Published v1').hitTestable(), findsOneWidget);
    }, variant: TargetPlatformVariant.desktop());
  });

  testWidgets('unmodified shows a quiet history icon, no "Edited"', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const HistoryButton(
          draft: 'same',
          baseline: 'same',
          versions: _versions,
        ),
      ),
    );

    expect(find.text('Edited'), findsNothing);
    expect(find.byIcon(Icons.history), findsOneWidget);
  });

  testWidgets('modified stands out, compares, and reverts', (tester) async {
    var reverted = false;
    await tester.pumpWidget(
      _host(
        HistoryButton(
          draft: 'new draft',
          baseline: 'old published',
          versions: _versions,
          onRevert: () => reverted = true,
        ),
      ),
    );

    expect(find.text('Edited'), findsOneWidget);

    await tester.tap(find.text('Edited'));
    await tester.pumpAndSettle();

    // Compare shows both values + the version list.
    expect(find.text('new draft'), findsOneWidget);
    expect(find.text('old published'), findsOneWidget);
    expect(find.text('Published v3'), findsOneWidget);

    await tester.tap(find.text('Restore'));
    await tester.pumpAndSettle();
    expect(reverted, isTrue);
    // Popover closed (host would clear the modified state on its next build).
    expect(find.text('Restore'), findsNothing);
  });
}
