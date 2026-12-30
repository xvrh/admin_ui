import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// What a reader selects in a list of lines, and how much of it shows.

/// Everything written to the clipboard while the test runs.
List<String> clipboard(WidgetTester tester) {
  final written = <String>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'Clipboard.setData') {
      written.add((call.arguments as Map)['text'] as String);
    }
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return written;
}

const desktop = TargetPlatformVariant({.macOS, .windows});

/// Clicks the line that shows [text], as a reader does before the keys.
Future<void> click(WidgetTester tester, String text) async {
  await tester.tapAt(tester.getCenter(find.text(text)), kind: .mouse);
  // Past a double-click, which the next click would be.
  await tester.pump(kDoubleTapTimeout);
  await tester.pumpAndSettle();
}

/// Drags a mouse over the lines that show [from] to [to], whole.
Future<void> drag(WidgetTester tester, String from, String to) async {
  final mouse = await tester.startGesture(
    tester.getTopLeft(find.text(from)) + const Offset(1, 4),
    kind: .mouse,
  );
  await mouse.moveBy(const Offset(40, 0));
  await mouse.moveTo(tester.getRect(find.text(to)).bottomRight);
  await mouse.up();
  await tester.pumpAndSettle();
}

/// Presses [key] with Ctrl, or ⌘ on macOS.
Future<void> shortcut(WidgetTester tester, LogicalKeyboardKey key) async {
  final modifier =
      defaultTargetPlatform == .macOS || defaultTargetPlatform == .iOS
      ? LogicalKeyboardKey.metaLeft
      : LogicalKeyboardKey.controlLeft;
  await tester.sendKeyDownEvent(modifier);
  await tester.sendKeyEvent(key);
  await tester.sendKeyUpEvent(modifier);
  await tester.pumpAndSettle();
}

Future<void> withShift(
  WidgetTester tester,
  Future<void> Function() press,
) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await press();
  await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.pumpAndSettle();
}

/// How much of a text is drawn as selected.
enum Drawn { all, part, none }

/// The texts in [view] that are built, each with how much of it is drawn as
/// selected.
List<(String, Drawn)> drawnTexts(WidgetTester tester, Finder view) => [
  for (final text in tester.renderObjectList<RenderParagraph>(
    find.descendant(of: view, matching: find.byType(RichText)),
  ))
    // Not an icon, which has no colour to be selected in.
    if (text.selectionColor != null) (text.text.toPlainText(), _drawn(text)),
];

Drawn _drawn(RenderParagraph text) {
  // The list gives each line a boundary of its own.
  var line = text.parent!;
  while (line is! RenderRepaintBoundary) {
    line = line.parent!;
  }
  final canvas = TestRecordingCanvas();
  const at = Offset(8, 16);
  line.paint(TestRecordingPaintingContext(canvas), at);
  final highlights = [
    for (final RecordedInvocation(:invocation) in canvas.invocations)
      if (invocation.memberName == #drawRect)
        if (invocation.positionalArguments
            case [final Rect rect, Paint(:final color)]
            when color.toARGB32() == text.selectionColor!.toARGB32())
          rect,
  ];

  final toLine = text.getTransformTo(line);
  final words = text.text.toPlainText();
  final boxes = [
    for (final box in text.getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: words.length),
    ))
      MatrixUtils.transformRect(toLine, box.toRect()).shift(at),
  ];
  // Drawn twice, a box would be darker than the rest.
  if (boxes.every((box) => highlights.where((it) => it == box).length == 1)) {
    return .all;
  }
  final any = boxes.any(
    (box) => highlights.any((rect) => rect.deflate(0.01).overlaps(box)),
  );
  return any ? .part : .none;
}
