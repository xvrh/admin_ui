import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// A card dragged with a mouse: where it hangs from the pointer.

const _desktops = TargetPlatformVariant({
  TargetPlatform.macOS,
  TargetPlatform.windows,
});

/// A page that holds the cards of its columns, by number, and makes the
/// moves its board asks for.
class const _Page({
  required final Map<String, List<int>> columns,

  /// Whether a card is as wide as its column lets it, as most are, or only
  /// as its text.
  final bool filling = true,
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
    cardBuilder: (_, card) => Container(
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
    ),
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

/// Where [local], a place on the resting card [card], is on the copy under
/// the pointer.
Offset _onCopy(WidgetTester tester, int card, Offset local) =>
    tester.renderObject<RenderBox>(_card(card).last).localToGlobal(local);

void main() {
  group('a picked-up card', () {
    for (final direction in TextDirection.values) {
      testWidgets(
        'stays under the pointer where it was taken, '
        '${direction.name}',
        variant: _desktops,
        (tester) async {
          await _pump(
            tester,
            const _Page(
              columns: {
                'a': [1, 2],
                'b': [3],
              },
            ),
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
            final local = taken - rest.topLeft;
            expect(
              _onCopy(tester, 1, local),
              offsetMoreOrLessEquals(taken + const Offset(4, 0), epsilon: 0.01),
              reason: 'taken $inset from its middle',
            );
            await mouse.moveBy(const Offset(200, 90));
            await tester.pump();
            expect(
              _onCopy(tester, 1, local),
              offsetMoreOrLessEquals(
                taken + const Offset(204, 90),
                epsilon: 0.01,
              ),
            );
            await mouse.moveTo(taken);
            await mouse.up();
            await tester.pumpAndSettle();
          }
        },
      );

      testWidgets(
        'no wider than its text is picked up no wider, '
        '${direction.name}',
        variant: _desktops,
        (tester) async {
          await _pump(
            tester,
            const _Page(
              filling: false,
              columns: {
                'a': [1, 2],
                'b': [3],
              },
            ),
            direction: direction,
          );
          final rest = tester.getSize(_card(1));
          final mouse = await _pickUp(tester, 1);
          expect(tester.getSize(_card(1).last), rest);
          await mouse.up();
          await tester.pumpAndSettle();
        },
      );
    }

    testWidgets(
      'is dropped on the column under the pointer, not under the '
      'card',
      variant: _desktops,
      (tester) async {
        final page = await _pump(
          tester,
          const _Page(
            columns: {
              'a': [1, 2],
              'b': [3],
              'c': [],
            },
          ),
        );
        // Taken near its right end, and let go just inside the next column:
        // nearly all of the card is still over its own.
        final mouse = await _pickUp(tester, 1, inset: const Offset(125, 0));
        await mouse.moveTo(
          tester.getCenter(find.text('Column b')).translate(0, 90),
        );
        await mouse.moveTo(const Offset(320, 200));
        await tester.pump();
        await mouse.up();
        await tester.pumpAndSettle();
        expect(page.moves, ['1 a→b']);
        expect(page.opened, isEmpty);
      },
    );
  });
}
