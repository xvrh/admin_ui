import 'dart:convert';

import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'drawn_selection.dart';

// Select-all in a JsonView takes the document, whatever part of it is built,
// folded or a tap target.

const _order = {
  'id': 'ord_1',
  'customer': {'email': 'ada@example.com', 'vip': true},
  'tags': ['gift', 'fragile'],
  'notes': <String>[],
};

/// Longer than the view: 1202 lines.
final _orders = [
  for (var i = 0; i < 300; i++) {'number': i, 'paid': i.isEven},
];

String _json(Object? value) =>
    const JsonEncoder.withIndent('  ').convert(value);

/// What an app may put in the data in place of JSON.
class _Stock(var int left) {
  Map<String, Object> toJson() => {'left': left};
}

/// An app's own way to scroll, which counts the keys it is given.
class _Scrolls extends ScrollAction {
  int count = 0;

  @override
  void invoke(ScrollIntent intent, [BuildContext? context]) {
    count++;
    super.invoke(intent, context);
  }
}

ScrollPosition _position(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      ),
    )
    .position;

/// The lines that are built, each with how much of it is drawn as selected.
List<(String, Drawn)> _lines(WidgetTester tester) =>
    drawnTexts(tester, find.byType(ListView));

void _expectAll(WidgetTester tester, Drawn drawn) {
  final lines = _lines(tester);
  expect(lines, isNotEmpty);
  expect(lines.where((line) => line.$2 != drawn), isEmpty);
}

void main() {
  late List<String> written;

  Future<void> pump(WidgetTester tester, Widget view) async {
    tester.binding.handleAppLifecycleStateChanged(.resumed);
    written = clipboard(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(defaultTokens),
        home: AdminScope(
          child: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(width: 500, child: view),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<String?> copy(WidgetTester tester) async {
    written.clear();
    await shortcut(tester, .keyC);
    return written.singleOrNull;
  }

  Future<void> press(
    WidgetTester tester,
    LogicalKeyboardKey key, [
    int times = 1,
  ]) async {
    for (var i = 0; i < times; i++) {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
    }
  }

  Future<void> tab(WidgetTester tester, [int times = 1]) =>
      press(tester, .tab, times);

  testWidgets('takes every line, and copies the document as JSON', (
    tester,
  ) async {
    await pump(tester, const JsonView(data: _order));
    await click(tester, '"id": "ord_1",');
    _expectAll(tester, .none);
    await shortcut(tester, .keyA);
    // The lines that a click folds too.
    expect(_lines(tester).map((line) => line.$1), [
      '{',
      '"id": "ord_1",',
      '"customer": {',
      '"email": "ada@example.com",',
      '"vip": true',
      '},',
      '"tags": [',
      '"gift",',
      '"fragile"',
      '],',
      '"notes": []',
      '}',
    ]);
    _expectAll(tester, .all);
    expect(await copy(tester), _json(_order));
  }, variant: desktop);

  testWidgets('takes a document longer than the view, and shows on the lines '
      'scrolled to', (tester) async {
    await pump(tester, JsonView(data: _orders));
    await click(tester, '"number": 0,');
    await shortcut(tester, .keyA);
    expect(await copy(tester), _json(_orders));

    _position(tester).jumpTo(9000);
    // The lines come in with their selection, not a frame after it.
    await tester.pump();
    expect(find.text('"number": 0,'), findsNothing);
    _expectAll(tester, .all);
    await tester.pumpAndSettle();

    // On a line of its text, then on one that a click folds.
    for (final target in [
      find.textContaining('"number"').hitTestable().first,
      find.text('{').hitTestable().first,
    ]) {
      written.clear();
      await tester.tapAt(
        tester.getTopLeft(target) + const Offset(3, 8),
        kind: .mouse,
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();
      _expectAll(tester, .all);
      await tester.tap(find.text('Copy'));
      await tester.pumpAndSettle();
      expect(written.single, _json(_orders));
    }
  }, variant: desktop);

  testWidgets('leaves the lines out of view to the list', (tester) async {
    await pump(tester, JsonView(data: _orders));
    int built() => find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(RichText, skipOffstage: false),
          skipOffstage: false,
        )
        .evaluate()
        .length;
    _position(tester).jumpTo(400);
    await tester.pumpAndSettle();
    final before = built();
    await tester.tapAt(
      tester.getCenter(find.textContaining('"number"').hitTestable().first),
      kind: .mouse,
    );
    await tester.pumpAndSettle(kDoubleTapTimeout);
    await shortcut(tester, .keyA);
    for (var i = 0; i < 40; i++) {
      _position(tester).jumpTo(_position(tester).pixels + 200);
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(built(), lessThan(before + 15));
  }, variant: desktop);

  testWidgets('copies what is folded and what is cut short', (tester) async {
    final data = {
      ..._order,
      'token': 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJzdWIiOiJhY2NfMzEifQ',
    };
    for (final depth in [0, 1]) {
      await pump(
        tester,
        JsonView(
          key: ValueKey(depth),
          data: data,
          initialExpandDepth: depth,
          showToolbar: false,
        ),
      );
      // Folded whole it has no text that Flutter would select.
      await tab(tester);
      await shortcut(tester, .keyA);
      _expectAll(tester, .all);
      expect(await copy(tester), _json(data));
    }

    // Folding a line leaves the document selected.
    await click(tester, '"customer": { \u20682 keys\u2069 },');
    expect(find.text('"vip": true'), findsOneWidget);
    _expectAll(tester, .all);
    await click(tester, '{');
    expect(_lines(tester), hasLength(1));
    _expectAll(tester, .all);
    expect(await copy(tester), _json(data));
  }, variant: desktop);

  testWidgets('comes to the view with a click on a line that folds or wraps', (
    tester,
  ) async {
    final data = {
      'token': 'x' * 80,
      'tags': <Object>[1],
    };
    await pump(
      tester,
      Column(
        children: [
          const Text('Received today'),
          JsonView(data: data, showToolbar: false),
        ],
      ),
    );
    for (final line in ['"token": "${'x' * 80}",', '"tags": [', '{']) {
      await click(tester, 'Received today');
      await click(tester, line);
      await shortcut(tester, .keyA);
      _expectAll(tester, .all);
      expect(await copy(tester), _json(data));
    }

    // From another line of the view, which moves as the clicked one folds.
    await tab(tester, 3);
    await click(tester, '{ \u20682 keys\u2069 }');
    await tab(tester, 4);
    await click(tester, '{');
    await shortcut(tester, .keyA);
    _expectAll(tester, .all);
    expect(await copy(tester), _json(data));
    await click(tester, '{ \u20682 keys\u2069 }');
    await click(tester, '{');

    // Text selected on the page is still what is copied.
    await click(tester, 'Received today');
    await drag(tester, 'Received today', 'Received today');
    await click(tester, '{ \u20682 keys\u2069 }');
    expect(await copy(tester), 'Received today');
  }, variant: desktop);

  testWidgets('a click on the line that has the keyboard leaves it there', (
    tester,
  ) async {
    await pump(tester, const JsonView(data: _order, showToolbar: false));
    await tab(tester, 3);
    await click(tester, '"customer": {');
    expect(find.text('"vip": true'), findsNothing);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('"vip": true'), findsOneWidget);
    expect(await copy(tester), _json(_order['customer']));
  }, variant: desktop);

  testWidgets('leaves the text selected in a SelectionArea around the view to '
      'the copy keys, at a click on a line that folds', (tester) async {
    written = clipboard(tester);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(defaultTokens),
        home: const Scaffold(
          body: SelectionArea(
            child: Column(
              children: [
                Text('Received today'),
                JsonView(data: _order, showToolbar: false),
              ],
            ),
          ),
        ),
      ),
    );
    await drag(tester, 'Received today', 'Received today');
    await click(tester, '"customer": {');
    expect(await copy(tester), 'Received today');
  }, variant: desktop);

  testWidgets("a finger's tap on a line that folds, or a screen reader's, "
      'leaves the keyboard to the search', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester, const JsonView(data: _order));
    await tester.enterText(find.byType(TextField), 'e');
    await tester.pumpAndSettle();
    final line = find.text('"customer": {');
    await tester.tap(line);
    await tester.pumpAndSettle();
    // On a desktop a tap beside a field takes the keyboard from it.
    if (defaultTargetPlatform == .android) {
      expect(tester.testTextInput.isVisible, isTrue);
    }
    // Also on a line that a mouse has clicked, or pressed for no click.
    await click(tester, '"customer": {');
    await drag(tester, '"customer": {', '{');
    await tester.enterText(find.byType(TextField), 'em');
    await tester.pumpAndSettle();
    tester.semantics.tap(find.semantics.byLabel('"customer": {'));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isTrue);
    handle.dispose();
  }, variant: const TargetPlatformVariant({.android, .macOS, .windows}));

  testWidgets('from a line that has the keyboard, copies the document until '
      'the keyboard moves on', (tester) async {
    await pump(tester, const JsonView(data: _order, showToolbar: false));
    await tab(tester, 2);
    expect(await copy(tester), 'ord_1');
    await shortcut(tester, .keyA);
    _expectAll(tester, .all);
    expect(await copy(tester), _json(_order));

    // Another window has the keyboard, then gives it back.
    for (final state in <AppLifecycleState>[.inactive, .resumed]) {
      tester.binding.handleAppLifecycleStateChanged(state);
      await tester.pumpAndSettle();
      _expectAll(tester, .all);
    }
    expect(await copy(tester), _json(_order));

    await tab(tester);
    _expectAll(tester, .none);
    await tab(tester);
    expect(await copy(tester), 'ord_1');
  }, variant: desktop);

  testWidgets('from a line that scrolls away, is folded away or changes size, '
      'stays with the keyboard in the view', (tester) async {
    await pump(tester, JsonView(data: _orders, showToolbar: false));
    await tab(tester, 3);
    await shortcut(tester, .keyA);
    var pixels = 0.0;
    for (var page = 0; page < 5; page++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await tester.pumpAndSettle();
      expect(_position(tester).pixels, greaterThan(pixels));
      pixels = _position(tester).pixels;
    }
    for (final state in <AppLifecycleState>[.inactive, .resumed]) {
      tester.binding.handleAppLifecycleStateChanged(state);
      await tester.pumpAndSettle();
    }
    _expectAll(tester, .all);
    expect(await copy(tester), _json(_orders));
    await shortcut(tester, .keyA);
    _expectAll(tester, .all);

    await pump(tester, const JsonView(data: _order, showToolbar: false));
    await tab(tester, 4);
    await shortcut(tester, .keyA);
    await click(tester, '"customer": {');
    expect(find.text('"vip": true'), findsNothing);
    _expectAll(tester, .all);
    expect(await copy(tester), _json(_order));

    // A line cut short is a tap target, and no more once it fits.
    final long = {'a': 1, 'token': 'x' * 45};
    Widget view(double width) => Align(
      alignment: Alignment.topLeft,
      child: SizedBox(
        width: width,
        child: JsonView(data: long, showToolbar: false),
      ),
    );
    Future<void> resize(double width) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(defaultTokens),
          home: AdminScope(child: Scaffold(body: view(width))),
        ),
      );
      await tester.pumpAndSettle();
    }

    await resize(400);
    await tab(tester, 3);
    await shortcut(tester, .keyA);
    _expectAll(tester, .all);
    await resize(790);
    _expectAll(tester, .all);
    expect(await copy(tester), _json(long));

    // The view goes with its keyboard and its selection.
    await shortcut(tester, .keyA);
    await pump(tester, const Text('Gone'));
    expect(tester.takeException(), isNull);
  }, variant: desktop);

  testWidgets('gives way to Shift and an arrow, where every line is built', (
    tester,
  ) async {
    await pump(tester, const JsonView(data: _order, showToolbar: false));
    await tab(tester, 2);
    await shortcut(tester, .keyA);
    await withShift(tester, () async {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    });
    // The lines that Flutter selects, but for the last bracket.
    expect(
      await copy(tester),
      '"id": "ord_1",\n"email": "ada@example.com",\n"vip": true\n'
      '"gift",\n"fragile"\n"notes": [',
    );
  }, variant: desktop);

  for (final (name, view, line, copied) in <(String, Widget, String, String)>[
    (
      'JsonView',
      const JsonView(data: {'row': 1}, showToolbar: false),
      '"row": 1',
      _json({'row': 1}),
    ),
    (
      'LogView',
      const SizedBox(height: 80, child: LogView(lines: [LogLine('Sown')])),
      'Sown',
      'Sown',
    ),
  ]) {
    testWidgets('is there for a $name dragged to another place in a list', (
      tester,
    ) async {
      written = clipboard(tester);
      // As a page puts it: what is dragged leaves the scope for the overlay.
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(defaultTokens),
          home: AdminScope(
            child: Scaffold(
              body: ReorderableListView(
                buildDefaultDragHandles: false,
                onReorderItem: (_, _) {},
                children: [
                  Row(
                    key: const ValueKey('dragged'),
                    children: [
                      const ReorderableDragStartListener(
                        index: 0,
                        child: Text('Move'),
                      ),
                      SizedBox(width: 500, child: view),
                    ],
                  ),
                  const SizedBox(key: ValueKey('other'), height: 100),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await click(tester, line);
      await shortcut(tester, .keyA);
      final mouse = await tester.startGesture(
        tester.getCenter(find.text('Move')),
        kind: .mouse,
      );
      await tester.pump(kPressTimeout);
      for (var i = 0; i < 6; i++) {
        await mouse.moveBy(const Offset(0, 20));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await mouse.up();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await click(tester, line);
      await shortcut(tester, .keyA);
      expect(await copy(tester), copied);
      expect(tester.takeException(), isNull);
    }, variant: desktop);
  }

  testWidgets('a key that scrolls moves the lines after a click on one, and '
      'the page where they are all in sight', (tester) async {
    final page = ScrollController();
    addTearDown(page.dispose);
    await pump(
      tester,
      SizedBox(
        height: 600,
        child: ListView(
          key: const Key('page'),
          controller: page,
          children: [
            JsonView(data: _orders, maxHeight: 300, showToolbar: false),
            const JsonView(data: {'short': 1}, showToolbar: false),
            const SizedBox(height: 900),
          ],
        ),
      ),
    );
    final lines = Scrollable.of(tester.element(find.text('"number": 0,')))
        .position;
    for (final line in ['"number": 0,', '{']) {
      lines.jumpTo(0);
      await tester.pumpAndSettle();
      await tester.tapAt(
        tester.getTopLeft(find.text(line).first) + const Offset(3, 8),
        kind: .mouse,
      );
      await tester.pumpAndSettle(kDoubleTapTimeout);
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await tester.pumpAndSettle();
      expect(lines.pixels, greaterThan(100), reason: line);
      expect(page.offset, 0);
    }
    await click(tester, '"short": 1');
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.pumpAndSettle();
    expect(page.offset, greaterThan(100));
  }, variant: desktop);

  testWidgets('a key that scrolls is for the action around the view, an app\'s '
      'or a popover\'s', (tester) async {
    final others = ScrollController();
    addTearDown(others.dispose);
    await pump(
      tester,
      ListView(
        key: const Key('page'),
        children: [
          Popover(
            anchor: (_, popover) =>
                TextButton(onPressed: popover.open, child: const Text('Open')),
            content: (_, _) => SizedBox(
              width: 400,
              height: 300,
              child: Column(
                children: [
                  const JsonView(data: {'short': 1}, showToolbar: false),
                  Expanded(
                    child: ListView(
                      controller: others,
                      children: const [SizedBox(height: 900)],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 2000),
        ],
      ),
    );
    await click(tester, 'Open');
    await click(tester, '"short": 1');
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    await tester.pumpAndSettle();
    expect(find.text('"short": 1'), findsOneWidget);
    expect(others.offset, greaterThan(50));

    final scrolls = _Scrolls();
    for (final data in [
      const {'number': 0},
      {'number': 0, 'orders': _orders},
    ]) {
      scrolls.count = 0;
      await pump(
        tester,
        Actions(
          actions: {ScrollIntent: scrolls},
          child: ListView(
            key: const Key('page'),
            children: [
              JsonView(data: data, maxHeight: 300, showToolbar: false),
            ],
          ),
        ),
      );
      await tester.tapAt(
        tester.getTopLeft(find.textContaining('"number": 0')) +
            const Offset(4, 8),
        kind: .mouse,
      );
      await tester.pumpAndSettle(kDoubleTapTimeout);
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await tester.pumpAndSettle();
      expect(scrolls.count, 1);
    }
    final lines = Scrollable.of(
      tester.element(find.textContaining('keys').last),
    );
    expect(lines.position.pixels, greaterThan(100));

    // One that leaves the key to what is around the app.
    for (final data in [
      const {'number': 0},
      {'number': 0, 'orders': _orders},
    ]) {
      await pump(
        tester,
        Actions(
          actions: {ScrollIntent: DoNothingAction(consumesKey: false)},
          child: JsonView(data: data, maxHeight: 300, showToolbar: false),
        ),
      );
      await tester.tapAt(
        tester.getTopLeft(find.textContaining('"number": 0')) +
            const Offset(4, 8),
        kind: .mouse,
      );
      await tester.pumpAndSettle(kDoubleTapTimeout);
      expect(await tester.sendKeyEvent(LogicalKeyboardKey.pageDown), isFalse);
    }

    // An action that has no use for where the key was pressed.
    var called = 0;
    await pump(
      tester,
      Actions(
        actions: {
          ScrollIntent: CallbackAction<ScrollIntent>(onInvoke: (_) => called++),
        },
        child: const JsonView(data: {'number': 0}, showToolbar: false),
      ),
    );
    await click(tester, '"number": 0');
    await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
    expect(called, 1);
  }, variant: desktop);

  testWidgets('the place of a click is no selection while its line is out of '
      'view', (tester) async {
    final data = {
      'id': 1,
      'customer': {'vip': true},
      'items': [for (var i = 0; i < 300; i++) i],
    };
    // Held on a line that folds, a click is also one on the text above it.
    for (final line in ['"id": 1,', '"customer": {']) {
      await pump(
        tester,
        JsonView(key: UniqueKey(), data: data, showToolbar: false),
      );
      final mouse = await tester.startGesture(
        tester.getTopLeft(find.text(line)) + const Offset(3, 8),
        kind: .mouse,
      );
      await tester.pump(const Duration(milliseconds: 150));
      await mouse.up();
      await tester.pumpAndSettle(kDoubleTapTimeout);
      await press(tester, .pageDown, 3);
      expect(_position(tester).pixels, greaterThan(500));
      await withShift(tester, () => press(tester, .arrowRight));
      expect(tester.takeException(), isNull);
      _expectAll(tester, .none);
    }
  }, variant: desktop);

  testWidgets('the place of a click is there again as its line comes back', (
    tester,
  ) async {
    await pump(
      tester,
      JsonView(
        data: [for (var i = 0; i < 300; i++) 'entry $i'],
        showToolbar: false,
      ),
    );
    await click(tester, '"entry 3",');
    await press(tester, .pageDown, 3);
    expect(_position(tester).pixels, greaterThan(500));
    await press(tester, .pageUp, 3);
    expect(_position(tester).pixels, 0);
    await withShift(
      tester,
      () => tester.tapAt(
        // Between two letters, clear of the scrollbar.
        tester.getTopLeft(find.text('"entry 6",')) + const Offset(40, 8),
        kind: .mouse,
      ),
    );
    expect(await copy(tester), endsWith('"entry 4",\n"entry 5",\n"en'));
  }, variant: desktop);

  testWidgets('scrolls the page sideways where that is asked for', (
    tester,
  ) async {
    final page = ScrollController();
    addTearDown(page.dispose);
    await pump(
      tester,
      SingleChildScrollView(
        controller: page,
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: 900,
          child: JsonView(
            data: [for (var i = 0; i < 300; i++) i],
            showToolbar: false,
          ),
        ),
      ),
    );
    await click(tester, '2,');
    Actions.invoke(
      FocusManager.instance.primaryFocus!.context!,
      const ScrollIntent(direction: .right),
    );
    await tester.pumpAndSettle();
    expect(page.offset, 50);
  }, variant: desktop);

  testWidgets('a drag that the wheel scrolls past its first line selects on', (
    tester,
  ) async {
    await pump(
      tester,
      JsonView(data: [for (var i = 0; i < 300; i++) i], showToolbar: false),
    );
    final at = tester.getTopLeft(find.text('2,')) + const Offset(1, 8);
    final mouse = await tester.startGesture(at, kind: .mouse);
    await tester.pump(const Duration(milliseconds: 150));
    // A drag, though of no letter yet.
    await mouse.moveBy(const Offset(3, 0));
    await tester.pump(const Duration(milliseconds: 50));
    for (var i = 0; i < 5; i++) {
      await tester.sendEventToBinding(
        PointerScrollEvent(position: at, scrollDelta: const Offset(0, 200)),
      );
      await tester.pump(const Duration(milliseconds: 60));
    }
    expect(find.text('2,').hitTestable(), findsNothing);
    await mouse.moveTo(tester.getCenter(find.byType(ListView)));
    await tester.pump(const Duration(milliseconds: 50));
    await mouse.up();
    await tester.pumpAndSettle(kDoubleTapTimeout);
    expect((await copy(tester))?.split('\n').length, greaterThan(5));
  }, variant: desktop);

  testWidgets('a click whose line goes before the button is up takes no '
      'keyboard', (tester) async {
    final typed = FocusNode();
    addTearDown(typed.dispose);
    Future<void> show(Widget view) => pump(
      tester,
      Column(
        children: [
          TextField(focusNode: typed),
          view,
        ],
      ),
    );
    const order = JsonView.source('{"id": 1}', showToolbar: false);
    for (final next in <Widget>[
      const Text('Loading'),
      const JsonView.source('{"id": ', showToolbar: false),
    ]) {
      await show(order);
      final mouse = await tester.startGesture(
        tester.getTopLeft(find.text('{')) + const Offset(3, 8),
        kind: .mouse,
      );
      await show(next);
      await mouse.up();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      typed.requestFocus();
      await show(order);
      expect(typed.hasPrimaryFocus, isTrue);
    }
  }, variant: desktop);

  testWidgets('leaves nothing to copy once a mouse on a phone lets go of a '
      'document whose lines all fold', (tester) async {
    await pump(
      tester,
      const JsonView(
        data: [
          {'a': 1},
          {'b': 2},
        ],
        initialExpandDepth: 1,
        showToolbar: false,
      ),
    );
    final region = tester.state<SelectableRegionState>(
      find.byWidgetPredicate((widget) => widget is SelectableRegion).last,
    );
    bool copies() =>
        region.contextMenuButtonItems.any((item) => item.type == .copy);
    await tab(tester);
    await shortcut(tester, .keyA);
    _expectAll(tester, .all);
    expect(copies(), isTrue);
    await drag(tester, '[', ']');
    _expectAll(tester, .none);
    expect(copies(), isFalse);
  }, variant: const TargetPlatformVariant({.android, .iOS}));

  testWidgets('stays whole at Shift and a key where every line folds', (
    tester,
  ) async {
    await pump(
      tester,
      const JsonView(
        data: {
          'a': {'x': 1},
          'b': {'y': 2},
        },
        showToolbar: false,
        initialExpandDepth: 1,
      ),
    );
    await tab(tester);
    await shortcut(tester, .keyA);
    for (final key in [
      LogicalKeyboardKey.arrowLeft,
      LogicalKeyboardKey.arrowRight,
      LogicalKeyboardKey.arrowUp,
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.home,
      LogicalKeyboardKey.end,
    ]) {
      await withShift(tester, () => tester.sendKeyEvent(key));
      expect(tester.takeException(), isNull);
      _expectAll(tester, .all);
    }
    expect(
      await copy(tester),
      _json({
        'a': {'x': 1},
        'b': {'y': 2},
      }),
    );
  }, variant: desktop);

  testWidgets('copies the lines a search keeps as they are shown', (
    tester,
  ) async {
    // The app changes the data it gave, and the view still shows the first.
    final tags = ['gift'];
    final stock = _Stock(3);
    await pump(
      tester,
      JsonView(data: {'id': 1, 'tags': tags, 'tagged': stock}),
    );
    await tester.enterText(find.byType(TextField), 'tag');
    await tester.pumpAndSettle();
    tags.add('late');
    stock.left = 2;
    await click(tester, '{');
    await shortcut(tester, .keyA);
    expect(
      await copy(tester),
      _json({
        'tags': ['gift'],
        'tagged': {'left': 3},
      }),
    );
  }, variant: desktop);

  testWidgets('takes the lines a search keeps, as JSON', (tester) async {
    await pump(tester, const JsonView(data: _order));
    for (final (query, copied) in [
      (
        'EMAIL',
        {
          'customer': {'email': 'ada@example.com'},
        },
      ),
      (
        'fragile',
        {
          'tags': ['fragile'],
        },
      ),
      // Found by its key alone, a line is folded, with all that is in it.
      ('customer', {'customer': _order['customer']}),
      ('notes', {'notes': <String>[]}),
      // Of one found with some of what is in it, those alone.
      (
        't',
        {
          'customer': {'vip': true},
          'tags': ['gift'],
          'notes': <String>[],
        },
      ),
    ]) {
      await tester.enterText(find.byType(TextField), query);
      await tester.pumpAndSettle();
      await click(tester, '{');
      await shortcut(tester, .keyA);
      _expectAll(tester, .all);
      expect(await copy(tester), _json(copied), reason: query);
    }
  }, variant: desktop);

  testWidgets('goes at a click on a text, and a drag after it takes the text '
      'it passes', (tester) async {
    await pump(tester, const JsonView(data: _order));
    await click(tester, '"id": "ord_1",');
    await shortcut(tester, .keyA);
    await click(tester, '"vip": true');
    _expectAll(tester, .none);
    expect(await copy(tester), isNot(contains('ord_1')));

    await shortcut(tester, .keyA);
    await drag(tester, '"id": "ord_1",', '"vip": true');
    expect(
      await copy(tester),
      '"id": "ord_1",\n"email": "ada@example.com",\n"vip": true',
    );
  }, variant: desktop);

  testWidgets('follows the data, and goes with it', (tester) async {
    await pump(tester, const JsonView.source('{"a": 1, "b": 2}'));
    await click(tester, '"a": 1,');
    await shortcut(tester, .keyA);
    await pump(tester, const JsonView.source('{"a": 1, "b": 3, "c": [4]}'));
    _expectAll(tester, .all);
    expect(
      await copy(tester),
      _json({
        'a': 1,
        'b': 3,
        'c': [4],
      }),
    );

    await pump(tester, const JsonView.source('{"a": }'));
    expect(find.byType(ListView), findsNothing);
    await pump(tester, const JsonView.source('{"a": 1, "b": 2}'));
    _expectAll(tester, .none);
    expect(await copy(tester), isNull);

    // Data that a search finds nothing in.
    await tester.enterText(find.byType(TextField), 'b');
    await tester.pumpAndSettle();
    await click(tester, '"b": 2');
    await shortcut(tester, .keyA);
    _expectAll(tester, .all);
    await pump(tester, const JsonView.source('{"a": 1}'));
    expect(find.byType(ListView), findsNothing);
    await pump(tester, const JsonView.source('{"a": 1, "b": 2}'));
    _expectAll(tester, .none);
    expect(await copy(tester), isNull);
  }, variant: desktop);

  testWidgets('leaves nothing selected where a drag was, once its lines are '
      'folded and back', (tester) async {
    await pump(tester, const JsonView(data: _order));
    await drag(tester, '"email": "ada@example.com",', '"vip": true');
    await click(tester, '{');
    expect(_lines(tester), hasLength(1));
    await click(tester, '{ \u20684 keys\u2069 }');
    expect(find.text('"vip": true'), findsOneWidget);
    _expectAll(tester, .none);
  }, variant: desktop);

  testWidgets('a click, a drag and a right-click select nothing in a document '
      'folded whole', (tester) async {
    await pump(tester, const JsonView(data: _order, initialExpandDepth: 0));
    const line = '{ \u20684 keys\u2069 }';
    final at = tester.getTopLeft(find.text(line)) + const Offset(4, 8);
    await tester.tapAt(at, kind: .mouse, buttons: kSecondaryMouseButton);
    await tester.pumpAndSettle();
    _expectAll(tester, .none);
    await drag(tester, line, line);
    _expectAll(tester, .none);
    // Nor in what is folded in it, once it is open.
    await click(tester, line);
    expect(find.text('"id": "ord_1",'), findsOneWidget);
    _expectAll(tester, .none);
    expect(await copy(tester), isNull);
    await click(tester, '{');
    // Beside the lines, once, twice and three times.
    final below = tester.getRect(find.byType(ListView)).bottomLeft;
    for (var i = 0; i < 3; i++) {
      await tester.tapAt(below + const Offset(20, -3), kind: .mouse);
      await tester.pump(const Duration(milliseconds: 60));
    }
    await tester.pumpAndSettle(kDoubleTapTimeout);
    _expectAll(tester, .none);
    expect(tester.takeException(), isNull);
  }, variant: desktop);

  testWidgets(
    'stays whole at Shift and an arrow, where lines are out of view',
    (tester) async {
      await pump(tester, JsonView(data: _orders));
      await click(tester, '"number": 0,');
      await shortcut(tester, .keyA);
      await withShift(
        tester,
        () => tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft),
      );
      _expectAll(tester, .all);
      expect(await copy(tester), _json(_orders));
    },
    variant: desktop,
  );

  testWidgets('of the menu a long press opens takes the document', (
    tester,
  ) async {
    await pump(tester, JsonView(data: _orders));
    final words = tester.getTopLeft(find.text('"number": 1,'));
    await tester.longPressAt(words + const Offset(20, 8));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Select all'));
    await tester.pumpAndSettle();
    _expectAll(tester, .all);
    await tester.tap(find.text('Copy'));
    await tester.pumpAndSettle();
    expect(written.single, _json(_orders));
  }, variant: TargetPlatformVariant.only(.android));
}
