import 'dart:io';

import 'package:admin_ui/ui.dart';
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
