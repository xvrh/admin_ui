import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// What opens over a page is no part of the page's text. A drag never goes
/// from one to the other, so a pop-up either selects its own text or shows it
/// as text that is not selected: no I-beam.
Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  bool selectableText = true,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(defaultTokens),
      home: AdminScope(
        selectableText: selectableText,
        child: Material(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: .start,
              children: [
                const Text('Order 1042'),
                const SizedBox(height: 24),
                child,
                const SizedBox(height: 300),
                const Text('Shipped on Monday'),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _drag(
  WidgetTester tester,
  Offset from,
  Offset to, {
  bool settle = true,
}) async {
  final mouse = await tester.startGesture(from, kind: PointerDeviceKind.mouse);
  for (var i = 1; i <= 20; i++) {
    await mouse.moveTo(Offset.lerp(from, to, i / 20)!);
    await tester.pump(const Duration(milliseconds: 10));
  }
  await mouse.up();
  if (settle) await tester.pumpAndSettle();
}

/// The line that reads [text] on the screen: [find.text] goes by what a
/// screen reader hears.
Finder _line(String text) => find.byWidgetPredicate(
  (widget) =>
      widget is RichText &&
      widget.text.toPlainText(includeSemanticsLabels: false) == text,
);

/// A drag from the start to the end of the line that reads [text].
Future<void> _dragOver(WidgetTester tester, String text) async {
  final line = tester.getRect(_line(text));
  await _drag(
    tester,
    line.centerLeft + const Offset(1, 0),
    line.centerRight + const Offset(4, 0),
  );
}

Future<String?> _copy(WidgetTester tester) async {
  String? copied;
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String?;
      }
      return null;
    },
  );
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  return copied;
}

Future<bool> _showsTextCursor(WidgetTester tester, String text) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: tester.getCenter(_line(text)));
  await tester.pump();
  final cursor = RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(
    1,
  );
  await mouse.removePointer();
  return cursor == SystemMouseCursors.text;
}

Widget _popover(Widget content) => Popover(
  anchor: (context, controller) => Button('Open', onPressed: controller.open),
  content: (context, controller) => PopoverMenuSurface(
    child: Padding(padding: const EdgeInsets.all(20), child: content),
  ),
);

void main() {
  testWidgets('a popover\'s text is not selected, and says so', (tester) async {
    await _pump(tester, _popover(const Text('In the popover')));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(await _showsTextCursor(tester, 'In the popover'), isFalse);
    expect(await _showsTextCursor(tester, 'Order 1042'), isTrue);
    await _dragOver(tester, 'In the popover');
    expect(await _copy(tester), isNull);
  });

  testWidgets('a popover open over the page is left out of a copy of the '
      'page', (tester) async {
    await _pump(tester, _popover(const Text('In the popover')));
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    // From the keyboard, which leaves the popover open.
    tester
        .widgetList(find.byWidgetPredicate((w) => w is SelectableRegion))
        .whereType<SelectableRegion>()
        .first
        .focusNode!
        .requestFocus();
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(find.text('In the popover'), findsOneWidget);
    expect(await _copy(tester), 'Order 1042\nShipped on Monday');
  });

  testWidgets('a TextSelectionArea in a popover selects its text', (
    tester,
  ) async {
    await _pump(
      tester,
      _popover(const TextSelectionArea(child: Text('In the popover'))),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(await _showsTextCursor(tester, 'In the popover'), isTrue);
    await _dragOver(tester, 'In the popover');
    expect(await _copy(tester), 'In the popover');
  });

  for (final (name, trigger, text) in <(String, Widget, String)>[
    (
      'a field\'s help',
      const HelpButton(text: 'As on the invoice'),
      'As on the invoice',
    ),
    (
      'a field\'s history',
      const HistoryButton(
        draft: 'Ada',
        versions: [
          FieldVersion(
            label: 'First draft',
            author: 'Ben',
            initials: 'B',
            color: Color(0xFF336699),
            time: 'Monday',
          ),
        ],
      ),
      'First draft',
    ),
    (
      'a field\'s comments',
      const CommentsButton(
        count: 1,
        messages: [
          CommentEntry(
            author: 'Ben',
            initials: 'B',
            color: Color(0xFF336699),
            time: 'Monday',
            body: 'Is this right?',
          ),
        ],
      ),
      'Is this right?',
    ),
    (
      'what changed in a field',
      _QuickDiff(FieldDiff.text('city', 'City', null, 'London')),
      'London',
    ),
  ]) {
    group(name, () {
      Future<void> open(WidgetTester tester) async {
        await tester.tap(
          find.descendant(
            of: find.byWidget(trigger),
            matching: find.byType(Tappable),
          ),
        );
        await tester.pumpAndSettle();
      }

      testWidgets('is text to select', (tester) async {
        await _pump(tester, trigger);
        await open(tester);
        expect(await _showsTextCursor(tester, text), isTrue);
        await _dragOver(tester, text);
        expect(await _copy(tester), text);
        expect(_line(text), findsOneWidget, reason: 'still open');
      });

      testWidgets('is not where the page\'s is not', (tester) async {
        await _pump(tester, trigger, selectableText: false);
        await open(tester);
        expect(await _showsTextCursor(tester, text), isFalse);
      });
    });
  }

  group('a hover card', () {
    final focus = FocusNode();
    tearDownAll(focus.dispose);

    Widget card({bool interactive = true}) => Column(
      crossAxisAlignment: .start,
      children: [
        HoverCard(
          interactive: interactive,
          content: (_) => const Text('ada@example.com'),
          child: const Text('Ada', key: Key('trigger')),
        ),
        const SizedBox(height: 120),
        Button('Next', focusNode: focus, onPressed: () {}),
      ],
    );
    final text = find.text('ada@example.com');

    /// Opens the card with a mouse, and returns it, over the card's text.
    Future<TestGesture> open(WidgetTester tester) async {
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(find.byKey(const Key('trigger'))));
      await tester.pump(HoverCard.defaultOpenDelay);
      await tester.pumpAndSettle();
      await mouse.moveTo(tester.getRect(text).centerLeft + const Offset(1, 0));
      await tester.pump();
      return mouse;
    }

    Future<void> selectPastTheEdge(
      WidgetTester tester,
      TestGesture mouse,
    ) async {
      final from = tester.getRect(text).centerLeft;
      await mouse.down(from + const Offset(1, 0));
      for (var i = 1; i <= 30; i++) {
        await mouse.moveTo(from + Offset(20.0 * i, 0));
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(text, findsOneWidget, reason: 'open while the drag goes on');
      await mouse.up();
      await tester.pump();
    }

    testWidgets('selects its text, and stays while some is selected', (
      tester,
    ) async {
      await _pump(tester, card());
      final mouse = await open(tester);
      await selectPastTheEdge(tester, mouse);
      await tester.pump(const Duration(seconds: 2));
      expect(text, findsOneWidget);
      expect(await _copy(tester), 'ada@example.com');

      // A click on the page lets it go.
      await tester.tapAt(const Offset(700, 500), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      expect(text, findsNothing);
    });

    testWidgets('pressed and left closes as before, and gives the keyboard '
        'back', (tester) async {
      await _pump(tester, card());
      focus.requestFocus();
      final mouse = await open(tester);
      await mouse.down(tester.getCenter(text));
      await tester.pump(const Duration(milliseconds: 150));
      await mouse.up();
      await tester.pump();
      expect(focus.hasFocus, isFalse, reason: 'the card has it, to copy');
      await mouse.moveTo(const Offset(700, 500));
      await tester.pump(HoverCard.defaultCloseDelay);
      await tester.pumpAndSettle();
      expect(text, findsNothing);
      expect(focus.hasFocus, isTrue);
    });

    testWidgets('that lets the pointer through has no text to select', (
      tester,
    ) async {
      await _pump(tester, card(interactive: false));
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      await mouse.moveTo(tester.getCenter(find.byKey(const Key('trigger'))));
      await tester.pump(HoverCard.defaultOpenDelay);
      await tester.pumpAndSettle();
      expect(text, findsOneWidget);
      expect(SelectionContainer.maybeOf(tester.element(text)), isNull);
    });
  });
}

/// A [FieldQuickDiff] in a popover, as a [FieldShell] opens it.
class const _QuickDiff(final FieldDiff diff) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Popover(
    autofocus: false,
    anchor: (context, controller) =>
        Tappable(onTap: controller.toggle, child: const Text('Edited')),
    content: (context, controller) => FieldQuickDiff(diff),
  );
}
