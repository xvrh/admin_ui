import 'dart:async';

import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// The keyboard stays on the card it is on: as Alt and an arrow move it, once
// or several times, wherever it lands and whenever the page has done it, and
// as other people's changes come in around it.

const _desktops = TargetPlatformVariant({
  TargetPlatform.macOS,
  TargetPlatform.windows,
});

/// What a page does with a move its board asks for.
enum _Saves {
  /// Moves the card at once.
  atOnce,

  /// Moves it once it is saved, a second later.
  later,

  /// Takes it from its column, and puts it in the other a second later, as
  /// two lists that load on their own do.
  inTwoSteps,

  /// Moves it at once, and back a second later: the save failed.
  andTakesBack,

  /// Takes it from its column, and puts it back there a second later, last.
  andPutsBack,

  /// Moves it to the last column, whichever was asked for.
  elsewhere,

  /// Takes it from its column, and puts it in the last a second later.
  elsewhereInTwoSteps,
}

class const _Page(
  final Map<String, List<int>> columns, {
  final _Saves saves = _Saves.atOnce,

  /// The cards that open; every other is a Tab stop to move it from.
  final bool Function(int card)? canOpen,
}) extends StatefulWidget {
  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  late final Map<String, List<int>> columns = {
    for (final MapEntry(key: id, value: cards) in widget.columns.entries)
      id: [...cards],
  };

  /// Each move asked for: "1 a→b".
  final moves = <String>[];

  /// Whether the board moves its cards.
  bool movable = true;

  void change(VoidCallback change) => setState(change);

  /// Another person's move, or this page's.
  void put(int card, String to) => setState(() {
    for (final cards in columns.values) {
      cards.remove(card);
    }
    columns[to]!.add(card);
  });

  void _move(int card, String from, String to) {
    moves.add('$card $from→$to');
    void later(VoidCallback then) => Timer(const Duration(seconds: 1), then);
    switch (widget.saves) {
      case _Saves.atOnce:
        put(card, to);
      case _Saves.later:
        later(() => put(card, to));
      case _Saves.inTwoSteps:
        change(() => columns[from]!.remove(card));
        later(() => put(card, to));
      case _Saves.andTakesBack:
        put(card, to);
        later(() => put(card, from));
      case _Saves.andPutsBack:
        change(() => columns[from]!.remove(card));
        later(() => put(card, from));
      case _Saves.elsewhere:
        put(card, columns.keys.last);
      case _Saves.elsewhereInTwoSteps:
        change(() => columns[from]!.remove(card));
        later(() => put(card, columns.keys.last));
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      TextButton(onPressed: () {}, child: const Text('Elsewhere')),
      Expanded(
        child: KanbanBoard<int>(
          padding: EdgeInsets.zero,
          itemKey: (card) => card,
          onMove: movable ? _move : null,
          onCardTap: (_) {},
          canOpen: widget.canOpen,
          cardBuilder: (_, card) => Container(
            key: ValueKey('card $card'),
            // Of several heights, so that no place is guessed right.
            height: 50 + 15.0 * (card % 4),
            padding: KanbanBoard.cardPadding,
            decoration: BoxDecoration(border: Border.all()),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text('card $card'),
            ),
          ),
          columns: [
            for (final MapEntry(key: id, value: cards) in columns.entries)
              KanbanColumn(id: id, title: 'Column $id', items: cards),
          ],
        ),
      ),
    ],
  );
}

Future<_PageState> _pump(
  WidgetTester tester,
  _Page page, {
  TextDirection direction = TextDirection.ltr,
}) async {
  tester.view.physicalSize = const Size(1000, 600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(irisTheme.tokens),
      builder: (context, child) =>
          Directionality(textDirection: direction, child: child!),
      home: Scaffold(body: page),
    ),
  );
  return tester.state(find.byType(_Page));
}

Finder _card(int card) => find.byKey(ValueKey('card $card'));

/// The card the keyboard is on, itself or through its menu; null when it is
/// on none.
int? _focused() {
  final node = FocusManager.instance.primaryFocus!;
  int? card;
  (node.context! as Element).visitAncestorElements((element) {
    if (element.widget.key case ValueKey<Object>(value: final int key)) {
      card = key;
    }
    return card == null && element.widget is! KanbanBoard<int>;
  });
  return card;
}

/// The board, where the keyboard is on [card]: with its ring, all in sight.
void _expectOn(WidgetTester tester, int card) {
  expect(_focused(), card);
  final rect = tester.getRect(_card(card));
  final ring = find.byWidgetPredicate(
    (w) =>
        w is DecoratedBox &&
        w.decoration is BoxDecoration &&
        (w.decoration as BoxDecoration).border?.top.color ==
            irisTheme.tokens.palette.focusRing,
  );
  expect(ring, findsOneWidget);
  expect(tester.getRect(ring).contains(rect.center), isTrue);
  // In its column, and in the board.
  final scrolls = find.ancestor(
    of: _card(card),
    matching: find.byType(Scrollable),
  );
  expect(scrolls, findsNWidgets(2));
  for (final scroll in scrolls.evaluate()) {
    final shown = tester.getRect(find.byWidget(scroll.widget));
    expect(shown.intersect(rect), rect, reason: 'card $card is in sight');
  }
}

Future<void> _tabTo(WidgetTester tester, int card) async {
  for (var i = 0; i < 40; i++) {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    if (_focused() == card) return;
  }
  fail('Tab does not reach card $card');
}

Future<void> _alt(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
  await tester.sendKeyEvent(key);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
}

Future<void> _altRight(WidgetTester tester) =>
    _alt(tester, LogicalKeyboardKey.arrowRight);

/// The scroll along [axis] of the board, or of the column [of].
ScrollPosition _scroll(WidgetTester tester, Axis axis, {String? of}) => tester
    .stateList<ScrollableState>(
      find.descendant(
        of: of == null
            ? find.byType(KanbanBoard<int>)
            : find
                  .ancestor(
                    of: find.text('Column $of'),
                    matching: find.byType(AnimatedContainer),
                  )
                  .first,
        matching: find.byType(Scrollable),
      ),
    )
    .firstWhere((s) => axisDirectionToAxis(s.axisDirection) == axis)
    .position;

void main() {
  const few = {
    'a': [1, 2, 3],
    'b': [4],
    'c': <int>[],
  };

  /// A column with room for some eight cards, and sixty in it.
  final long = {
    'a': [1, 2, 3],
    'b': [for (var i = 100; i < 160; i++) i],
    'c': <int>[],
  };

  group('Alt+→ again moves the same card', () {
    for (final opens in [true, false]) {
      testWidgets('one that ${opens ? 'opens' : 'does not open'}', (
        tester,
      ) async {
        final page = await _pump(
          tester,
          _Page(const {...few, 'd': []}, canOpen: (_) => opens),
        );
        await _tabTo(tester, 2);
        await _altRight(tester);
        await tester.pumpAndSettle();
        _expectOn(tester, 2);
        await _altRight(tester);
        await tester.pumpAndSettle();
        _expectOn(tester, 2);
        // The last column was out of sight.
        await _altRight(tester);
        await tester.pumpAndSettle();
        _expectOn(tester, 2);
        expect(page.moves, ['2 a→b', '2 b→c', '2 c→d']);
        await _alt(tester, LogicalKeyboardKey.arrowLeft);
        await tester.pumpAndSettle();
        _expectOn(tester, 2);
        expect(page.moves.last, '2 d→c');
      }, variant: _desktops);
    }

    testWidgets('right to left', (tester) async {
      final page = await _pump(
        tester,
        const _Page({...few, 'd': []}),
        direction: TextDirection.rtl,
      );
      await _tabTo(tester, 2);
      for (var i = 0; i < 3; i++) {
        await _alt(tester, LogicalKeyboardKey.arrowLeft);
        await tester.pumpAndSettle();
        _expectOn(tester, 2);
      }
      expect(page.moves, ['2 a→b', '2 b→c', '2 c→d']);
    }, variant: _desktops);

    testWidgets('though it landed at the end of a long column', (tester) async {
      final page = await _pump(tester, _Page(long));
      await _tabTo(tester, 2);
      await _altRight(tester);
      await tester.pumpAndSettle();
      _expectOn(tester, 2);
      final column = _scroll(tester, Axis.vertical, of: 'b');
      expect(column.pixels, column.maxScrollExtent);
      // It builds no more cards than it shows, again.
      expect(_card(100), findsNothing);

      await _altRight(tester);
      await tester.pumpAndSettle();
      _expectOn(tester, 2);
      expect(page.moves, ['2 a→b', '2 b→c']);
    }, variant: _desktops);

    testWidgets('though the keys came faster than the board', (tester) async {
      final page = await _pump(tester, _Page(long));
      await _tabTo(tester, 2);
      await _altRight(tester);
      // One frame: the card is in the other column, and not built yet.
      await tester.pump();
      expect(_card(2), findsNothing);
      await _altRight(tester);
      await tester.pumpAndSettle();
      expect(page.moves, ['2 a→b', '2 b→c']);
      _expectOn(tester, 2);
    }, variant: _desktops);

    testWidgets('though the page moves it once it is saved', (tester) async {
      for (final columns in [few, long]) {
        await tester.pumpWidget(const SizedBox());
        final page = await _pump(tester, _Page(columns, saves: _Saves.later));
        await _tabTo(tester, 2);
        await _altRight(tester);
        await tester.pumpAndSettle();
        _expectOn(tester, 2);
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
        expect(page.columns['b'], contains(2));
        _expectOn(tester, 2);
        await _altRight(tester);
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
        _expectOn(tester, 2);
        expect(page.moves, ['2 a→b', '2 b→c']);
      }
    }, variant: _desktops);

    testWidgets('though it is in no column for a moment', (tester) async {
      for (final columns in [few, long]) {
        await tester.pumpWidget(const SizedBox());
        final page = await _pump(
          tester,
          _Page(columns, saves: _Saves.inTwoSteps),
        );
        await _tabTo(tester, 2);
        await _altRight(tester);
        await tester.pumpAndSettle();
        expect(_card(2), findsNothing);
        expect(_focused(), isNull);
        // No other card moves instead.
        await _altRight(tester);
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
        _expectOn(tester, 2);
        await _altRight(tester);
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
        _expectOn(tester, 2);
        expect(page.moves, ['2 a→b', '2 b→c']);
      }
    }, variant: _desktops);

    testWidgets('though the page took it back', (tester) async {
      for (final columns in [few, long]) {
        await tester.pumpWidget(const SizedBox());
        final page = await _pump(
          tester,
          _Page(columns, saves: _Saves.andTakesBack),
        );
        await _tabTo(tester, 2);
        await _altRight(tester);
        await tester.pumpAndSettle();
        _expectOn(tester, 2);
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
        expect(page.columns['a'], contains(2));
        _expectOn(tester, 2);
        await _altRight(tester);
        await tester.pumpAndSettle();
        _expectOn(tester, 2);
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
        expect(page.moves, ['2 a→b', '2 a→b']);
      }
    }, variant: _desktops);

    testWidgets('though it came back to the end of its own column', (
      tester,
    ) async {
      final page = await _pump(
        tester,
        _Page({
          'a': [for (var i = 1; i < 60; i++) i],
          'b': const [],
        }, saves: _Saves.andPutsBack),
      );
      await _tabTo(tester, 2);
      for (final _ in ['once', 'and again']) {
        await _altRight(tester);
        await tester.pumpAndSettle();
        expect(_focused(), isNull);
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
        expect(page.columns['a']!.last, 2);
        _expectOn(tester, 2);
      }
      expect(page.moves, ['2 a→b', '2 a→b']);
    }, variant: _desktops);

    testWidgets('though the page took back several moves', (tester) async {
      for (final full in [false, true]) {
        // Where it was at first, and on the way.
        for (final to in ['a', 'c']) {
          await tester.pumpWidget(const SizedBox());
          final more = [
            if (full)
              for (var i = 100; i < 160; i++) i,
          ];
          final page = await _pump(
            tester,
            _Page({
              'a': [1, 2, 3, ...more],
              'b': const [],
              'c': [4, for (final i in more) i + 100],
              'd': const [],
              'e': const [],
            }),
          );
          await _tabTo(tester, 2);
          for (var i = 0; i < 4; i++) {
            await _altRight(tester);
            await tester.pumpAndSettle();
          }
          _expectOn(tester, 2);
          expect(page.moves.last, '2 d→e');
          expect(_scroll(tester, Axis.horizontal).pixels, greaterThan(300));

          page.put(2, to);
          await tester.pumpAndSettle();
          _expectOn(tester, 2);
        }
      }
    }, variant: _desktops);

    testWidgets('though the page put it in another column', (tester) async {
      for (final saves in [_Saves.elsewhere, _Saves.elsewhereInTwoSteps]) {
        await tester.pumpWidget(const SizedBox());
        final page = await _pump(
          tester,
          _Page({...long, 'd': const [], 'e': long['b']!}, saves: saves),
        );
        await _tabTo(tester, 2);
        await _altRight(tester);
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
        expect(page.columns['e'], contains(2));
        _expectOn(tester, 2);
        await _alt(tester, LogicalKeyboardKey.arrowLeft);
        await tester.pump(const Duration(seconds: 1));
        expect(page.moves, ['2 a→b', '2 e→d']);
      }
    }, variant: _desktops);

    testWidgets('moved from its menu too', (tester) async {
      final page = await _pump(tester, _Page(long));
      await _tabTo(tester, 2);
      // Its ⋯, the menu, and "Move to Column b".
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(page.moves, ['2 a→b']);
      _expectOn(tester, 2);
      await _altRight(tester);
      await tester.pumpAndSettle();
      _expectOn(tester, 2);
      expect(page.moves, ['2 a→b', '2 b→c']);
    }, variant: _desktops);

    testWidgets('though a dialog was open as it moved', (tester) async {
      for (final columns in [few, long]) {
        await tester.pumpWidget(const SizedBox());
        final page = await _pump(tester, _Page(columns, saves: _Saves.later));
        await _tabTo(tester, 1);
        await _tabTo(tester, 2);
        await _altRight(tester);
        showDialog<void>(
          context: page.context,
          builder: (_) => const Dialog(child: TextField(autofocus: true)),
        );
        await tester.pumpAndSettle();
        final inDialog = FocusManager.instance.primaryFocus;
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
        expect(page.columns['b'], contains(2));
        expect(FocusManager.instance.primaryFocus, inDialog);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.byType(Dialog), findsNothing);
        _expectOn(tester, 2);
      }
    }, variant: _desktops);
  });

  for (final kind in [PointerDeviceKind.mouse, PointerDeviceKind.touch]) {
    testWidgets('a move picked from its menu with a ${kind.name} scrolls '
        'nothing, and the keys are still the card\'s', (tester) async {
      for (final to in ['b', 'd']) {
        await tester.pumpWidget(const SizedBox());
        final page = await _pump(tester, _Page({...long, 'd': const []}));
        // Opened with the keys once before, which is not how it is now.
        await _tabTo(tester, 2);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();

        final pointer = await tester.createGesture(kind: kind);
        Future<void> press(Finder what) async {
          await pointer.down(tester.getCenter(what));
          await tester.pump();
          await pointer.up();
          await tester.pumpAndSettle();
        }

        await press(
          find.descendant(
            of: find.byKey(const ValueKey<Object>(2)),
            matching: find.byType(IconAction),
          ),
        );
        await press(find.text('Move to Column $to'));
        expect(page.moves, ['2 a→$to']);
        expect(_scroll(tester, Axis.horizontal).pixels, 0);
        expect(_scroll(tester, Axis.vertical, of: 'b').pixels, 0);
        await pointer.removePointer();

        await _alt(tester, LogicalKeyboardKey.arrowLeft);
        await tester.pumpAndSettle();
        expect(page.moves.last, to == 'b' ? '2 b→a' : '2 d→c');
        _expectOn(tester, 2);
      }
    }, variant: _desktops);
  }

  testWidgets('a press on ⋯ let go elsewhere is no move with the mouse', (
    tester,
  ) async {
    final page = await _pump(tester, _Page(long));
    await _tabTo(tester, 2);
    final mouse = await tester.startGesture(
      tester.getCenter(
        find.descendant(
          of: find.byKey(const ValueKey<Object>(2)),
          matching: find.byType(IconAction),
        ),
      ),
      kind: PointerDeviceKind.mouse,
    );
    await mouse.moveTo(const Offset(150, 500));
    await mouse.up();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(page.moves, ['2 a→b']);
    _expectOn(tester, 2);
  }, variant: _desktops);

  group('a card once moved with the keys scrolls nothing', () {
    // The card goes to the end of a long column, and to one out of sight.
    final columns = {
      'a': [1, 2, 3],
      'b': [4],
      'c': [for (var i = 100; i < 160; i++) i],
      'd': <int>[],
    };

    testWidgets('as the mouse drops it on another column', (tester) async {
      final page = await _pump(tester, _Page(columns));
      await _tabTo(tester, 2);
      await _altRight(tester);
      await tester.pumpAndSettle();
      final mouse = await tester.startGesture(
        tester.getCenter(_card(2)),
        kind: PointerDeviceKind.mouse,
      );
      await mouse.moveTo(const Offset(750, 300));
      await tester.pump();
      await mouse.up();
      await tester.pumpAndSettle();
      expect(page.moves, ['2 a→b', '2 b→c']);
      expect(_scroll(tester, Axis.vertical, of: 'c').pixels, 0);
    }, variant: _desktops);

    testWidgets('as the mouse drops it back on the first', (tester) async {
      final page = await _pump(
        tester,
        _Page({
          'a': [for (var i = 1; i < 60; i++) i],
          'b': const [],
        }),
      );
      await _tabTo(tester, 2);
      await _altRight(tester);
      await tester.pumpAndSettle();
      final mouse = await tester.startGesture(
        tester.getCenter(_card(2)),
        kind: PointerDeviceKind.mouse,
      );
      await mouse.moveTo(const Offset(150, 300));
      await tester.pump();
      await mouse.up();
      await tester.pumpAndSettle();
      expect(page.moves, ['2 a→b', '2 b→a']);
      expect(_scroll(tester, Axis.vertical, of: 'a').pixels, 0);
    }, variant: _desktops);

    testWidgets('as another person moves it on', (tester) async {
      final page = await _pump(tester, _Page(columns));
      await _tabTo(tester, 2);
      await _altRight(tester);
      await tester.pumpAndSettle();
      for (final to in ['c', 'd']) {
        page.put(2, to);
        await tester.pumpAndSettle();
        expect(_scroll(tester, Axis.vertical, of: 'c').pixels, 0);
        expect(_scroll(tester, Axis.horizontal).pixels, 0);
      }
    }, variant: _desktops);

    testWidgets('as another person moves it on, the keyboard having been '
        'elsewhere as it moved', (tester) async {
      final page = await _pump(
        tester,
        const _Page({...few, 'd': [], 'e': []}, saves: _Saves.later),
      );
      await _tabTo(tester, 2);
      await _altRight(tester);
      await _tabTo(tester, 4);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(page.columns['b'], contains(2));
      await _tabTo(tester, 2);
      page.put(2, 'e');
      await tester.pumpAndSettle();
      expect(_scroll(tester, Axis.horizontal).pixels, 0);
    }, variant: _desktops);

    testWidgets('as another person moves it on and back', (tester) async {
      final page = await _pump(
        tester,
        const _Page({...few, 'd': [], 'e': [], 'f': []}),
      );
      await _tabTo(tester, 2);
      for (var i = 0; i < 4; i++) {
        await _altRight(tester);
        await tester.pumpAndSettle();
      }
      expect(page.columns['e'], [2]);
      final board = _scroll(tester, Axis.horizontal);
      expect(board.pixels, greaterThan(300));
      board.jumpTo(0);
      await tester.pumpAndSettle();
      for (final to in ['f', 'e']) {
        page.put(2, to);
        await tester.pumpAndSettle();
        expect(_focused(), 2);
        expect(board.pixels, 0);
      }
    }, variant: _desktops);

    // Moves card 2 from a to b, the keyboard on the button above the board as
    // the page does it, and back on the card after.
    Future<_PageState> moveFromOffTheBoard(WidgetTester tester) async {
      final page = await _pump(
        tester,
        const _Page({
          'a': [2],
          'b': [],
          'c': [],
          'd': [],
          'e': [],
          'f': [],
        }, saves: _Saves.later),
      );
      await _tabTo(tester, 2);
      await _altRight(tester);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
      expect(_focused(), isNull);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(page.columns['b'], [2]);
      await _tabTo(tester, 2);
      return page;
    }

    testWidgets('as another person moves it on, the keyboard having been '
        'off the board as it moved', (tester) async {
      final page = await moveFromOffTheBoard(tester);
      page.put(2, 'e');
      await tester.pumpAndSettle();
      expect(_focused(), 2);
      expect(_scroll(tester, Axis.horizontal).pixels, 0);
    }, variant: _desktops);

    testWidgets('as the wheel leaves it, the keyboard having been off the '
        'board as it moved', (tester) async {
      final page = await moveFromOffTheBoard(tester);
      page.change(
        () => page.columns['b']!.addAll([for (var i = 100; i < 130; i++) i]),
      );
      await tester.pumpAndSettle();
      final wheel = TestPointer(1, PointerDeviceKind.mouse);
      await tester.sendEventToBinding(
        wheel.hover(tester.getCenter(_card(103))),
      );
      await tester.sendEventToBinding(wheel.scroll(const Offset(0, 900)));
      await tester.pumpAndSettle();
      expect(_card(2), findsNothing);
      expect(_scroll(tester, Axis.vertical, of: 'b').pixels, 900);
    }, variant: _desktops);

    testWidgets('as a refresh empties the columns, the keyboard having been '
        'off the board as it moved', (tester) async {
      final page = await moveFromOffTheBoard(tester);
      final board = _scroll(tester, Axis.horizontal)..jumpTo(800);
      await tester.pumpAndSettle();
      page.change(() => page.columns['b']!.clear());
      await tester.pump(const Duration(milliseconds: 300));
      page.change(() => page.columns['b']!.add(2));
      await tester.pumpAndSettle();
      expect(_focused(), 2);
      expect(board.pixels, 800);
    }, variant: _desktops);

    testWidgets('as a refresh empties the columns for a moment', (
      tester,
    ) async {
      final page = await _pump(
        tester,
        const _Page({...few, 'd': [], 'e': [], 'f': []}),
      );
      await _tabTo(tester, 2);
      for (var i = 0; i < 4; i++) {
        await _altRight(tester);
        await tester.pumpAndSettle();
      }
      _expectOn(tester, 2);
      final board = _scroll(tester, Axis.horizontal);
      expect(board.pixels, greaterThan(300));

      board.jumpTo(0);
      await tester.pumpAndSettle();
      for (final _ in ['once', 'and again']) {
        final there = {
          for (final MapEntry(key: id, value: cards) in page.columns.entries)
            id: [...cards],
        };
        page.change(() {
          for (final cards in page.columns.values) {
            cards.clear();
          }
        });
        await tester.pump(const Duration(milliseconds: 300));
        page.change(() => page.columns.addAll(there));
        await tester.pumpAndSettle();
        expect(page.columns['e'], [2]);
        expect(_focused(), 2);
        expect(board.pixels, 0);
      }
    }, variant: _desktops);
  });

  testWidgets('a card that moves leaves the keyboard where it went since', (
    tester,
  ) async {
    final page = await _pump(tester, const _Page(few, saves: _Saves.later));
    await _tabTo(tester, 2);
    await _altRight(tester);
    await _tabTo(tester, 4);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(page.columns['b'], contains(2));
    expect(_focused(), 4);
  }, variant: _desktops);

  group('another person\'s change', () {
    testWidgets('above the card leaves the keyboard on it, and its menu '
        'open', (tester) async {
      final page = await _pump(tester, const _Page(few));
      await _tabTo(tester, 2);
      page.change(() => page.columns['a']!.insert(0, 9));
      await tester.pumpAndSettle();
      _expectOn(tester, 2);

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('Move to Column b'), findsOneWidget);
      page.change(() => page.columns['a']!.remove(1));
      await tester.pumpAndSettle();
      expect(find.text('Move to Column b'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(page.moves, ['2 a→b']);
      _expectOn(tester, 2);
    }, variant: _desktops);

    testWidgets('to another column takes the keyboard along, and scrolls '
        'nothing', (tester) async {
      final page = await _pump(tester, _Page({...long, 'd': const []}));
      await _tabTo(tester, 2);
      page.put(2, 'd');
      await tester.pumpAndSettle();
      expect(_focused(), 2);
      expect(_scroll(tester, Axis.horizontal).pixels, 0);

      // To the end of the long column, where it is not built.
      page.put(2, 'b');
      await tester.pumpAndSettle();
      expect(_scroll(tester, Axis.vertical, of: 'b').pixels, 0);
      expect(_card(2), findsNothing);
      expect(_focused(), isNull);
      // The keys are still its own.
      await _altRight(tester);
      await tester.pumpAndSettle();
      expect(page.moves, ['2 b→c']);
      _expectOn(tester, 2);
    }, variant: _desktops);

    testWidgets('that takes the card away gives the keyboard to no other', (
      tester,
    ) async {
      final page = await _pump(tester, const _Page(few));
      await _tabTo(tester, 1);
      await _tabTo(tester, 2);
      page.change(() => page.columns['a']!.remove(2));
      await tester.pumpAndSettle();
      expect(_focused(), isNull);
      await _altRight(tester);
      await tester.pumpAndSettle();
      expect(page.moves, isEmpty);
      // Tab goes on from where it was.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      _expectOn(tester, 3);
    }, variant: _desktops);

    testWidgets('that adds a column leaves the others where they are', (
      tester,
    ) async {
      final page = await _pump(tester, _Page(long));
      final column = _scroll(tester, Axis.vertical, of: 'b')..jumpTo(500);
      await tester.pumpAndSettle();
      await _tabTo(tester, 2);
      page.change(() {
        final before = {...page.columns};
        page.columns
          ..clear()
          ..['new'] = [for (var i = 200; i < 240; i++) i]
          ..addAll(before);
      });
      await tester.pumpAndSettle();
      _expectOn(tester, 2);
      expect(_scroll(tester, Axis.vertical, of: 'b'), column);
      expect(column.pixels, 500);
      expect(_scroll(tester, Axis.vertical, of: 'new').pixels, 0);
    }, variant: _desktops);
  });

  group('once the card is gone from the board', () {
    // The key, with Shift or not, and how far it goes from the card's place.
    const keys = [
      (LogicalKeyboardKey.tab, false, 1),
      (LogicalKeyboardKey.tab, true, -1),
      (LogicalKeyboardKey.arrowDown, false, 1),
      (LogicalKeyboardKey.arrowUp, false, -1),
      (LogicalKeyboardKey.arrowLeft, false, 1),
      (LogicalKeyboardKey.arrowRight, false, 1),
    ];

    Future<void> press(
      WidgetTester tester,
      LogicalKeyboardKey key, {
      bool shift = false,
    }) async {
      if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(key);
      if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pumpAndSettle();
    }

    for (final (key, shift, by) in keys) {
      final name = '${shift ? 'Shift+' : ''}${key.keyLabel}';

      testWidgets('$name goes on from its place in a long column', (
        tester,
      ) async {
        final page = await _pump(
          tester,
          _Page({
            'a': [for (var i = 1; i < 60; i++) i],
            'b': [for (var i = 100; i < 160; i++) i],
            'c': const [],
          }),
        );
        // Both are scrolled, and the card is among those of the second.
        _scroll(tester, Axis.vertical, of: 'a').jumpTo(3000);
        final column = _scroll(tester, Axis.vertical, of: 'b')..jumpTo(1000);
        await tester.pumpAndSettle();
        await _tabTo(tester, 115);
        final before = column.pixels;
        page.change(() => page.columns['b']!.remove(115));
        await tester.pumpAndSettle();
        expect(_focused(), isNull);

        await press(tester, key, shift: shift);
        _expectOn(tester, 115 + by);
        expect(column.pixels, closeTo(before, 100));
        await _altRight(tester);
        expect(page.moves, ['${115 + by} b→c']);
      }, variant: _desktops);

      testWidgets('$name goes to the last one left when it was the last', (
        tester,
      ) async {
        final page = await _pump(tester, const _Page(few));
        await _tabTo(tester, 3);
        page.change(() => page.columns['a']!.remove(3));
        await tester.pumpAndSettle();
        await press(tester, key, shift: shift);
        _expectOn(tester, 2);
      }, variant: _desktops);

      testWidgets('$name goes to the nearest column that has one when it was '
          'the only one', (tester) async {
        final page = await _pump(
          tester,
          const _Page({
            'a': [1, 2, 3],
            'b': [],
            'c': [4],
            'd': [],
            'e': [5, 6],
          }),
        );
        await _tabTo(tester, 4);
        page.change(() => page.columns['c']!.remove(4));
        await tester.pumpAndSettle();
        await press(tester, key, shift: shift);
        _expectOn(tester, by > 0 ? 5 : 1);
      }, variant: _desktops);

      for (final (gone, take, card) in [
        (
          'left empty',
          (_PageState page) => page.columns['b']!.clear(),
          by > 0 ? 300 : 200,
        ),
        // The board starts over from its first column.
        ('gone too', (_PageState page) => page.columns.remove('b'), 200),
      ]) {
        testWidgets('$name goes to the first card of another column from far '
            'down one $gone', (tester) async {
          final page = await _pump(
            tester,
            _Page({
              'a': [for (var i = 200; i < 260; i++) i],
              'b': [for (var i = 100; i < 130; i++) i],
              'c': [for (var i = 300; i < 360; i++) i],
            }),
          );
          _scroll(tester, Axis.vertical, of: 'b').jumpTo(700);
          await tester.pumpAndSettle();
          Focus.of(tester.element(_card(113))).requestFocus();
          await tester.pumpAndSettle();
          expect(_focused(), 113);
          page.change(() => take(page));
          await tester.pumpAndSettle();
          await press(tester, key, shift: shift);
          _expectOn(tester, card);
          for (final id in ['a', 'c']) {
            expect(_scroll(tester, Axis.vertical, of: id).pixels, 0);
          }
        }, variant: _desktops);
      }
    }

    testWidgets('Tab goes to the first column from the last left empty, and '
        'out of a board left empty', (tester) async {
      final page = await _pump(tester, const _Page(few));
      await _tabTo(tester, 4);
      page.change(() => page.columns['b']!.clear());
      await tester.pumpAndSettle();
      await press(tester, LogicalKeyboardKey.tab);
      _expectOn(tester, 1);
      page.change(() => page.columns['a']!.clear());
      await tester.pumpAndSettle();
      await press(tester, LogicalKeyboardKey.tab);
      expect(Focus.of(tester.element(find.text('Elsewhere'))).hasFocus, isTrue);
    }, variant: _desktops);

    testWidgets('Tab goes to a card, though the board moves none from then '
        'on', (tester) async {
      final page = await _pump(tester, const _Page(few));
      await _tabTo(tester, 2);
      page.change(() {
        page.columns['a']!.remove(2);
        page.movable = false;
      });
      await tester.pumpAndSettle();
      await press(tester, LogicalKeyboardKey.tab);
      expect(_focused(), 1);
    }, variant: _desktops);

    testWidgets('Tab goes on from its place though it was scrolled out of '
        'sight', (tester) async {
      final page = await _pump(tester, _Page(long));
      await _tabTo(tester, 103);
      final column = _scroll(tester, Axis.vertical, of: 'b')..jumpTo(2500);
      await tester.pumpAndSettle();
      page.change(() => page.columns['b']!.remove(103));
      await tester.pumpAndSettle();
      expect(column.pixels, 2500);
      await press(tester, LogicalKeyboardKey.tab);
      _expectOn(tester, 104);
    }, variant: _desktops);

    testWidgets('Tab goes on from its place while its move is saved', (
      tester,
    ) async {
      final page = await _pump(tester, _Page(long, saves: _Saves.inTwoSteps));
      for (final card in [103, 104]) {
        await _tabTo(tester, card);
        await _altRight(tester);
        await tester.pumpAndSettle();
        expect(_card(card), findsNothing);
        await press(tester, LogicalKeyboardKey.tab);
        _expectOn(tester, card + 1);
        // It lands, and leaves the keyboard where it went.
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
        expect(page.columns['c'], contains(card));
        _expectOn(tester, card + 1);
        await press(tester, LogicalKeyboardKey.tab, shift: true);
      }
      expect(page.moves, ['103 b→c', '104 b→c']);
    }, variant: _desktops);
  });

  testWidgets('a card listed twice stays twice as others come and go', (
    tester,
  ) async {
    final page = await _pump(
      tester,
      const _Page({
        'a': [1, 2, 3, 2, 5],
      }),
    );
    for (final cards in [
      [0, 1, 2, 3, 2, 5],
      [0, 1, 3, 2, 9, 2, 5],
      // One of them goes as a card comes above, and is back at the top.
      [6, 0, 1, 3, 2, 5],
      [2, 6, 0, 1, 3, 2, 5],
      [6, 0, 1, 3, 2, 5],
    ]) {
      page.change(() => page.columns['a'] = cards);
      await tester.pump();
      final shown = tester
          .widgetList<Text>(find.textContaining('card '))
          .map((text) => text.data)
          .toList();
      expect(shown, [for (final card in cards) 'card $card']);
    }
  }, variant: _desktops);

  group('a card scrolled out of sight', () {
    Future<void> wheel(WidgetTester tester, Offset at, double by) async {
      await tester.sendEventToBinding(
        PointerScrollEvent(position: at, scrollDelta: Offset(0, by)),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('keeps the keyboard', (tester) async {
      final page = await _pump(
        tester,
        _Page({
          'a': [for (var i = 1; i < 60; i++) i],
          'b': const [],
        }),
      );
      const over = Offset(150, 300);
      await _tabTo(tester, 1);
      await _tabTo(tester, 2);
      await wheel(tester, over, 2000);
      expect(_card(2), findsNothing);
      expect(_scroll(tester, Axis.vertical, of: 'a').pixels, 2000);
      // It has it again as it comes back.
      await wheel(tester, over, -2000);
      _expectOn(tester, 2);

      await wheel(tester, over, 2000);
      await _altRight(tester);
      await tester.pumpAndSettle();
      expect(page.moves, ['2 a→b']);
      _expectOn(tester, 2);
    }, variant: _desktops);

    testWidgets('stays there as a screen reader moves another', (tester) async {
      final semantics = tester.ensureSemantics();
      final page = await _pump(
        tester,
        _Page({
          'a': [for (var i = 1; i < 60; i++) i],
          'b': const [],
        }),
      );
      await _tabTo(tester, 2);
      final column = _scroll(tester, Axis.vertical, of: 'a')..jumpTo(2000);
      await tester.pumpAndSettle();
      final other = tester
          .widgetList<Text>(find.textContaining('card '))
          .map((text) => text.data!)
          .elementAt(3);
      tester.semantics.customAction(
        find.semantics.byLabel(other),
        const CustomSemanticsAction(label: 'Move to Column b'),
      );
      await tester.pumpAndSettle();
      expect(page.moves, ['${other.split(' ').last} a→b']);
      expect(column.pixels, 2000);
      semantics.dispose();
    }, variant: _desktops);

    testWidgets('stays there, though the keys moved it', (tester) async {
      for (final saves in [_Saves.atOnce, _Saves.later]) {
        await tester.pumpWidget(const SizedBox());
        final page = await _pump(
          tester,
          _Page({
            'a': [for (var i = 1; i < 60; i++) i],
            'b': [for (var i = 100; i < 160; i++) i],
            'c': const [],
          }, saves: saves),
        );
        await _tabTo(tester, 2);
        await _altRight(tester);
        await tester.pumpAndSettle();
        if (saves == _Saves.later) {
          // While it is saved.
          await wheel(tester, const Offset(150, 300), 2000);
          expect(_scroll(tester, Axis.vertical, of: 'a').pixels, 2000);
          await tester.pump(const Duration(seconds: 1));
          await tester.pumpAndSettle();
        }
        _expectOn(tester, 2);

        const over = Offset(450, 300);
        final column = _scroll(tester, Axis.vertical, of: 'b');
        final there = column.pixels - 2000;
        await wheel(tester, over, -2000);
        expect(column.pixels, there);
        expect(_card(2), findsNothing);
        // As the page is refreshed, too.
        page.change(() {});
        await tester.pumpAndSettle();
        expect(column.pixels, there);

        await _altRight(tester);
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
        expect(page.moves, ['2 a→b', '2 b→c']);
        _expectOn(tester, 2);
      }
    }, variant: _desktops);
  });
}
