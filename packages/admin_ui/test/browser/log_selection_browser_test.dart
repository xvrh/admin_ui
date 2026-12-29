@TestOn('browser')
library;

import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// A log on a page whose own text is selectable: what a drag over it gives the
// keys, and the browser's own Copy, to copy. Run with
// `fvm flutter test --platform chrome test/browser`.

void main() {
  for (final (name, first) in [
    ('', null),
    (', after text of the page', 'Loose words'),
  ]) {
    testWidgets('a drag over a log on a page selects its text$name', (
      tester,
    ) async {
      tester.binding.handleAppLifecycleStateChanged(.resumed);
      String? copied;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(
        SystemChannels.platform_views,
        (_) async => null,
      );
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(defaultTokens),
          home: const AdminScope(
            child: Scaffold(
              body: Column(
                children: [
                  Text('Loose words'),
                  SizedBox(
                    height: 120,
                    child: LogView(
                      lines: [LogLine('Sown in spring'), LogLine('Reaped')],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      Future<void> drag(String text) async {
        final words = tester.getRect(find.text(text));
        final mouse = await tester.startGesture(
          words.topLeft + const Offset(1, 8),
          kind: PointerDeviceKind.mouse,
        );
        for (var moved = 0; moved < 80; moved += 4) {
          await mouse.moveBy(const Offset(4, 0));
          await tester.pump(const Duration(milliseconds: 16));
        }
        await mouse.up();
        await tester.pump(kDoubleTapTimeout);
        await tester.pumpAndSettle();
      }

      if (first != null) await drag(first);
      await drag('Sown in spring');
      final given = PlatformSelectableRegionContextMenu.debugActiveClient
          ?.getSelectedContent()
          ?.plainText;
      expect(given, startsWith('Sown'));

      final modifier = defaultTargetPlatform == TargetPlatform.macOS
          ? LogicalKeyboardKey.metaLeft
          : LogicalKeyboardKey.controlLeft;
      await tester.sendKeyDownEvent(modifier);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
      await tester.sendKeyUpEvent(modifier);
      await tester.pump();
      expect(copied, given);
    }, variant: const TargetPlatformVariant({.macOS, .windows}));
  }
}
