@TestOn('browser')
library;

import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

// The browser's own Copy takes the text of a hidden HTML element that Flutter
// fills on a right-click. Run with
// `fvm flutter test --platform chrome test/browser`.

const _hidden = '.web-selectable-region-context-menu';

void main() {
  testWidgets('the browser copies the tabs between two columns', (
    tester,
  ) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform_views,
      (_) async => null,
    );
    await tester.pumpWidget(
      const MaterialApp(home: TextSelectionArea(child: Text('Ada'))),
    );

    final rules = <String>[
      for (var i = 0; i < web.document.styleSheets.length; i++)
        if (web.document.styleSheets.item(i) case final sheet?)
          for (var j = 0; j < sheet.cssRules.length; j++)
            sheet.cssRules.item(j)!.cssText,
    ];
    expect(
      rules.where((r) => r.startsWith('$_hidden {') && r.contains('user-')),
      isNotEmpty,
      reason: 'Flutter names its element otherwise: change browser_copy_web',
    );

    final element = web.document.createElement('div') as web.HTMLElement
      ..className = _hidden.substring(1);
    web.document.body!.append(element);
    addTearDown(() => element.remove());
    element.innerText = 'Ada\tLondon\nBen\tYork';
    final selection = web.window.getSelection()!
      ..removeAllRanges()
      ..addRange(web.document.createRange()..selectNode(element));
    expect(selection.toString(), 'Ada\tLondon\nBen\tYork');
    // On Android the browser's menu is not Flutter's to fill.
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
}
