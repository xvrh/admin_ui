import 'dart:io';

import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

typedef _Area = Widget Function(
  ValueChanged<SelectedContent?> onSelectionChanged,
  Widget,
);

Widget _kit(ValueChanged<SelectedContent?> onSelectionChanged, Widget child) =>
    TextSelectionArea(onSelectionChanged: onSelectionChanged, child: child);

Widget _flutters(
  ValueChanged<SelectedContent?> onSelectionChanged,
  Widget child,
) => SelectionArea(onSelectionChanged: onSelectionChanged, child: child);

class _Page {
  var presses = 0;
  SelectedContent? selected;
}

Future<_Page> _pump(WidgetTester tester, _Area area) async {
  final page = _Page();
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(defaultTokens),
      home: area(
        (content) => page.selected = content,
        Material(
          child: Center(
            child: Column(
              mainAxisSize: .min,
              children: [
                const Text('Order 1042 shipped on Monday'),
                const SizedBox(height: 24),
                SizedBox(
                  width: 120,
                  child: Button('Ship', onPressed: () => page.presses++),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return page;
}

/// A mouse press at [from] that moves [distance] pixels to the right, one
/// pixel at a time, before it is released.
Future<void> _slide(WidgetTester tester, Offset from, double distance) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: from);
  await mouse.down(from);
  for (var moved = 0; moved < distance; moved++) {
    await mouse.moveBy(const Offset(1, 0));
  }
  await mouse.up();
  await mouse.removePointer();
  await tester.pumpAndSettle();
}

Offset _leftOfCentre(WidgetTester tester, Finder finder, double by) =>
    tester.getCenter(finder) - Offset(by / 2, 0);

/// The selected part of each text that has one.
List<String> _selected(WidgetTester tester) => [
  for (final text in tester.renderObjectList<RenderParagraph>(
    find.byType(RichText),
  ))
    for (final part in text.selections)
      if (!part.isCollapsed) part.textInside(text.text.toPlainText()),
];

void main() {
  testWidgets('a click that slides 10 pixels still presses the button', (
    tester,
  ) async {
    final page = await _pump(tester, _kit);
    await _slide(tester, _leftOfCentre(tester, find.byType(Button), 10), 10);
    expect(page.presses, 1);
  });

  testWidgets('a click that slides past a tap\'s travel is no click', (
    tester,
  ) async {
    final page = await _pump(tester, _kit);
    await _slide(
      tester,
      _leftOfCentre(tester, find.byType(Button), kTouchSlop + 6),
      kTouchSlop + 6,
    );
    expect(page.presses, 0);
  });

  for (final distance in [10.0, 30.0, 200.0]) {
    testWidgets('a drag of $distance pixels over text selects what '
        'SelectionArea does', (tester) async {
      Future<String?> select(_Area area) async {
        final page = await _pump(tester, area);
        final text = find.text('Order 1042 shipped on Monday');
        await _slide(
          tester,
          tester.getTopLeft(text) + const Offset(1, 8),
          distance,
        );
        expect(page.presses, 0);
        return page.selected?.plainText;
      }

      final flutters = await select(_flutters);
      expect(flutters, isNotEmpty);
      expect(await select(_kit), flutters);
    });
  }

  testWidgets('a drag from the button onto the text selects what '
      'SelectionArea does', (tester) async {
    Future<String?> select(_Area area) async {
      final page = await _pump(tester, area);
      final from = tester.getCenter(find.byType(Button));
      final to =
          tester.getTopLeft(find.text('Order 1042 shipped on Monday')) +
          const Offset(30, 8);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: from);
      await mouse.down(from);
      for (var step = 1; step <= 60; step++) {
        await mouse.moveTo(Offset.lerp(from, to, step / 60)!);
      }
      await mouse.up();
      await mouse.removePointer();
      await tester.pumpAndSettle();
      expect(page.presses, 0);
      return page.selected?.plainText;
    }

    final flutters = await select(_flutters);
    expect(flutters, isNotEmpty);
    expect(await select(_kit), flutters);
  });

  group('Shift and a click', () {
    const desktop = TargetPlatformVariant({.macOS, .windows});

    /// Clicks the text, then with Shift at [to], held for [hold].
    Future<void> grow(WidgetTester tester, Offset to, Duration hold) async {
      final text = tester.getRect(find.text('Order 1042 shipped on Monday'));
      Future<void> click(Offset at, Duration hold) async {
        final mouse = await tester.startGesture(at, kind: .mouse);
        await tester.pump(hold);
        await mouse.up();
        await tester.pump(kDoubleTapTimeout);
        await tester.pumpAndSettle();
      }

      await click(text.centerLeft + const Offset(1, 0), Duration.zero);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await click(to, hold);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    }

    for (final milliseconds in [20, 300]) {
      final hold = Duration(milliseconds: milliseconds);

      for (final (name, area) in [('here', _kit), ('in Flutter', _flutters)]) {
        testWidgets('on text selects up to it $name, held $milliseconds ms', (
          tester,
        ) async {
          final page = await _pump(tester, area);
          final text = find.text('Order 1042 shipped on Monday');
          await grow(tester, tester.getRect(text).centerRight, hold);
          expect(_selected(tester), ['Order 1042 shipped on Monday']);
          expect(page.selected?.plainText, 'Order 1042 shipped on Monday');
        }, variant: desktop);
      }

      testWidgets('on a button only presses it, held $milliseconds ms', (
        tester,
      ) async {
        final page = await _pump(tester, _kit);
        await grow(tester, tester.getCenter(find.text('Ship')), hold);
        expect(page.presses, 1);
        expect(_selected(tester), isEmpty);
      }, variant: desktop);
    }

    testWidgets('on a button, held, selects under Flutter\'s SelectionArea', (
      tester,
    ) async {
      await _pump(tester, _flutters);
      await grow(
        tester,
        tester.getCenter(find.text('Ship')),
        const Duration(milliseconds: 300),
      );
      expect(_selected(tester), isNotEmpty);
    }, variant: desktop);
  });

  group('an area inside another', () {
    const desktop = TargetPlatformVariant({.macOS, .windows});
    const page = 'Order 1042 shipped on Monday';
    const log = 'Parcel left the depot at noon';

    /// What each area last said is selected in it.
    final said = <String, String?>{};
    var presses = 0;

    TextSelectionArea area(String name, Widget child) => TextSelectionArea(
      onSelectionChanged: (content) => said[name] = content?.plainText,
      child: child,
    );

    /// A page's text over an area of its own with a text and a button, with
    /// [between] around that area.
    Future<void> pump(
      WidgetTester tester, {
      Widget Function(Widget child)? between,
      bool alone = false,
    }) async {
      // As in an app that runs: a region that loses the keyboard lets go of
      // its selection only then.
      tester.binding.handleAppLifecycleStateChanged(.resumed);
      said.clear();
      presses = 0;
      final inner = area(
        'inner',
        Column(
          mainAxisSize: .min,
          children: [
            const Text(log),
            const SizedBox(height: 24),
            SizedBox(
              width: 120,
              child: Button('Open', onPressed: () => presses++),
            ),
          ],
        ),
      );
      final content = Material(
        child: Center(
          child: Column(
            mainAxisSize: .min,
            children: [
              const Text(page),
              const SizedBox(height: 40),
              between?.call(inner) ?? inner,
            ],
          ),
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(defaultTokens),
          home: alone ? content : area('outer', content),
        ),
      );
      await tester.pumpAndSettle();
    }

    /// Drags a mouse over [text], from its start, once it was held [hold].
    Future<void> drag(
      WidgetTester tester,
      String text, {
      double distance = 100,
      Duration hold = Duration.zero,
    }) async {
      final from = tester.getTopLeft(find.text(text)) + const Offset(1, 8);
      final mouse = await tester.startGesture(from, kind: .mouse);
      await tester.pump(hold);
      for (var moved = 0; moved < distance; moved += 4) {
        await mouse.moveBy(const Offset(4, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await mouse.up();
      await tester.pump(kDoubleTapTimeout);
      await tester.pumpAndSettle();
    }

    /// What Ctrl+C or ⌘C copies.
    Future<String?> copy(WidgetTester tester) async {
      String? copied;
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      });
      addTearDown(
        () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
      );
      final modifier = defaultTargetPlatform == .macOS
          ? LogicalKeyboardKey.metaLeft
          : LogicalKeyboardKey.controlLeft;
      await tester.sendKeyDownEvent(modifier);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
      await tester.sendKeyUpEvent(modifier);
      await tester.pump();
      return copied;
    }

    for (final milliseconds in [0, 300]) {
      testWidgets('selects its text in a drag, held $milliseconds ms, as it '
          'does alone', (tester) async {
        final hold = Duration(milliseconds: milliseconds);
        await pump(tester, alone: true);
        await drag(tester, log, hold: hold);
        final alone = _selected(tester);
        expect(alone, [isNotEmpty]);

        await pump(tester);
        await drag(tester, log, hold: hold);
        expect(_selected(tester), alone);
        expect(said['inner'], alone.single);
        expect(await copy(tester), alone.single);
      }, variant: desktop);
    }

    for (final (name, between) in <(String, Widget Function(Widget))>[
      ('in an area between them', (child) => area('between', child)),
      (
        'in an AdminScope',
        (child) => SizedBox(height: 200, child: AdminScope(child: child)),
      ),
      (
        'on a page of its own',
        (child) => SizedBox(
          height: 200,
          child: Navigator(
            onGenerateRoute: (_) => PageRouteBuilder<void>(
              pageBuilder: (_, _, _) => Material(child: child),
            ),
          ),
        ),
      ),
    ]) {
      testWidgets('selects its text $name', (tester) async {
        await pump(tester, between: between);
        await drag(tester, page);
        await drag(tester, log);
        expect(_selected(tester), [said['inner']]);
        expect(await copy(tester), said['inner']);
        expect(said['inner'], isNotEmpty);
      }, variant: desktop);
    }

    testWidgets('takes the selection from the page, and gives it back', (
      tester,
    ) async {
      await pump(tester);
      await drag(tester, page);
      expect(said['outer'], isNotEmpty);

      await drag(tester, log);
      expect(said['outer'], isNull);
      expect(said['inner'], isNotEmpty);
      expect(_selected(tester), [said['inner']]);

      await drag(tester, page);
      expect(said['inner'], isNull);
      expect(_selected(tester), [said['outer']]);
      expect(await copy(tester), said['outer']);
    }, variant: desktop);

    testWidgets('lets go of the page\'s selection at a click in it', (
      tester,
    ) async {
      await pump(tester);
      await drag(tester, page);
      await tester.tapAt(tester.getCenter(find.text(log)), kind: .mouse);
      await tester.pumpAndSettle();
      expect(_selected(tester), isEmpty);
      expect(said['outer'], isNull);
    }, variant: desktop);

    testWidgets('lets go of the page\'s selection at a right-click beside its '
        'text', (tester) async {
      await pump(tester);
      await drag(tester, page);
      final beside =
          tester.getCenter(find.byType(Button)) - const Offset(0, 28);
      expect(tester.getRect(find.text(log)).contains(beside), isFalse);
      await tester.tapAt(beside, kind: .mouse, buttons: kSecondaryMouseButton);
      await tester.pumpAndSettle();
      expect(_selected(tester), isEmpty);
      expect(said['outer'], isNull);
    }, variant: desktop);

    testWidgets('keeps the page\'s selection under a finger that scrolls it', (
      tester,
    ) async {
      await pump(
        tester,
        between: (child) =>
            SizedBox(height: 60, child: SingleChildScrollView(child: child)),
      );
      await tester.longPressAt(tester.getCenter(find.text(page)));
      await tester.pumpAndSettle();
      final selected = _selected(tester);
      expect(selected, [isNotEmpty]);

      final finger = await tester.startGesture(
        tester.getCenter(find.text(log)),
      );
      await tester.pump(const Duration(milliseconds: 150));
      await finger.moveBy(const Offset(0, -40));
      await finger.up();
      await tester.pumpAndSettle();
      expect(_selected(tester), selected);
    }, variant: const TargetPlatformVariant({.android, .iOS}));

    testWidgets('keeps a press that a double-click before it delays', (
      tester,
    ) async {
      await pump(
        tester,
        between: (child) => GestureDetector(onDoubleTap: () {}, child: child),
      );
      final from = tester.getCenter(find.text(log));
      await tester.tapAt(from, kind: .mouse);
      await tester.pump(const Duration(milliseconds: 100));
      final mouse = await tester.startGesture(from, kind: .mouse);
      final to = tester.getTopLeft(find.text(page));
      for (var step = 1; step <= 20; step++) {
        await mouse.moveTo(Offset.lerp(from, to, step / 20)!);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await mouse.up();
      await tester.pumpAndSettle();
      expect(said['outer'], isNull);
      expect(find.text(page), findsOneWidget);
      expect(_selected(tester), isNot(contains(startsWith('Order'))));
    }, variant: desktop);

    testWidgets('presses its button in a click that slides 10 pixels', (
      tester,
    ) async {
      await pump(tester);
      await _slide(tester, _leftOfCentre(tester, find.byType(Button), 10), 10);
      expect(presses, 1);
      expect(_selected(tester), isEmpty);
    }, variant: desktop);

    testWidgets('selects from its button to its text', (tester) async {
      await pump(tester);
      final from = tester.getCenter(find.byType(Button));
      final to = tester.getTopLeft(find.text(log)) + const Offset(30, 8);
      final mouse = await tester.startGesture(from, kind: .mouse);
      for (var step = 1; step <= 60; step++) {
        await mouse.moveTo(Offset.lerp(from, to, step / 60)!);
      }
      await mouse.up();
      await tester.pumpAndSettle();
      expect(presses, 0);
      expect(_selected(tester), [isNotEmpty]);
      expect(said['outer'], isNull);
    }, variant: desktop);

    testWidgets('grows its selection with Shift and a click', (tester) async {
      await pump(tester);
      final text = tester.getRect(find.text(log));
      Future<void> click(Offset at) async {
        await tester.tapAt(at, kind: .mouse);
        await tester.pump(kDoubleTapTimeout);
        await tester.pumpAndSettle();
      }

      await click(text.centerLeft + const Offset(1, 0));
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await click(text.centerRight - const Offset(1, 0));
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      expect(_selected(tester), [log]);
      expect(said['inner'], log);
    }, variant: desktop);

    testWidgets('offers Copy as a right-click on what is selected is pressed', (
      tester,
    ) async {
      await pump(tester);
      await drag(tester, log);
      final mouse = await tester.startGesture(
        tester.getTopLeft(find.text(log)) + const Offset(20, 8),
        kind: .mouse,
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();
      expect(find.text('Copy'), findsOneWidget);
      expect(_selected(tester), [said['inner']]);
      expect(said['inner'], isNotEmpty);
      await mouse.up();
      await tester.pumpAndSettle();
      expect(find.text('Copy'), findsOneWidget);
    }, variant: desktop);

    testWidgets('leaves the presses beside it to the page', (tester) async {
      await pump(tester);
      // The same pointer again: what the inner area took was that press alone.
      for (final (text, name) in [
        (log, 'inner'),
        (page, 'outer'),
        (log, 'inner'),
        (page, 'outer'),
      ]) {
        final from = tester.getTopLeft(find.text(text)) + const Offset(1, 8);
        final mouse = await tester.startGesture(from, pointer: 7, kind: .mouse);
        for (var moved = 0; moved < 25; moved++) {
          await mouse.moveBy(const Offset(4, 0));
        }
        await mouse.up();
        await tester.pump(kDoubleTapTimeout);
        await tester.pumpAndSettle();
        expect(_selected(tester), [said[name]]);
      }
    }, variant: desktop);
  });

  testWidgets('under Flutter\'s SelectionArea the same click is lost', (
    tester,
  ) async {
    final page = await _pump(tester, _flutters);
    await _slide(tester, _leftOfCentre(tester, find.byType(Button), 10), 10);
    expect(
      page.presses,
      0,
      reason:
          'Flutter keeps a click that slides under its own SelectionArea now: '
          'TextSelectionArea is no longer needed, and the kit can go back to '
          'SelectionArea',
    );
  });

  for (final (name, area, selects) in [
    ('a right-click held on a field is the field\'s alone', _kit, false),
    (
      'under Flutter\'s SelectionArea the same click selects text beside it',
      _flutters,
      true,
    ),
  ]) {
    testWidgets(name, (tester) async {
      final controller = TextEditingController(text: 'Your cart');
      addTearDown(controller.dispose);
      final focus = FocusNode();
      addTearDown(focus.dispose);
      final page = _Page();
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(defaultTokens),
          home: area(
            (content) => page.selected = content,
            Material(
              child: Column(
                children: [
                  InputField(controller: controller, focusNode: focus),
                  const Text('Order 1042 shipped on Monday'),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final mouse = await tester.startGesture(
        tester.getTopLeft(find.byType(EditableText)) + const Offset(10, 8),
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      await tester.pump(kPressTimeout * 2);
      await mouse.up();
      await tester.pumpAndSettle();

      expect(page.selected?.plainText, selects ? 'Order' : isNull);
      if (selects) return;
      expect(focus.hasFocus, isTrue);
      expect(controller.selection.textInside(controller.text), 'Your');
      expect(find.text('Copy'), findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
  }

  testWidgets('a right-click on text opens the area\'s menu as it is '
      'pressed', (tester) async {
    final page = await _pump(tester, _kit);
    final mouse = await tester.startGesture(
      tester.getCenter(find.text('Order 1042 shipped on Monday')),
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    await tester.pumpAndSettle();
    expect(page.selected?.plainText, isNotEmpty);
    expect(find.text('Copy'), findsOneWidget);
    await mouse.up();
    await tester.pumpAndSettle();
    expect(find.text('Copy'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  group('off any text', () {
    /// A field and a line of text, far from each other, and a button that is
    /// off.
    Future<void> pumpApart(WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(defaultTokens),
          home: const TextSelectionArea(
            child: Material(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: .start,
                  children: [
                    SizedBox(width: 300, child: InputField(value: 'Ada')),
                    SizedBox(height: 200),
                    Text('Order 1042 shipped'),
                    Text('on Monday'),
                    Button('Off', onPressed: null),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> press(WidgetTester tester, Offset at, {int times = 1}) async {
      for (var i = 0; i < times; i++) {
        await tester.tapAt(at, kind: PointerDeviceKind.mouse);
        await tester.pump(const Duration(milliseconds: 60));
      }
      await tester.pumpAndSettle();
    }

    Future<void> rightClick(WidgetTester tester, Offset at) async {
      await tester.tapAt(
        at,
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();
    }

    Future<void> dragOverLines(WidgetTester tester) async {
      final from = tester.getRect(find.text('Order 1042 shipped')).centerLeft;
      final to = tester.getRect(find.text('on Monday')).centerRight;
      final mouse = await tester.startGesture(
        from,
        kind: PointerDeviceKind.mouse,
      );
      for (var i = 1; i <= 10; i++) {
        await mouse.moveTo(Offset.lerp(from, to, i / 10)!);
        await tester.pump(const Duration(milliseconds: 10));
      }
      await mouse.up();
      await tester.pumpAndSettle();
      expect(_selected(tester), ['Order 1042 shipped', 'on Monday']);
    }

    /// What Flutter does in a browser as the right button goes down over the
    /// area, before any gesture is told apart: it asks the area straight.
    void rightClickInBrowser(WidgetTester tester, Offset at) {
      final region = find.descendant(
        of: find.byType(TextSelectionArea),
        matching: find.byType(SelectionContainer),
      );
      tester
          .widgetList<SelectionContainer>(region)
          .first
          .delegate!
          .dispatchSelectionEvent(SelectWordSelectionEvent(globalPosition: at));
    }

    const desktops = TargetPlatformVariant({
      TargetPlatform.macOS,
      TargetPlatform.windows,
      TargetPlatform.linux,
    });
    const blank = Offset(600, 120);
    Offset order(WidgetTester tester) =>
        tester.getCenter(find.text('Order 1042 shipped'));

    for (final (name, times) in [('double', 2), ('triple', 3)]) {
      testWidgets('a $name-click selects nothing', (tester) async {
        await pumpApart(tester);
        await press(tester, blank, times: times);
        expect(_selected(tester), isEmpty);
        await press(tester, tester.getCenter(find.text('Off')), times: times);
        expect(_selected(tester), isEmpty, reason: 'on a button that is off');
        // Beside the line, in the room it was given.
        await press(tester, order(tester).translate(300, 0), times: times);
        expect(_selected(tester), isEmpty, reason: 'beside a line');
      }, variant: desktops);
    }

    testWidgets('a right-click selects nothing and opens no menu', (
      tester,
    ) async {
      await pumpApart(tester);
      await rightClick(tester, blank);
      expect(_selected(tester), isEmpty);
      expect(find.text('Copy'), findsNothing);
    }, variant: desktops);

    testWidgets('a right-click in a browser selects nothing', (tester) async {
      await pumpApart(tester);
      for (final at in [blank, tester.getCenter(find.byType(EditableText))]) {
        rightClickInBrowser(tester, at);
        await tester.pump();
        expect(_selected(tester), isEmpty, reason: '$at');
      }
    });

    testWidgets('a right-click in a browser leaves what is selected', (
      tester,
    ) async {
      await pumpApart(tester);
      await dragOverLines(tester);
      for (final at in [blank, order(tester)]) {
        rightClickInBrowser(tester, at);
        await tester.pump();
        expect(_selected(tester), [
          'Order 1042 shipped',
          'on Monday',
        ], reason: '$at');
      }
    });

    testWidgets('a right-click on what is selected offers to copy it all', (
      tester,
    ) async {
      await pumpApart(tester);
      await dragOverLines(tester);
      await rightClick(tester, order(tester));
      expect(_selected(tester), ['Order 1042 shipped', 'on Monday']);
      expect(find.text('Copy'), findsOneWidget);
    }, variant: desktops);

    testWidgets('a word is still selected by a double-click, and a line by a '
        'triple one', (tester) async {
      await pumpApart(tester);
      final order = tester.getRect(find.text('Order 1042 shipped'));
      final word = order.centerLeft + const Offset(4, 0);
      await press(tester, word, times: 2);
      expect(_selected(tester), ['Order']);
      await tester.pump(const Duration(seconds: 1));
      await press(tester, word, times: 3);
      expect(_selected(tester), ['Order 1042 shipped']);
      await tester.pump(const Duration(seconds: 1));
      // On a selection too, which the first press drops.
      await press(tester, word, times: 2);
      expect(_selected(tester), ['Order']);
    }, variant: desktops);

    testWidgets('a finger held near a word selects it, and far from any '
        'nothing', (tester) async {
      await pumpApart(tester);
      await tester.longPressAt(order(tester).translate(0, -20));
      await tester.pumpAndSettle();
      expect(_selected(tester), hasLength(1));
      await tester.tapAt(blank);
      await tester.pumpAndSettle();
      await tester.longPressAt(blank);
      await tester.pumpAndSettle();
      expect(_selected(tester), isEmpty);
    }, variant: const TargetPlatformVariant({.android, .iOS}));
  });

  testWidgets('a field\'s own button, held, leaves the field its cursor', (
    tester,
  ) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(defaultTokens),
        home: TextSelectionArea(
          child: Material(
            child: Column(
              children: [
                PasswordField(focusNode: focus, value: 'secret'),
                const Text('Order 1042 shipped'),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(EditableText), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(focus.hasFocus, isTrue);

    Future<void> hold(Finder target) async {
      final mouse = await tester.startGesture(
        tester.getCenter(target),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump(const Duration(milliseconds: 150));
      await mouse.up();
      await tester.pumpAndSettle();
    }

    await hold(find.byType(IconAction));
    final field = tester.widget<EditableText>(find.byType(EditableText));
    expect(field.obscureText, isFalse);
    expect(focus.hasFocus, isTrue);

    await hold(find.text('Order 1042 shipped'));
    expect(focus.hasFocus, isFalse, reason: 'a press on the page takes it');
  }, variant: TargetPlatformVariant.desktop());

  testWidgets('Tab goes to the first control, past the area', (tester) async {
    await _pump(tester, _kit);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    final focused = FocusManager.instance.primaryFocus!.context!;
    expect(
      find.descendant(
        of: find.byType(Button),
        matching: find.byElementPredicate((element) => element == focused),
      ),
      findsOneWidget,
    );
  });

  testWidgets('under Flutter\'s SelectionArea Tab stops on the area first', (
    tester,
  ) async {
    await _pump(tester, _flutters);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'SelectableRegion',
      reason:
          'Flutter leaves its SelectionArea out of the Tab order now: '
          'TextSelectionArea need not bring a focus node of its own',
    );
  });

  group('the keyboard', () {
    /// A text on its own, above a text in a widget that takes the keyboard as
    /// it is pressed.
    Future<FocusNode> pumpPanel(
      WidgetTester tester,
      Widget Function(Widget child) area,
    ) async {
      final panel = FocusNode(debugLabel: 'panel');
      addTearDown(panel.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(defaultTokens),
          home: area(
            Material(
              child: Column(
                children: [
                  const Text('Order 1042 shipped on Monday'),
                  Focus(
                    focusNode: panel,
                    child: Listener(
                      onPointerDown: (_) => panel.requestFocus(),
                      child: const Text('Two parcels'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return panel;
    }

    Future<void> press(
      WidgetTester tester,
      String text, {
      PointerDeviceKind kind = PointerDeviceKind.mouse,
      int buttons = kPrimaryButton,
    }) async {
      final pointer = await tester.startGesture(
        tester.getCenter(find.text(text)),
        kind: kind,
        buttons: buttons,
      );
      await tester.pump(kPressTimeout * 2);
      await pointer.up();
      // Past the double-click window: the next press is a click of its own.
      await tester.pump(kDoubleTapTimeout);
      await tester.pumpAndSettle();
    }

    final mac = TargetPlatformVariant.only(TargetPlatform.macOS);

    for (final (name, kind, buttons) in [
      ('a click', PointerDeviceKind.mouse, kPrimaryButton),
      ('a right-click', PointerDeviceKind.mouse, kSecondaryButton),
      ('a finger\'s tap', PointerDeviceKind.touch, kPrimaryButton),
    ]) {
      testWidgets('$name leaves it to the widget it lands on, and takes it '
          'from any other', (tester) async {
        final panel = await pumpPanel(
          tester,
          (child) => TextSelectionArea(child: child),
        );
        await press(tester, 'Two parcels', kind: kind, buttons: buttons);
        expect(panel.hasPrimaryFocus, isTrue);

        await press(
          tester,
          'Order 1042 shipped on Monday',
          kind: kind,
          buttons: buttons,
        );
        expect(panel.hasFocus, isFalse);
        expect(
          FocusManager.instance.primaryFocus?.debugLabel,
          'TextSelectionArea',
        );
      }, variant: mac);
    }

    testWidgets('a click leaves it to the widget it lands on in an area with '
        'a focus node of the app\'s', (tester) async {
      final area = FocusNode();
      addTearDown(area.dispose);
      final panel = await pumpPanel(
        tester,
        (child) => TextSelectionArea(focusNode: area, child: child),
      );
      await press(tester, 'Two parcels');
      expect(panel.hasPrimaryFocus, isTrue);
      await press(tester, 'Order 1042 shipped on Monday');
      expect(area.hasPrimaryFocus, isTrue);
    }, variant: mac);

    testWidgets('a click leaves it to a widget in a focus scope of its own', (
      tester,
    ) async {
      final panel = await pumpPanel(
        tester,
        (child) => TextSelectionArea(child: FocusScope(child: child)),
      );
      await press(tester, 'Two parcels');
      expect(panel.hasPrimaryFocus, isTrue);
      await press(tester, 'Order 1042 shipped on Monday');
      expect(panel.hasFocus, isFalse);
    }, variant: mac);

    testWidgets('under Flutter\'s SelectionArea a click takes it from the '
        'widget it lands on', (tester) async {
      final panel = await pumpPanel(
        tester,
        (child) => SelectionArea(child: child),
      );
      await press(tester, 'Two parcels');
      expect(
        panel.hasFocus,
        isFalse,
        reason:
            'Flutter leaves the keyboard to the widget that is pressed now: '
            'TextSelectionArea need not hand it back',
      );
    }, variant: mac);
  });

  group('a page that replaces the one whose text was selected', () {
    /// The texts on screen that show a selection.
    List<String> selected(WidgetTester tester) => [
      for (final paragraph in tester.renderObjectList<RenderParagraph>(
        find.byType(RichText),
      ))
        if (paragraph.selections.any((selection) => !selection.isCollapsed))
          paragraph.text.toPlainText(),
    ];

    Future<List<String>> selectedOnTheNextPage(
      WidgetTester tester,
      _Area area,
    ) async {
      final next = ValueNotifier(false);
      addTearDown(next.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(defaultTokens),
          home: area(
            (_) {},
            Material(
              child: ValueListenableBuilder(
                valueListenable: next,
                builder: (context, next, _) => KeyedSubtree(
                  key: ValueKey(next),
                  child: Column(
                    mainAxisSize: .min,
                    children: [
                      for (final text
                          in next
                              ? ['Users', 'Search by email', 'ada@example.com']
                              : ['Dashboard', 'Orders shipped', '1042'])
                        Text(text),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final from =
          tester.getTopLeft(find.text('Orders shipped')) + const Offset(1, 8);
      final to = tester.getBottomRight(find.text('1042')) - const Offset(1, 4);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: from);
      await mouse.down(from);
      for (var step = 1; step <= 30; step++) {
        await mouse.moveTo(Offset.lerp(from, to, step / 30)!);
      }
      await mouse.up();
      await mouse.removePointer();
      await tester.pumpAndSettle();
      expect(selected(tester), ['Orders shipped', '1042']);

      next.value = true;
      await tester.pumpAndSettle();
      expect(find.text('Search by email'), findsOneWidget);
      return selected(tester);
    }

    testWidgets('shows none of it', (tester) async {
      expect(await selectedOnTheNextPage(tester, _kit), isEmpty);
    });

    testWidgets('under Flutter\'s SelectionArea shows it on its own text', (
      tester,
    ) async {
      expect(
        await selectedOnTheNextPage(tester, _flutters),
        isNotEmpty,
        reason:
            'Flutter forgets a selection whose text is gone now: '
            'TextSelectionArea need not forget it itself',
      );
    });
  });

  test('the kit\'s own selectable views use TextSelectionArea', () {
    final flutters = RegExp(r'(?<![A-Za-z])SelectionArea\(');
    final offenders = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File &&
            file.path.endsWith('.dart') &&
            flutters.hasMatch(file.readAsStringSync()))
          file.path,
    ];
    expect(offenders, isEmpty, reason: 'Use TextSelectionArea');
  });
}
