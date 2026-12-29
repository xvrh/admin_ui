import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// A card dragged with a mouse: where it hangs from the pointer, what scrolls
// as it is held at an edge, and that the board is as it was once the drag is
// over, however it ends.

const _desktops = TargetPlatformVariant({
  TargetPlatform.macOS,
  TargetPlatform.windows,
});

/// A page that holds the cards of its columns, by number, and makes the
/// moves its board asks for.
class const _Page(
  final Map<String, List<int>> columns, {
  super.key,

  /// Whether a card is as wide as its column lets it, as most are, or only
  /// as its text.
  final bool filling = true,

  /// Whether a card takes what is dropped on it, a file or a label say.
  final bool takesDrops = false,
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
  final opened = <int>[];

  /// Another person's change.
  void change(VoidCallback change) => setState(change);

  void _move(int card, String from, String to) => setState(() {
    moves.add('$card $from→$to');
    columns[from]!.remove(card);
    columns[to]!.add(card);
  });

  @override
  Widget build(BuildContext context) => KanbanBoard<int>(
    padding: EdgeInsets.zero,
    itemKey: (card) => card,
    onMove: _move,
    onCardTap: opened.add,
    cardBuilder: (_, card) {
      final tile = Container(
        key: ValueKey('card $card'),
        height: 60,
        padding: KanbanBoard.cardPadding,
        decoration: BoxDecoration(border: Border.all()),
        child: widget.filling
            ? Align(
                alignment: AlignmentDirectional.centerStart,
                child: Text('card $card'),
              )
            : Text('card $card'),
      );
      return widget.takesDrops
          ? DragTarget<Object>(builder: (_, _, _) => tile)
          : tile;
    },
    columns: [
      for (final MapEntry(key: id, value: cards) in columns.entries)
        KanbanColumn(id: id, title: 'Column $id', items: cards),
    ],
  );
}

Future<_PageState> _pump(
  WidgetTester tester,
  _Page page, {
  Size size = const Size(1000, 600),
  TextDirection direction = TextDirection.ltr,
}) async {
  tester.view.physicalSize = size;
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

/// Takes hold of [card] with the mouse, [inset] from its middle, and moves
/// it far enough to pick it up.
Future<TestGesture> _pickUp(
  WidgetTester tester,
  int card, {
  Offset inset = Offset.zero,
}) async {
  final at = tester.getCenter(_card(card)) + inset;
  final mouse = await tester.startGesture(at, kind: PointerDeviceKind.mouse);
  await mouse.moveBy(const Offset(4, 0));
  await tester.pump();
  expect(_card(card), findsNWidgets(2), reason: 'card $card is picked up');
  return mouse;
}

/// The column [id]'s own box.
Finder _column(String id) => find
    .ancestor(
      of: find.text('Column $id'),
      matching: find.byType(AnimatedContainer),
    )
    .first;

/// The scroll along [axis] of the board, or of what is in [of].
ScrollPosition _scroll(WidgetTester tester, Axis axis, {Finder? of}) => tester
    .stateList<ScrollableState>(
      find.descendant(
        of: of ?? find.byType(KanbanBoard<int>),
        matching: find.byType(Scrollable),
      ),
    )
    .firstWhere((s) => axisDirectionToAxis(s.axisDirection) == axis)
    .position;

/// How much the highlight of the column [id] shows: 0 or 1.
double _highlight(WidgetTester tester, String id) {
  final box = tester.widget<AnimatedContainer>(_column(id));
  return (box.foregroundDecoration! as BoxDecoration).border!.top.color.a;
}

void main() {
  group('a picked-up card', () {
    for (final direction in TextDirection.values) {
      final name = direction.name;

      testWidgets('stays under the pointer where it was taken, $name', (
        tester,
      ) async {
        await _pump(
          tester,
          const _Page({
            'a': [1, 2],
            'b': [3],
          }),
          direction: direction,
        );
        final rest = tester.getRect(_card(1));
        for (final inset in const [
          Offset(110, 22),
          Offset(-120, 22),
          Offset.zero,
        ]) {
          final taken = rest.center + inset;
          final mouse = await _pickUp(tester, 1, inset: inset);

          // Where the point that was taken is on the copy.
          Offset held() => tester
              .renderObject<RenderBox>(_card(1).last)
              .localToGlobal(taken - rest.topLeft);
          Matcher near(Offset at) => offsetMoreOrLessEquals(at, epsilon: 0.01);
          expect(
            held(),
            near(taken + const Offset(4, 0)),
            reason: 'taken $inset from its middle',
          );
          await mouse.moveBy(const Offset(200, 90));
          await tester.pump();
          expect(held(), near(taken + const Offset(204, 90)));

          await mouse.moveTo(taken);
          await mouse.up();
          await tester.pumpAndSettle();
        }
      }, variant: _desktops);

      testWidgets('no wider than its text is picked up no wider, $name', (
        tester,
      ) async {
        await _pump(
          tester,
          const _Page({
            'a': [1, 2],
            'b': [3],
          }, filling: false),
          direction: direction,
        );
        final rest = tester.getSize(_card(1));
        final mouse = await _pickUp(tester, 1);
        expect(tester.getSize(_card(1).last), rest);
        await mouse.up();
        await tester.pumpAndSettle();
      }, variant: _desktops);
    }

    testWidgets('is dropped on the column under the pointer, not under it', (
      tester,
    ) async {
      final page = await _pump(
        tester,
        const _Page({
          'a': [1, 2],
          'b': [3],
          'c': [],
        }),
      );
      // Taken near its right end, and let go just inside the next column:
      // nearly all of the card is still over its own.
      final mouse = await _pickUp(tester, 1, inset: const Offset(125, 0));
      await mouse.moveTo(const Offset(320, 200));
      await tester.pump();
      expect(_highlight(tester, 'b'), 1);
      await mouse.up();
      await tester.pumpAndSettle();
      expect(page.moves, ['1 a→b']);
      expect(page.opened, isEmpty);
    }, variant: _desktops);
  });

  group('held at an edge', () {
    /// Eight columns of 300, twice as many as the board has room for, and
    /// more cards in each than it is high.
    final columns = {
      for (var c = 0; c < 8; c++)
        'c$c': [for (var i = 0; i < 20; i++) c * 100 + i],
    };

    /// Lets the pointer stay where it is for [frames] frames.
    Future<void> hold(WidgetTester tester, int frames) async {
      for (var i = 0; i < frames; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    for (final direction in TextDirection.values) {
      final rtl = direction == TextDirection.rtl;

      testWidgets('a card brings in the columns out of sight, and drops on '
          'the one now under it, ${direction.name}', (tester) async {
        final page = await _pump(tester, _Page(columns), direction: direction);
        final board = _scroll(tester, Axis.horizontal);
        final mouse = await _pickUp(tester, 0);
        await tester.pumpAndSettle();
        expect(board.pixels, 0);

        final end = Offset(rtl ? 12 : 988, 300);
        await mouse.moveTo(end);
        await tester.pumpAndSettle();
        expect(board.pixels, board.maxScrollExtent);
        expect(board.maxScrollExtent, greaterThan(1000));
        // The pointer has not moved since.
        expect(tester.getRect(_column('c7')).contains(end), isTrue);
        expect(_highlight(tester, 'c7'), 1);

        // And back, to the first columns.
        final start = Offset(rtl ? 988 : 12, 300);
        await mouse.moveTo(start);
        await tester.pumpAndSettle();
        expect(board.pixels, 0);
        expect(_highlight(tester, 'c7'), 0);

        await mouse.moveTo(end);
        await tester.pumpAndSettle();
        await mouse.up();
        await tester.pumpAndSettle();
        expect(page.moves, ['0 c0→c7']);
      }, variant: _desktops);
    }

    testWidgets('the board starts gently, goes faster nearer the edge and '
        'stops as the pointer leaves it', (tester) async {
      await _pump(tester, _Page(columns));
      final board = _scroll(tester, Axis.horizontal);
      final mouse = await _pickUp(tester, 0);
      Future<double> moved(int frames) async {
        final before = board.pixels;
        await hold(tester, frames);
        return board.pixels - before;
      }

      await mouse.moveTo(const Offset(998, 300));
      final first = await moved(6);
      await hold(tester, 30);
      final later = await moved(6);
      expect(first, greaterThan(0));
      expect(first, lessThan(later / 4));

      await mouse.moveTo(const Offset(965, 300));
      final further = await moved(6);
      expect(further, greaterThan(0));
      expect(further, lessThan(later / 2));

      // Away from the edge, and beside it but below the board.
      for (final away in const [Offset(900, 300), Offset(1200, 700)]) {
        await mouse.moveTo(const Offset(998, 300));
        expect(await moved(6), greaterThan(0));
        await mouse.moveTo(away);
        await tester.pump();
        expect(await moved(20), 0, reason: 'at $away');
      }
      await mouse.up();
      await tester.pumpAndSettle();
    }, variant: _desktops);

    for (final direction in TextDirection.values) {
      testWidgets('a card pushed far past a side goes on scrolling the board, '
          '${direction.name}', (tester) async {
        await _pump(tester, _Page(columns), direction: direction);
        final board = _scroll(tester, Axis.horizontal);
        final mouse = await _pickUp(tester, 0);
        final rtl = direction == TextDirection.rtl;
        for (final (x, end) in [
          (1500.0, rtl ? 0.0 : board.maxScrollExtent),
          (-500.0, rtl ? board.maxScrollExtent : 0.0),
          (1500.0, rtl ? 0.0 : board.maxScrollExtent),
        ]) {
          await mouse.moveTo(Offset(x, 300));
          await tester.pumpAndSettle();
          expect(board.pixels, end, reason: 'at $x');
        }
        await mouse.up();
        await tester.pumpAndSettle();
      }, variant: _desktops);
    }

    testWidgets('the board stops as the drag ends', (tester) async {
      await _pump(tester, _Page(columns));
      final board = _scroll(tester, Axis.horizontal);
      for (final escape in [true, false]) {
        final mouse = await _pickUp(tester, 0);
        await mouse.moveTo(const Offset(998, 300));
        await hold(tester, 10);
        if (escape) {
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        } else {
          await mouse.up();
        }
        await tester.pump();
        final at = board.pixels;
        expect(at, inExclusiveRange(0, board.maxScrollExtent));
        await hold(tester, 20);
        expect(board.pixels, at);
        if (escape) await mouse.up();
        board.jumpTo(0);
        await tester.pumpAndSettle();
      }
    }, variant: _desktops);

    testWidgets('a card scrolls the column under it, up and down, and no '
        'other', (tester) async {
      await _pump(tester, _Page(columns));
      ScrollPosition cards(String id) =>
          _scroll(tester, Axis.vertical, of: _column(id));
      final mouse = await _pickUp(tester, 2);
      await mouse.moveTo(const Offset(450, 590));
      await tester.pumpAndSettle();
      expect(cards('c1').pixels, cards('c1').maxScrollExtent);
      expect(cards('c1').maxScrollExtent, greaterThan(0));

      // Below the board it stays: no column is under the pointer.
      final top = tester.getRect(
        find.descendant(of: _column('c1'), matching: find.byType(Scrollable)),
      );
      cards('c1').jumpTo(300);
      await mouse.moveTo(const Offset(450, 700));
      await tester.pumpAndSettle();
      expect(cards('c1').pixels, 300);

      // Near the top of its cards, and past it, over its header.
      for (final up in [
        top.topCenter + const Offset(0, 6),
        tester.getCenter(find.text('Column c1')),
      ]) {
        cards('c1').jumpTo(300);
        await mouse.moveTo(up);
        await tester.pumpAndSettle();
        expect(cards('c1').pixels, 0, reason: 'at $up');
      }
      for (final other in ['c0', 'c2']) {
        expect(cards(other).pixels, 0, reason: other);
      }
      await mouse.up();
      await tester.pumpAndSettle();
    }, variant: _desktops);

    testWidgets('a card scrolls the column under it though the cards there '
        'take drops of their own, and then rests', (tester) async {
      await _pump(tester, _Page(columns, takesDrops: true));
      final cards = _scroll(tester, Axis.vertical, of: _column('c1'));
      final mouse = await _pickUp(tester, 2);
      await mouse.moveTo(const Offset(450, 590));
      // More than it takes to come to the end.
      await hold(tester, 200);
      expect(cards.pixels, cards.maxScrollExtent);
      expect(tester.binding.hasScheduledFrame, isFalse);
      await mouse.up();
      await tester.pumpAndSettle();
    }, variant: _desktops);

    testWidgets('a card picked up there scrolls nothing until it is moved '
        'toward it', (tester) async {
      await _pump(tester, _Page(columns));
      final column = _scroll(tester, Axis.vertical, of: _column('c0'));
      column.jumpTo(300);
      await tester.pump();
      final top = tester.getRect(
        find.descendant(of: _column('c0'), matching: find.byType(Scrollable)),
      );
      final mouse = await tester.startGesture(
        top.topCenter + const Offset(0, 30),
        kind: PointerDeviceKind.mouse,
      );
      await mouse.moveBy(const Offset(6, 3));
      await tester.pumpAndSettle();
      expect(find.text('Column c0'), findsOneWidget);
      expect(column.pixels, 300);
      await mouse.moveBy(const Offset(0, -12));
      await tester.pumpAndSettle();
      expect(column.pixels, 0);
      await mouse.up();
      await tester.pumpAndSettle();
    }, variant: _desktops);
  });

  group('with the pointer still, a card drops on the column now under it', () {
    const still = Offset(750, 300);

    testWidgets('after the wheel scrolled the board', (tester) async {
      final page = await _pump(
        tester,
        _Page({
          for (var c = 0; c < 8; c++) 'c$c': [c * 100],
        }),
      );
      final mouse = await _pickUp(tester, 0);
      await mouse.moveTo(still);
      await tester.pump();
      expect(_highlight(tester, 'c2'), 1);
      await tester.sendEventToBinding(
        const PointerScrollEvent(position: still, scrollDelta: Offset(936, 0)),
      );
      await tester.pumpAndSettle();
      expect(_highlight(tester, 'c2'), 0);
      expect(_highlight(tester, 'c5'), 1);
      await mouse.up();
      await tester.pumpAndSettle();
      expect(page.moves, ['0 c0→c5']);
    }, variant: _desktops);

    testWidgets('after a column came in front of it', (tester) async {
      final page = await _pump(
        tester,
        const _Page({
          'a': [1],
          'b': [2],
          'c': [3],
        }),
      );
      final mouse = await _pickUp(tester, 1);
      await mouse.moveTo(still);
      await tester.pump();
      expect(_highlight(tester, 'c'), 1);
      page.change(() {
        final before = {...page.columns};
        page.columns
          ..clear()
          ..['new'] = [4]
          ..addAll(before);
      });
      await tester.pumpAndSettle();
      expect(_highlight(tester, 'b'), 1);
      await mouse.up();
      await tester.pumpAndSettle();
      expect(page.moves, ['1 a→b']);
    }, variant: _desktops);
  });

  group('"Drop here" goes once the drag is over', () {
    final columns = {
      'a': [for (var i = 1; i <= 40; i++) i],
      'b': [100],
      'c': <int>[],
    };

    testWidgets('though a card came above the dragged one', (tester) async {
      final page = await _pump(tester, _Page(columns));
      final mouse = await _pickUp(tester, 1);
      expect(find.text('Drop here'), findsOneWidget);
      page.change(() => page.columns['a']!.insert(0, 0));
      await tester.pump();
      await mouse.moveTo(const Offset(450, 300));
      await tester.pump();
      await mouse.up();
      await tester.pumpAndSettle();
      expect(page.moves, ['1 a→b']);
      expect(find.text('Drop here'), findsNothing);
      expect(find.text('No items'), findsOneWidget);
    }, variant: _desktops);

    testWidgets('though its card scrolled out of its column', (tester) async {
      final page = await _pump(tester, _Page(columns));
      final mouse = await _pickUp(tester, 1);
      await tester.sendEventToBinding(
        PointerScrollEvent(
          position: tester.getCenter(_column('a')),
          scrollDelta: const Offset(0, 900),
        ),
      );
      await tester.pumpAndSettle();
      expect(_card(1), findsOneWidget, reason: 'the copy alone is left');
      await mouse.moveTo(const Offset(450, 300));
      await tester.pump();
      await mouse.up();
      await tester.pumpAndSettle();
      expect(page.moves, ['1 a→b']);
      expect(find.text('Drop here'), findsNothing);
    }, variant: _desktops);

    testWidgets('though the pointer was taken away', (tester) async {
      final page = await _pump(tester, _Page(columns));
      final mouse = await _pickUp(tester, 1);
      await mouse.moveTo(const Offset(450, 300));
      await tester.pump();
      await mouse.cancel();
      await tester.pumpAndSettle();
      expect(page.moves, isEmpty);
      expect(_card(1), findsOneWidget);
      expect(find.text('Drop here'), findsNothing);
    }, variant: _desktops);
  });

  testWidgets('the place a dragged card left stays dimmed as its column '
      'changes', (tester) async {
    final page = await _pump(
      tester,
      _Page({
        'a': [for (var i = 1; i <= 40; i++) i],
      }),
    );
    double opacity() => tester
        .widget<Opacity>(
          find.ancestor(of: _card(1).first, matching: find.byType(Opacity)),
        )
        .opacity;
    final mouse = await _pickUp(tester, 1);
    expect(opacity(), 0.35);
    page.change(() => page.columns['a']!.insert(0, 0));
    await tester.pump();
    expect(_card(1), findsNWidgets(2));
    expect(opacity(), 0.35);
    await mouse.up();
    await tester.pumpAndSettle();
    expect(
      find.ancestor(of: _card(1), matching: find.byType(Opacity)),
      findsNothing,
    );
  }, variant: _desktops);

  testWidgets('a card dragged as its board goes from the page goes with it', (
    tester,
  ) async {
    await _pump(
      tester,
      const _Page({
        'a': [1],
        'b': [],
      }),
    );
    final mouse = await _pickUp(tester, 1);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(irisTheme.tokens),
        home: const Scaffold(body: Text('elsewhere')),
      ),
    );
    await tester.pump();
    expect(_card(1), findsNothing);
    await mouse.moveBy(const Offset(50, 50));
    await mouse.up();
    await tester.pumpAndSettle();
  }, variant: _desktops);

  testWidgets('and so does one held over another board, which stays', (
    tester,
  ) async {
    const left = Expanded(
      key: ValueKey('left'),
      child: _Page({
        'a': [1],
      }),
    );
    const right = Expanded(
      key: ValueKey('right'),
      child: _Page({
        'b': [2],
      }),
    );
    Future<void> pump(List<Widget> boards) => tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(irisTheme.tokens),
        home: Scaffold(body: Row(children: boards)),
      ),
    );
    await pump(const [left, right]);
    final mouse = await _pickUp(tester, 1);
    await mouse.moveTo(tester.getCenter(_column('b')));
    await tester.pump();
    await pump(const [right]);
    await tester.pump();
    expect(_card(1), findsNothing);
    expect(_highlight(tester, 'b'), 0);
    await mouse.up();
    await tester.pumpAndSettle();
  }, variant: _desktops);

  group('Escape', () {
    testWidgets('puts a dragged card back, and the next drag moves it', (
      tester,
    ) async {
      final page = await _pump(
        tester,
        const _Page({
          'a': [1, 2],
          'b': [3],
          'c': [],
        }),
      );
      final rest = tester.getRect(_card(1));
      final mouse = await _pickUp(tester, 1);
      await mouse.moveTo(const Offset(450, 300));
      await tester.pump();
      expect(_highlight(tester, 'b'), 1);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(_card(1), findsOneWidget);
      expect(tester.getRect(_card(1)), rest);
      expect(find.text('Drop here'), findsNothing);
      expect(_highlight(tester, 'b'), 0);

      // The button is still down: moving on and letting go do nothing.
      await mouse.moveTo(const Offset(750, 300));
      await tester.pump();
      expect(_card(1), findsOneWidget);
      expect(_highlight(tester, 'c'), 0);
      await mouse.up();
      await tester.pumpAndSettle();
      expect(page.moves, isEmpty);
      expect(page.opened, isEmpty);

      final again = await _pickUp(tester, 1);
      await again.moveTo(const Offset(750, 300));
      await tester.pump();
      await again.up();
      await tester.pumpAndSettle();
      expect(page.moves, ['1 a→c']);
    }, variant: _desktops);

    testWidgets('closes the dialog around a board once no card is dragged', (
      tester,
    ) async {
      await _pump(tester, const _Page({}));
      showDialog<void>(
        context: tester.element(find.byType(_Page)),
        builder: (_) => const Dialog(
          child: _Page({
            'a': [1, 2],
            'b': [3],
          }, key: ValueKey('board')),
        ),
      );
      await tester.pumpAndSettle();
      final board = find.byKey(const ValueKey('board'));
      final mouse = await _pickUp(tester, 1);

      // Held down, too, it only puts the card back.
      await tester.sendKeyDownEvent(LogicalKeyboardKey.escape);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.escape);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.escape);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(_card(1), findsOneWidget);
      expect(board, findsOneWidget);
      await mouse.up();
      await tester.pumpAndSettle();
      expect(board, findsOneWidget);
      expect(tester.state<_PageState>(board).moves, isEmpty);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(board, findsNothing);
    }, variant: _desktops);
  });
}
