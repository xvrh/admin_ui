import 'dart:async';

import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Ticking many rows at once: Shift from the last row ticked to another,
/// Ctrl or ⌘ and A, and Escape, in every view that ticks rows.

class const _Ticket(final int id, final String name, {final String day = ''});

List<_Ticket> _tickets(int from, int to) => [
  for (var i = from; i <= to; i++) _Ticket(i, 'Ticket $i'),
];

enum _View { table, sliver, cards }

/// Seven tickets, the ticks held here as an app would.
class const _Tickets(
  final _View view, {
  final List<_Ticket>? rows,
  final Set<int> ticked = const {},
  final bool selectable = true,
  final void Function(_Ticket row)? onOpen,
  final Widget Function(_Ticket row)? card,
  final String? Function(_Ticket row)? groupOf,
  final TableRowDetail? Function(_Ticket row)? rowDetail,
}) extends StatefulWidget {
  @override
  State<_Tickets> createState() => _TicketsState();
}

class _TicketsState extends State<_Tickets> {
  late List<_Ticket> rows = widget.rows ?? _tickets(1, 7);
  bool loading = false;
  late Set<_Ticket> ticked = {
    for (final row in rows)
      if (widget.ticked.contains(row.id)) row,
  };

  Set<int> get ids => {for (final row in ticked) row.id};

  void change(VoidCallback change) => setState(change);

  @override
  Widget build(BuildContext context) {
    final columns = [
      TableColumn<_Ticket>(label: 'Name', flex: 1, cell: (r) => Text(r.name)),
      TableColumn<_Ticket>(
        label: 'Id',
        fixed: 90,
        cell: (r) => Text('${r.id}'),
      ),
    ];
    final selected = widget.selectable ? ticked : null;
    final onChanged = widget.selectable
        ? (Set<_Ticket> rows) => setState(() => ticked = rows)
        : null;
    Object keyOf(_Ticket row) => row.id;
    return switch (widget.view) {
      .table => CollectionTable<_Ticket>(
        rows: rows,
        rowKey: keyOf,
        columns: columns,
        loading: loading,
        selected: selected,
        onSelectionChanged: onChanged,
        onRowTap: widget.onOpen,
        groupOf: widget.groupOf,
        rowDetail: widget.rowDetail,
        shrinkWrap: widget.rowDetail != null,
      ),
      .sliver => CustomScrollView(
        slivers: [
          SliverCollectionTable<_Ticket>(
            rows: rows,
            rowKey: keyOf,
            columns: columns,
            loading: loading,
            selected: selected,
            onSelectionChanged: onChanged,
            onRowTap: widget.onOpen,
            groupOf: widget.groupOf,
            rowDetail: widget.rowDetail,
          ),
        ],
      ),
      .cards => CollectionCards<_Ticket>(
        rows: rows,
        rowKey: keyOf,
        cardBuilder: (_, row) =>
            widget.card?.call(row) ??
            Padding(
              padding: const EdgeInsets.fromLTRB(56, 16, 16, 16),
              child: Text(row.name),
            ),
        loading: loading,
        selected: selected,
        onSelectionChanged: onChanged,
        onCardTap: widget.onOpen,
      ),
    };
  }
}

/// The keys the view under test left to the page.
final _left = <LogicalKeyboardKey>[];

Future<void> _pump(WidgetTester tester, Widget page) async {
  _left.clear();
  tester.view.physicalSize = const Size(1000, 700);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(defaultTokens),
      home: AdminScope(
        child: Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onKeyEvent: (_, event) {
            if (event is KeyDownEvent) _left.add(event.logicalKey);
            return KeyEventResult.ignored;
          },
          child: Material(child: page),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

_TicketsState _state(WidgetTester tester) =>
    tester.state<_TicketsState>(find.byType(_Tickets));

Set<int> _ids(WidgetTester tester) => _state(tester).ids;

/// The middle of the box that ticks ticket [id].
Offset _box(WidgetTester tester, int id) {
  final row = _state(tester).rows.indexWhere((r) => r.id == id) + 1;
  final cards = tester.widget<_Tickets>(find.byType(_Tickets)).view == .cards;
  return tester.getCenter(
    find.bySemanticsLabel(cards ? 'Select card $row' : 'Select row $row'),
  );
}

/// Clicks ticket [id]'s box with the mouse, holding the button for [hold].
Future<void> _click(
  WidgetTester tester,
  int id, {
  bool shift = false,
  Duration hold = const Duration(milliseconds: 40),
}) async {
  if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.addPointer(location: _box(tester, id));
  await tester.pump();
  await mouse.down(_box(tester, id));
  await tester.pump(hold);
  await mouse.up();
  await mouse.removePointer();
  await tester.pump(kDoubleTapTimeout);
  await tester.pumpAndSettle();
  if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
}

/// Presses [key], with Shift, or with the key of a shortcut: ⌘ or Ctrl.
Future<void> _key(
  WidgetTester tester,
  LogicalKeyboardKey key, {
  bool shift = false,
  bool command = false,
}) async {
  final held = shift
      ? LogicalKeyboardKey.shiftLeft
      : command
      ? defaultTargetPlatform == .macOS
            ? LogicalKeyboardKey.metaLeft
            : LogicalKeyboardKey.controlLeft
      : null;
  if (held != null) await tester.sendKeyDownEvent(held);
  await tester.sendKeyEvent(key);
  if (held != null) await tester.sendKeyUpEvent(held);
  await tester.pump();
}

/// What is highlighted of the page's text.
List<String> _highlighted(WidgetTester tester) => [
  for (final text in tester.renderObjectList<RenderParagraph>(
    find.byType(RichText),
  ))
    for (final part in text.selections)
      if (!part.isCollapsed) part.textInside(text.text.toPlainText()),
];

Finder get _ring => find.byWidgetPredicate((w) => w is FocusRing && w.focused);

void main() {
  const desktops = TargetPlatformVariant({
    TargetPlatform.macOS,
    TargetPlatform.windows,
  });

  for (final view in _View.values) {
    group('in ${view.name}', () {
      testWidgets('Shift ticks every row from the last one ticked', (
        tester,
      ) async {
        await _pump(tester, _Tickets(view));
        await _click(tester, 2);
        await _click(tester, 5, shift: true);
        expect(_ids(tester), {2, 3, 4, 5});

        // Up from there too, and one ticked by itself starts the next.
        await _click(tester, 7);
        await _click(tester, 6, shift: true);
        expect(_ids(tester), {2, 3, 4, 5, 6, 7});
      }, variant: desktops);

      testWidgets('Shift again moves the end of the run', (tester) async {
        await _pump(tester, _Tickets(view, ticked: const {6}));
        await _click(tester, 3);
        await _click(tester, 7, shift: true);
        expect(_ids(tester), {3, 4, 5, 6, 7});
        await _click(tester, 4, shift: true);
        expect(_ids(tester), {3, 4, 6}, reason: '6 was ticked before');
        await _click(tester, 1, shift: true);
        expect(_ids(tester), {1, 2, 3, 6});
        await _click(tester, 3, shift: true);
        expect(_ids(tester), {3, 6});
      });

      testWidgets('after a box is cleared, Shift clears', (tester) async {
        await _pump(tester, _Tickets(view, ticked: const {1, 2, 3, 5, 6}));
        await _click(tester, 2);
        await _click(tester, 5, shift: true);
        expect(_ids(tester), {1, 6});
        await _click(tester, 3, shift: true);
        expect(_ids(tester), {1, 5, 6});
      });

      testWidgets('Shift on the first box ticks it alone', (tester) async {
        await _pump(tester, _Tickets(view));
        await _click(tester, 4, shift: true);
        expect(_ids(tester), {4});
        await _click(tester, 6, shift: true);
        expect(_ids(tester), {4, 5, 6});
      });

      testWidgets('once the ticks were cleared elsewhere, Shift starts anew', (
        tester,
      ) async {
        await _pump(tester, _Tickets(view));
        await _click(tester, 2);
        _state(tester).change(() => _state(tester).ticked = {});
        await tester.pump();
        await _click(tester, 5, shift: true);
        expect(_ids(tester), {5});
      });

      testWidgets('the run follows its first row as the rows are sorted', (
        tester,
      ) async {
        await _pump(tester, _Tickets(view));
        await _click(tester, 2);
        final state = _state(tester);
        // New objects, as a reload brings: 7 down to 1.
        state.change(() => state.rows = _tickets(1, 7).reversed.toList());
        await tester.pumpAndSettle();
        await _click(tester, 5, shift: true);
        expect(_ids(tester), {2, 3, 4, 5});

        // It has left: 5 is turned by itself.
        state.change(() => state.rows = _tickets(3, 7));
        await tester.pumpAndSettle();
        await _click(tester, 5, shift: true);
        expect(_ids(tester), {2, 3, 4});
        await _click(tester, 7, shift: true);
        expect(_ids(tester), {2, 3, 4});
        await _click(tester, 4, shift: true);
        expect(_ids(tester), {2, 3}, reason: 'cleared from 5, as 5 was');
      });

      testWidgets('Shift and Space ticks as a click does', (tester) async {
        await _pump(tester, _Tickets(view));
        await _click(tester, 2);
        final steps = view == .cards
            // From one card to the next: its box, then the card.
            ? List.filled(4, LogicalKeyboardKey.tab)
            : List.filled(2, LogicalKeyboardKey.arrowDown);
        for (final step in steps) {
          await _key(tester, step);
        }
        await _key(tester, LogicalKeyboardKey.space, shift: true);
        expect(_ids(tester), {2, 3, 4});
      });

      testWidgets('Ctrl or ⌘ and A ticks the rows on show, Escape clears all', (
        tester,
      ) async {
        await _pump(tester, _Tickets(view));
        // One of another page.
        final state = _state(tester);
        state.change(() => state.ticked = {const _Ticket(90, 'Elsewhere')});
        await tester.pump();
        await _click(tester, 3);
        expect(_ids(tester), {90, 3});
        await _key(tester, LogicalKeyboardKey.keyA, command: true);
        expect(_ids(tester), {90, 1, 2, 3, 4, 5, 6, 7});
        expect(_highlighted(tester), isEmpty);
        // No toggle: again, they stay.
        await _key(tester, LogicalKeyboardKey.keyA, command: true);
        expect(_ids(tester), hasLength(8));

        await _key(tester, LogicalKeyboardKey.escape);
        expect(_ids(tester), isEmpty);
        expect(_left, isNot(contains(LogicalKeyboardKey.keyA)));
        expect(_left, isNot(contains(LogicalKeyboardKey.escape)));
        // With none ticked, Escape is the page's.
        await _key(tester, LogicalKeyboardKey.escape);
        expect(_left, contains(LogicalKeyboardKey.escape));
      }, variant: desktops);

      testWidgets('a slow click with Shift highlights no text', (tester) async {
        // Rows that do not open: the text of one that does is no text to
        // select.
        await _pump(tester, _Tickets(view));
        const slow = Duration(milliseconds: 300);
        await _click(tester, 1, hold: slow);
        await _click(tester, 6, hold: slow, shift: true);
        expect(_ids(tester), {1, 2, 3, 4, 5, 6});
        expect(_highlighted(tester), isEmpty);
      }, variant: desktops);

      testWidgets('without ticks, the keys are the page\'s', (tester) async {
        final opened = <int>[];
        await _pump(
          tester,
          _Tickets(view, selectable: false, onOpen: (r) => opened.add(r.id)),
        );
        await tester.tap(find.text('Ticket 2'), kind: .mouse);
        await tester.pump(kDoubleTapTimeout);
        await _key(tester, LogicalKeyboardKey.keyA, command: true);
        await _key(tester, LogicalKeyboardKey.escape);
        expect(opened, [2]);
        if (view != .cards) {
          expect(
            _left,
            containsAll([LogicalKeyboardKey.keyA, LogicalKeyboardKey.escape]),
          );
        }
      }, variant: desktops);
    });
  }

  for (final view in [_View.table, _View.sliver]) {
    group('in ${view.name}', () {
      testWidgets('Shift with ↑ and ↓ ticks row by row', (tester) async {
        await _pump(tester, _Tickets(view, onOpen: (_) {}));
        await _key(tester, LogicalKeyboardKey.tab);
        await _key(tester, LogicalKeyboardKey.arrowRight);
        await _key(tester, LogicalKeyboardKey.arrowDown);
        expect(_ids(tester), isEmpty);
        await _key(tester, LogicalKeyboardKey.arrowDown, shift: true);
        expect(_ids(tester), {2, 3});
        await _key(tester, LogicalKeyboardKey.arrowDown, shift: true);
        expect(_ids(tester), {2, 3, 4});
        await _key(tester, LogicalKeyboardKey.arrowUp, shift: true);
        expect(_ids(tester), {2, 3});
        await _key(tester, LogicalKeyboardKey.arrowUp, shift: true);
        await _key(tester, LogicalKeyboardKey.arrowUp, shift: true);
        expect(_ids(tester), {1, 2});
        // Not on to the header.
        await _key(tester, LogicalKeyboardKey.arrowUp, shift: true);
        expect(_ids(tester), {1, 2});
        expect(
          tester
              .getRect(_ring)
              .inflate(8)
              .contains(tester.getCenter(find.text('Ticket 1'))),
          true,
        );

        // Moved on, the keyboard starts another run from where it is.
        await _key(tester, LogicalKeyboardKey.arrowDown);
        await _key(tester, LogicalKeyboardKey.arrowDown);
        await _key(tester, LogicalKeyboardKey.arrowDown);
        await _key(tester, LogicalKeyboardKey.arrowDown, shift: true);
        expect(_ids(tester), {1, 2, 4, 5});
        // After Space cleared one, it clears.
        await _key(tester, LogicalKeyboardKey.space);
        await _key(tester, LogicalKeyboardKey.arrowUp, shift: true);
        expect(_ids(tester), {1, 2});
      });

      testWidgets('Shift with an arrow held down misses no row', (
        tester,
      ) async {
        await _pump(tester, _Tickets(view));
        await _key(tester, LogicalKeyboardKey.tab);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
        await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowDown);
        // Several in a frame that takes long to draw.
        for (var i = 0; i < 4; i++) {
          await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowDown);
        }
        await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowDown);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
        await tester.pump();
        expect(_ids(tester), {1, 2, 3, 4, 5, 6});
      });

      testWidgets('a run passes over groups and open details', (tester) async {
        await _pump(
          tester,
          _Tickets(
            view,
            rows: const [
              _Ticket(1, 'Ticket 1', day: 'Monday'),
              _Ticket(2, 'Ticket 2', day: 'Monday'),
              _Ticket(3, 'Ticket 3', day: 'Tuesday'),
              _Ticket(4, 'Ticket 4', day: 'Tuesday'),
            ],
            groupOf: (r) => r.day,
            rowDetail: (r) => r.id == 1 || r.id == 3
                ? TableRowDetail(
                    builder: (_, _) =>
                        SizedBox(height: 60, child: Text('More of ${r.id}')),
                  )
                : null,
          ),
        );
        await _click(tester, 1);
        await _click(tester, 4, shift: true);
        expect(_ids(tester), {1, 2, 3, 4});

        await _key(tester, LogicalKeyboardKey.escape);
        await _click(tester, 1);
        for (final ids in [
          {1, 2},
          {1, 2, 3},
          {1, 2, 3, 4},
        ]) {
          await _key(tester, LogicalKeyboardKey.arrowDown, shift: true);
          expect(_ids(tester), ids);
        }
      });

      testWidgets('rows about to be replaced are not ticked', (tester) async {
        await _pump(tester, _Tickets(view, ticked: const {1}));
        await _click(tester, 2);
        _state(tester).change(() => _state(tester).loading = true);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await _key(tester, LogicalKeyboardKey.keyA, command: true);
        await _key(tester, LogicalKeyboardKey.space, shift: true);
        await _key(tester, LogicalKeyboardKey.arrowDown, shift: true);
        expect(_ids(tester), {1, 2});
      });
    });
  }

  group('cards', () {
    testWidgets('a click on a box takes the keyboard there, without a mark', (
      tester,
    ) async {
      final opened = <int>[];
      await _pump(tester, _Tickets(.cards, onOpen: (r) => opened.add(r.id)));
      await _click(tester, 3);
      await _click(tester, 3);
      expect(_ids(tester), isEmpty);
      expect(_ring, findsNothing);
      // Nor is its box still up once the pointer has gone.
      final box = tester.widget<Opacity>(
        find
            .ancestor(
              of: find.bySemanticsLabel('Select card 3'),
              matching: find.byType(Opacity),
            )
            .first,
      );
      expect(box.opacity, 0);

      await _key(tester, LogicalKeyboardKey.space);
      expect(_ids(tester), {3});
      expect(_ring, findsOneWidget);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(opened, [3]);
    });

    testWidgets('a finger leaves the keyboard where it is', (tester) async {
      await _pump(
        tester,
        const Column(
          children: [
            TextField(),
            Expanded(child: _Tickets(.cards)),
          ],
        ),
      );
      await tester.showKeyboard(find.byType(TextField));
      await tester.tap(find.text('Ticket 2'));
      await tester.pump(kDoubleTapTimeout);
      expect(_ids(tester), {2});
      expect(tester.testTextInput.isVisible, true);
    });

    testWidgets('Space held down ticks once and opens nothing', (tester) async {
      final opened = <int>[];
      await _pump(tester, _Tickets(.cards, onOpen: (r) => opened.add(r.id)));
      await _key(tester, LogicalKeyboardKey.tab);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      for (var i = 0; i < 3; i++) {
        await tester.sendKeyRepeatEvent(LogicalKeyboardKey.space);
      }
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(_ids(tester), {1});
      expect(opened, isEmpty);
    });

    testWidgets('a control in a card keeps its keys', (tester) async {
      var pressed = 0;
      await _pump(
        tester,
        _Tickets(
          .cards,
          ticked: const {2},
          card: (row) => Padding(
            padding: const EdgeInsets.fromLTRB(56, 16, 16, 16),
            child: row.id == 1
                ? Column(
                    children: [
                      const TextField(key: Key('note')),
                      Button('Assign', onPressed: () => pressed++),
                    ],
                  )
                : Text(row.name),
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('note')), kind: .mouse);
      await tester.pump(kDoubleTapTimeout);
      await tester.enterText(find.byKey(const Key('note')), 'call back');
      // Left to the field, which types it.
      await _key(tester, LogicalKeyboardKey.space);
      expect(_left, [LogicalKeyboardKey.space]);
      await _key(tester, LogicalKeyboardKey.keyA, command: true);
      expect(_ids(tester), {2});
      expect(
        tester
            .state<EditableTextState>(find.byType(EditableText))
            .textEditingValue
            .selection
            .textInside('call back'),
        'call back',
      );

      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.space);
      expect(pressed, 1);
      expect(_ids(tester), {2});
    });
  });

  testWidgets('in a dialog, Escape clears the ticks, then closes it', (
    tester,
  ) async {
    await _pump(
      tester,
      Center(
        child: Builder(
          builder: (context) => Button(
            'Pick',
            onPressed: () => unawaited(
              showModal<void>(
                context,
                builder: (_) => const SizedBox(
                  width: 600,
                  height: 500,
                  child: _Tickets(.table),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Pick'));
    await tester.pumpAndSettle();
    await _click(tester, 2);
    await _key(tester, LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(_ids(tester), isEmpty);
    await _key(tester, LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(_Tickets), findsNothing);
  });

  testWidgets('a run stays on its page of a Collection', (tester) async {
    final all = _tickets(1, 12);
    final controller = CollectionController<_Ticket>(
      rowKey: (r) => r.id,
      initialQuery: const CollectionQuery(pageSize: 6),
      fetcher: (q) async => CollectionPage(
        items: all.skip(q.pageIndex * 6).take(6).toList(),
        total: all.length,
      ),
    );
    addTearDown(controller.dispose);
    await _pump(
      tester,
      Collection<_Ticket>(
        controller: controller,
        selectable: true,
        columns: [
          TableColumn(label: 'Name', flex: 1, cell: (r) => Text(r.name)),
        ],
      ),
    );
    Future<void> press(int row, {bool shift = false}) async {
      if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.tap(find.bySemanticsLabel('Select row $row'), kind: .mouse);
      if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
    }

    await press(2);
    await press(3, shift: true);
    controller.nextPage();
    await tester.pumpAndSettle();
    await press(2, shift: true);
    expect(controller.selectedKeys, {2, 3, 8});
    await press(4, shift: true);
    expect(controller.selectedKeys, {2, 3, 8, 9, 10});

    // A refresh in between, whose rows are new objects, changes nothing.
    await controller.refresh();
    await tester.pumpAndSettle();
    await press(6, shift: true);
    expect(controller.selectedKeys, {2, 3, 8, 9, 10, 11, 12});
  });
}
