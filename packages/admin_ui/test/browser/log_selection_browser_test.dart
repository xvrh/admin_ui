@TestOn('browser')
library;

import 'dart:convert';

import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:web/web.dart' as web;

// What a mouse and the keys select in a log and in a JsonView on a page whose
// own text is selectable, and between two texts, in a browser. Run with
// `fvm flutter test --platform chrome test/browser`.

const _desktop = TargetPlatformVariant({.macOS, .windows});

/// Makes the element that Flutter lays under the text of an area, from which
/// the browser's own menu copies.
late web.HTMLElement Function(int viewId) _hidden;

/// What the page last put on the clipboard.
String? _copied;

Future<void> _pump(WidgetTester tester, Widget page) async {
  tester.binding.handleAppLifecycleStateChanged(.resumed);
  _copied = null;
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(
    SystemChannels.platform_views,
    (_) async => null,
  );
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'Clipboard.setData') {
      _copied = (call.arguments as Map)['text'] as String?;
    }
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(defaultTokens),
      home: AdminScope(child: Scaffold(body: page)),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _drag(WidgetTester tester, Offset from, Offset to) async {
  final mouse = await tester.startGesture(from, kind: .mouse);
  for (var step = 1; step <= 30; step++) {
    await mouse.moveTo(Offset.lerp(from, to, step / 30)!);
    await tester.pump(const Duration(milliseconds: 16));
  }
  await mouse.up();
  await tester.pump(kDoubleTapTimeout);
  await tester.pumpAndSettle();
}

/// Drags over the start of [text].
Future<void> _dragOver(WidgetTester tester, String text) async {
  final from = tester.getTopLeft(find.text(text)) + const Offset(1, 8);
  await _drag(tester, from, from + const Offset(60, 0));
}

/// Presses [key] with Ctrl, or ⌘ on macOS.
Future<void> _shortcut(WidgetTester tester, LogicalKeyboardKey key) async {
  final modifier = defaultTargetPlatform == TargetPlatform.macOS
      ? LogicalKeyboardKey.metaLeft
      : LogicalKeyboardKey.controlLeft;
  await tester.sendKeyDownEvent(modifier);
  await tester.sendKeyEvent(key);
  await tester.sendKeyUpEvent(modifier);
  await tester.pump();
}

Future<void> _pressCopyKeys(WidgetTester tester) =>
    _shortcut(tester, LogicalKeyboardKey.keyC);

/// What the browser's own Copy has after a right-click on [text].
Future<String> _browserCopies(WidgetTester tester, String text) async {
  final words = find.text(text);
  final at = tester.getTopLeft(words) + const Offset(6, 8);
  final area = tester.getRect(
    find
        .ancestor(
          of: words,
          matching: find.byType(PlatformSelectableRegionContextMenu),
        )
        .first,
  );
  final mouse = await tester.startGesture(
    at,
    kind: .mouse,
    buttons: kSecondaryMouseButton,
  );
  // A test's page holds no platform view: the element is put where it would
  // be, and told of the press as the browser tells it.
  final element = _hidden(1);
  element.style
    ..position = 'fixed'
    ..left = '${area.left}px'
    ..top = '${area.top}px'
    ..width = '${area.width}px'
    ..height = '${area.height}px';
  web.document.body!.append(element);
  element.dispatchEvent(
    web.MouseEvent(
      'mousedown',
      web.MouseEventInit(
        button: 2,
        clientX: at.dx.round(),
        clientY: at.dy.round(),
      ),
    ),
  );
  final copied = web.window.getSelection()!.toString();
  element.remove();
  await mouse.up();
  await tester.pumpAndSettle();
  return copied;
}

/// The selected part of each text that has one.
List<String> _selected(WidgetTester tester) => [
  for (final text in tester.renderObjectList<RenderParagraph>(
    find.byType(RichText),
  ))
    for (final part in text.selections)
      if (!part.isCollapsed) part.textInside(text.text.toPlainText()),
];

void main() {
  setUp(() {
    PlatformSelectableRegionContextMenu.debugResetRegistry();
    PlatformSelectableRegionContextMenu.debugOverrideRegisterViewFactory = (
      _,
      factory, {
      isVisible = true,
    }) => _hidden = (viewId) => factory(viewId) as web.HTMLElement;
  });
  tearDown(() {
    PlatformSelectableRegionContextMenu.debugOverrideRegisterViewFactory = null;
    PlatformSelectableRegionContextMenu.debugResetRegistry();
  });

  for (final (name, first) in [
    ('', null),
    (', after text of the page', 'Loose words'),
  ]) {
    testWidgets('a drag over a log on a page selects its text$name', (
      tester,
    ) async {
      await _pump(
        tester,
        const Column(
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
      );
      if (first != null) await _dragOver(tester, first);
      await _dragOver(tester, 'Sown in spring');
      await _pressCopyKeys(tester);
      expect(_copied, startsWith('Sown'));
      expect(_selected(tester), [_copied]);

      final browser = await _browserCopies(tester, 'Sown in spring');
      expect(browser, startsWith('Sown'));
    }, variant: _desktop);
  }

  testWidgets('select-all in a log gives every line to the keys and to the '
      "browser's menu", (tester) async {
    await _pump(
      tester,
      SizedBox(
        height: 200,
        child: LogView(
          lines: [for (var i = 0; i < 500; i++) LogLine('Row $i sown')],
        ),
      ),
    );
    await tester.tapAt(
      tester.getCenter(find.text('Row 499 sown')),
      kind: .mouse,
    );
    await tester.pumpAndSettle(kDoubleTapTimeout);
    await _shortcut(tester, LogicalKeyboardKey.keyA);
    await _pressCopyKeys(tester);
    final all = [for (var i = 0; i < 500; i++) 'Row $i sown'].join('\n');
    expect(_copied, all);

    // From a line that was out of view as they were selected.
    tester
        .stateList<ScrollableState>(find.byType(Scrollable))
        .first
        .position
        .jumpTo(0);
    await tester.pumpAndSettle();
    expect(await _browserCopies(tester, 'Row 2 sown'), all);
  }, variant: _desktop);

  testWidgets('select-all in a JsonView gives the document to the keys and to '
      "the browser's menu", (tester) async {
    final data = [
      for (var i = 0; i < 200; i++) {'row': i},
    ];
    final all = const JsonEncoder.withIndent('  ').convert(data);
    await _pump(
      tester,
      Column(
        children: [
          const Text('Loose words'),
          JsonView(data: data, maxHeight: 300),
        ],
      ),
    );
    // After text of the page, on a line that folds and has no text to select.
    await _dragOver(tester, 'Loose words');
    await tester.tapAt(
      tester.getTopLeft(find.text('Loose words')) + const Offset(1, 8),
      kind: .mouse,
    );
    await tester.pumpAndSettle(kDoubleTapTimeout);
    await tester.tap(find.text('{').first, kind: .mouse);
    await tester.pumpAndSettle(kDoubleTapTimeout);
    await _shortcut(tester, LogicalKeyboardKey.keyA);
    await _pressCopyKeys(tester);
    expect(_copied, all);

    // From a line that was out of view as they were selected.
    tester
        .state<ScrollableState>(
          find.descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          ),
        )
        .position
        .jumpTo(6000);
    await tester.pumpAndSettle();
    final line = tester
        .widgetList<Text>(find.textContaining('"row"').hitTestable())
        .first;
    expect(await _browserCopies(tester, line.textSpan!.toPlainText()), all);
  }, variant: _desktop);

  testWidgets('a drag from between two recovery codes selects the next', (
    tester,
  ) async {
    await _pump(
      tester,
      Center(
        child: SizedBox(
          width: 400,
          child: RecoveryCodesView(
            codes: const ['4F7Q-19KD', '8WZN-52RM'],
            onDone: () {},
          ),
        ),
      ),
    );
    final next = tester.getRect(find.text('8WZN-52RM'));
    await _drag(
      tester,
      tester.getRect(find.text('4F7Q-19KD')).centerRight + const Offset(6, 0),
      next.centerRight - const Offset(1, 0),
    );
    expect(_selected(tester), ['8WZN-52RM']);
  }, variant: _desktop);

  for (final (name, open) in <(String, Future<void> Function(BuildContext))>[
    ('a dialog', (context) => showModal<void>(context, builder: (_) => _texts)),
    (
      'a side sheet',
      (context) => showSideSheet<void>(context, builder: (_) => _texts),
    ),
  ]) {
    testWidgets('a drag from between two texts of $name selects the next', (
      tester,
    ) async {
      await _pump(
        tester,
        Builder(
          builder: (context) => Button('Open', onPressed: () => open(context)),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await _drag(
        tester,
        tester.getRect(find.text('Sown in spring')).bottomLeft +
            const Offset(1, 20),
        tester.getRect(find.text('Reaped in autumn')).bottomRight -
            const Offset(1, 1),
      );
      expect(_selected(tester), ['Reaped in autumn']);
      await _pressCopyKeys(tester);
      expect(_copied, 'Reaped in autumn');
    }, variant: _desktop);
  }
}

const _texts = Column(
  mainAxisSize: .min,
  crossAxisAlignment: .start,
  children: [
    Text('Sown in spring'),
    SizedBox(height: 40, width: 300),
    Text('Reaped in autumn'),
  ],
);
