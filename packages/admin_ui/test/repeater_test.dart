import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(body: Center(child: child)),
);

/// A keyboard and a mouse.
const _desktop = TargetPlatformVariant({
  TargetPlatform.macOS,
  TargetPlatform.windows,
});

/// A page that holds a list of questions, each with a text field of its own.
class const _Questions(
  final List<String> questions, {
  final bool keyed = true,
  final bool reorders = true,

  /// What the page does as a row is removed, beside removing it.
  final VoidCallback? onRemoved,
}) extends StatefulWidget {
  @override
  State<_Questions> createState() => _QuestionsState();
}

class _QuestionsState extends State<_Questions> {
  late final questions = [...widget.questions];
  bool enabled = true;
  bool readOnly = false;

  void change(VoidCallback change) => setState(change);

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    child: Column(
      children: [
        const InputField(label: 'Title'),
        FieldStateScope(
          enabled: enabled,
          readOnly: readOnly,
          child: Repeater(
            itemCount: questions.length,
            keyForItem: widget.keyed ? (i) => ValueKey(questions[i]) : null,
            itemBuilder: (_, i) => InputField(label: questions[i]),
            onReorder: widget.reorders
                ? (from, to) => setState(
                    () => questions.insert(to, questions.removeAt(from)),
                  )
                : null,
            onRemove: (i) {
              setState(() => questions.removeAt(i));
              widget.onRemoved?.call();
            },
            removeLabel: (i) => 'Remove ${questions[i]}',
            onAdd: () => setState(
              () => questions.add('Question ${questions.length + 1}'),
            ),
          ),
        ),
      ],
    ),
  );
}

Future<_QuestionsState> _pump(WidgetTester tester, _Questions page) async {
  tester.view
    ..physicalSize = const Size(900, 900)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(defaultTokens),
      home: Scaffold(body: page),
    ),
  );
  await tester.pumpAndSettle();
  return tester.state<_QuestionsState>(find.byType(_Questions));
}

Finder _field(String label) => find.descendant(
  of: find.byWidgetPredicate((w) => w is InputField && w.label == label),
  matching: find.byType(EditableText),
);

Finder _remove(String question) => find.byWidgetPredicate(
  (w) => w is IconAction && w.label == 'Remove $question',
);

/// Whether the keyboard is in or on what [finder] finds.
bool _hasKeyboard(WidgetTester tester, Finder finder) {
  final focused = FocusManager.instance.primaryFocus!.context!;
  return find
      .descendant(
        of: finder,
        matching: find.byElementPredicate((e) => e == focused),
        matchRoot: true,
      )
      .evaluate()
      .isNotEmpty;
}

/// Goes with Tab to [target].
Future<void> _tabTo(WidgetTester tester, Finder target) async {
  for (var i = 0; i < 30 && !_hasKeyboard(tester, target); i++) {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
  }
  expect(_hasKeyboard(tester, target), isTrue);
}

/// Holds [key] down for a while.
Future<void> _hold(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyDownEvent(key);
  await tester.pumpAndSettle();
  for (var i = 0; i < 3; i++) {
    await tester.sendKeyRepeatEvent(key);
    await tester.pumpAndSettle();
  }
  await tester.sendKeyUpEvent(key);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('renders one row per item', (tester) async {
    await tester.pumpWidget(
      _host(Repeater(itemCount: 3, itemBuilder: (_, i) => Text('row-$i'))),
    );

    expect(find.text('row-0'), findsOneWidget);
    expect(find.text('row-1'), findsOneWidget);
    expect(find.text('row-2'), findsOneWidget);
  });

  testWidgets('empty shows the default placeholder; add CTA still shows', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        Repeater(
          itemCount: 0,
          itemBuilder: (_, i) => Text('row-$i'),
          onAdd: () {},
        ),
      ),
    );

    expect(find.text('No items yet.'), findsOneWidget);
    expect(find.text('Add item'), findsOneWidget);
  });

  testWidgets('add fires its callback', (tester) async {
    var added = 0;
    await tester.pumpWidget(
      _host(
        Repeater(
          itemCount: 1,
          itemBuilder: (_, i) => Text('row-$i'),
          onAdd: () => added++,
          addLabel: 'Add link',
        ),
      ),
    );

    await tester.tap(find.text('Add link'));
    expect(added, 1);
  });

  testWidgets('remove fires with the row index', (tester) async {
    int? removed;
    await tester.pumpWidget(
      _host(
        Repeater(
          itemCount: 3,
          itemBuilder: (_, i) => Text('row-$i'),
          onRemove: (i) => removed = i,
        ),
      ),
    );

    // Each remove says which row it removes.
    await tester.tap(find.bySemanticsLabel('Remove item 2'));
    expect(removed, 1);
  });

  testWidgets('removeLabel names each row\'s remove', (tester) async {
    await tester.pumpWidget(
      _host(
        Repeater(
          itemCount: 2,
          itemBuilder: (_, i) => Text('row-$i'),
          onRemove: (_) {},
          removeLabel: (i) => 'Remove question ${i + 1}',
        ),
      ),
    );
    expect(find.bySemanticsLabel('Remove question 1'), findsOneWidget);
    expect(find.bySemanticsLabel('Remove question 2'), findsOneWidget);
  });

  testWidgets('reorderable mounts drag handles; non-reorderable does not', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        Repeater(
          itemCount: 2,
          itemBuilder: (_, i) => Text('row-$i'),
          onReorder: (_, _) {},
        ),
      ),
    );
    expect(find.byIcon(Icons.drag_indicator_rounded), findsNWidgets(2));

    await tester.pumpWidget(
      _host(Repeater(itemCount: 2, itemBuilder: (_, i) => Text('row-$i'))),
    );
    expect(find.byIcon(Icons.drag_indicator_rounded), findsNothing);
  });

  testWidgets('a second row leaves the first one what its field holds, and the '
      'keyboard', (tester) async {
    final page = await _pump(tester, const _Questions(['Sizes']));
    final field = _field('Sizes');
    await tester.enterText(field, 'Which sizes?');
    final controller = tester.widget<EditableText>(field).controller
      ..selection = const TextSelection(baseOffset: 6, extentOffset: 11);
    await tester.pump();
    expect(find.byType(ReorderableDragStartListener), findsNothing);

    void expectKept() {
      final now = tester.widget<EditableText>(field);
      expect(now.controller, same(controller));
      expect(now.controller.text, 'Which sizes?');
      expect(now.controller.selection.start, 6);
      expect(now.controller.selection.end, 11);
      expect(_hasKeyboard(tester, field), isTrue);
    }

    page.change(() => page.questions.add('Prices'));
    await tester.pumpAndSettle();
    expect(find.byType(ReorderableDragStartListener), findsNWidgets(2));
    expectKept();

    page.change(() => page.questions.remove('Prices'));
    await tester.pumpAndSettle();
    expect(find.byType(ReorderableDragStartListener), findsNothing);
    expectKept();
  }, variant: _desktop);

  testWidgets('a list disabled while it is saved keeps what its fields hold', (
    tester,
  ) async {
    final page = await _pump(tester, const _Questions(['Sizes', 'Prices']));
    final field = _field('Prices');
    await tester.enterText(field, 'Which prices?');
    final controller = tester.widget<EditableText>(field).controller;

    page.change(() => page.enabled = false);
    await tester.pumpAndSettle();
    expect(find.byType(ReorderableDragStartListener), findsNothing);
    page.change(() => page.enabled = true);
    await tester.pumpAndSettle();
    expect(find.byType(ReorderableDragStartListener), findsNWidgets(2));
    expect(tester.widget<EditableText>(field).controller, same(controller));
    expect(controller.text, 'Which prices?');
  }, variant: _desktop);

  for (final (what, change) in <(String, void Function(_QuestionsState))>[
    ('is disabled', (page) => page.enabled = false),
    ('turns read-only', (page) => page.readOnly = true),
    ('is left with that row', (page) => page.questions.length = 1),
    ('is left with another', (page) => page.questions.removeRange(0, 2)),
    ('gains a row', (page) => page.questions.add('D')),
  ]) {
    for (final dropped in [false, true]) {
      final when = dropped ? 'as a row is dropped' : 'while a row is dragged';
      testWidgets('a list that $what $when keeps its rows and what they hold', (
        tester,
      ) async {
        final page = await _pump(tester, const _Questions(['A', 'B', 'C']));
        for (final name in ['A', 'B', 'C']) {
          await tester.enterText(_field(name), 'About $name');
        }
        final handle = tester.getCenter(
          find.byType(ReorderableDragStartListener).first,
        );
        final drag = await tester.startGesture(
          handle,
          kind: PointerDeviceKind.mouse,
        );
        for (var i = 0; i < 10; i++) {
          await drag.moveBy(const Offset(0, 9));
          await tester.pump(const Duration(milliseconds: 16));
        }
        if (dropped) {
          await drag.up();
          await tester.pump(const Duration(milliseconds: 50));
        }
        page.change(() => change(page));
        final left = [...page.questions];
        await tester.pump();
        expect(tester.takeException(), isNull);
        if (!dropped) await drag.up();
        await tester.pumpAndSettle();
        expect(page.questions, left, reason: 'the drag moved nothing');
        for (final name in left.where((name) => name != 'D')) {
          final text = tester.widget<EditableText>(_field(name)).controller;
          expect(text.text, 'About $name');
        }
      }, variant: _desktop);
    }
  }

  testWidgets('the key given to a row is on one widget, whatever the list', (
    tester,
  ) async {
    final a = find.byKey(const ValueKey('A'));
    for (final reorders in [true, false]) {
      final page = await _pump(
        tester,
        _Questions(const ['A', 'B'], reorders: reorders),
      );
      expect(a, findsOneWidget);
      page.change(() => page.enabled = false);
      await tester.pumpAndSettle();
      expect(a, findsOneWidget);
      page.change(() {
        page.enabled = true;
        page.questions.remove('B');
      });
      await tester.pumpAndSettle();
      expect(a, findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }
  }, variant: _desktop);

  testWidgets('one row, and rows that cannot be edited, take the room they do '
      'in a list that does not reorder', (tester) async {
    Future<Map<String, double>> heights({required bool reorders}) async {
      final page = await _pump(
        tester,
        _Questions(const ['A', 'B'], reorders: reorders),
      );
      double height() => tester.getSize(find.byType(Repeater)).height;
      final heights = {'two': height()};
      page.change(() => page.readOnly = true);
      await tester.pumpAndSettle();
      heights['read-only'] = height();
      page.change(() {
        page.readOnly = false;
        page.questions.remove('B');
      });
      await tester.pumpAndSettle();
      heights['one'] = height();
      await tester.pumpWidget(const SizedBox());
      return heights;
    }

    final plain = await heights(reorders: false);
    expect(await heights(reorders: true), {
      ...plain,
      // The last row keeps its gap where rows can be dragged under it.
      'two': plain['two']! + AdminSpacing.md,
    });
  }, variant: _desktop);

  for (final (how, keyed) in [
    ('that reorders', true),
    ('that gives its rows no keys', false),
  ]) {
    for (final key in [LogicalKeyboardKey.enter, LogicalKeyboardKey.space]) {
      testWidgets('a row removed with ${key.debugName} hands the keyboard to '
          'the next one, then the last one, then the add button, in a list '
          '$how', (tester) async {
        final page = await _pump(
          tester,
          _Questions(const ['A', 'B', 'C'], keyed: keyed),
        );
        // The control used before the list, where Flutter would go back to.
        await tester.tap(_field('Title'), kind: PointerDeviceKind.mouse);
        await _tabTo(tester, _remove('B'));
        await _hold(tester, key);
        expect(page.questions, ['A', 'C']);
        expect(_hasKeyboard(tester, _remove('C')), isTrue);

        await _hold(tester, key);
        expect(page.questions, ['A']);
        expect(_hasKeyboard(tester, _remove('A')), isTrue);

        await _hold(tester, key);
        expect(page.questions, isEmpty);
        expect(_hasKeyboard(tester, find.byType(AddRowButton)), isTrue);
      }, variant: _desktop);
    }
  }

  for (final key in [LogicalKeyboardKey.enter, LogicalKeyboardKey.space]) {
    testWidgets('in a list that does not reorder, only the last row hands the '
        'keyboard on, removed with ${key.debugName}', (tester) async {
      final page = await _pump(
        tester,
        const _Questions(['A', 'B', 'C'], reorders: false),
      );
      await tester.tap(_field('Title'), kind: PointerDeviceKind.mouse);
      await _tabTo(tester, _remove('C'));
      await _hold(tester, key);
      expect(page.questions, ['A', 'B']);
      expect(_hasKeyboard(tester, _remove('B')), isTrue);

      // The control used before the list, as Flutter has it.
      await tester.tap(_field('Title'), kind: PointerDeviceKind.mouse);
      await _tabTo(tester, _remove('A'));
      await _hold(tester, key);
      expect(page.questions, ['B']);
      expect(_hasKeyboard(tester, _field('Title')), isTrue);

      await _tabTo(tester, _remove('B'));
      await _hold(tester, key);
      expect(page.questions, isEmpty);
      expect(_hasKeyboard(tester, _field('Title')), isTrue);
    }, variant: _desktop);
  }

  for (final (gone, left, next, before) in [
    ('A', ['B', 'C'], 'B', 'Title'),
    ('B', ['A', 'C'], 'C', 'A'),
    ('C', ['A', 'B'], 'B', 'A'),
  ]) {
    testWidgets('row $gone, which the page removes while one is typing in it, '
        'leaves the keyboard where it was, and what is typed next changes '
        'nothing', (tester) async {
      final page = await _pump(tester, const _Questions(['A', 'B', 'C']));
      // The keyboard was on a remove button before, where Flutter would go
      // back to.
      await _tabTo(tester, _remove(gone == 'C' ? 'A' : 'C'));
      await tester.tap(_field(gone), kind: PointerDeviceKind.mouse);
      await tester.pump();
      page.change(() => page.questions.remove(gone));
      await tester.pumpAndSettle();
      for (final key in [
        LogicalKeyboardKey.keyA,
        LogicalKeyboardKey.space,
        LogicalKeyboardKey.enter,
        LogicalKeyboardKey.backspace,
      ]) {
        await _hold(tester, key);
      }
      expect(page.questions, left);
      expect(tester.testTextInput.hasAnyClients, isFalse);

      final here = FocusManager.instance.primaryFocus!;
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(_hasKeyboard(tester, _remove(next)), isTrue);

      here.requestFocus();
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shift);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shift);
      await tester.pump();
      expect(_hasKeyboard(tester, _field(before)), isTrue);
    }, variant: _desktop);
  }

  testWidgets('the only row, which the page removes while one is typing in it, '
      'leaves the keyboard before the add button, and adds no row', (
    tester,
  ) async {
    final page = await _pump(tester, const _Questions(['A']));
    await tester.tap(_field('A'), kind: PointerDeviceKind.mouse);
    await tester.pump();
    page.change(page.questions.clear);
    await tester.pumpAndSettle();
    await _hold(tester, LogicalKeyboardKey.space);
    await _hold(tester, LogicalKeyboardKey.enter);
    expect(page.questions, isEmpty);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(_hasKeyboard(tester, find.byType(AddRowButton)), isTrue);
  }, variant: _desktop);

  testWidgets('a row removed takes no keyboard from another control', (
    tester,
  ) async {
    final page = await _pump(tester, const _Questions(['A', 'B']));
    await tester.tap(_field('B'), kind: PointerDeviceKind.mouse);
    await tester.pump();
    page.change(() => page.questions.remove('A'));
    await tester.pumpAndSettle();
    expect(_hasKeyboard(tester, _field('B')), isTrue);
  }, variant: _desktop);

  testWidgets('what the page gives the keyboard to as a row goes keeps it', (
    tester,
  ) async {
    final page = await _pump(
      tester,
      _Questions(
        const ['A', 'B'],
        onRemoved: () => WidgetsBinding.instance.addPostFrameCallback(
          (_) => tester
              .widget<EditableText>(_field('Title'))
              .focusNode
              .requestFocus(),
        ),
      ),
    );
    await _tabTo(tester, _remove('A'));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(page.questions, ['B']);
    expect(_hasKeyboard(tester, _field('Title')), isTrue);
  }, variant: _desktop);

  testWidgets('a list that goes as a whole leaves the keyboard to the page', (
    tester,
  ) async {
    final list = ValueNotifier(true);
    addTearDown(list.dispose);
    final title = FocusNode();
    addTearDown(title.dispose);
    await tester.pumpWidget(
      _host(
        ValueListenableBuilder(
          valueListenable: list,
          builder: (_, shown, _) => Column(
            children: [
              TextField(focusNode: title),
              if (shown)
                Repeater(
                  itemCount: 1,
                  itemBuilder: (_, _) => const Text('row'),
                  onRemove: (_) {},
                ),
            ],
          ),
        ),
      ),
    );
    title.requestFocus();
    await tester.pump();
    await _tabTo(tester, find.byType(IconAction));
    list.value = false;
    await tester.pumpAndSettle();
    expect(title.hasPrimaryFocus, isTrue);
  }, variant: _desktop);

  testWidgets('Page Down from a row scrolls the page, whatever the lists it is '
      'in', (tester) async {
    tester.view
      ..physicalSize = const Size(900, 700)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    Widget list(String name, int count, [Widget? inside]) => Repeater(
      itemCount: count,
      onReorder: (_, _) {},
      onRemove: (_) {},
      removeLabel: (i) => 'Remove $name $i',
      itemBuilder: (_, i) => i == 0 && inside != null ? inside : Text(name),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(defaultTokens),
        home: AdminScope(
          child: Scaffold(
            body: SingleChildScrollView(
              controller: scroll,
              child: Column(
                children: [
                  list('one', 1),
                  list('outer', 2, list('inner', 2)),
                  const SizedBox(height: 3000),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    for (final row in ['one 0', 'outer 0', 'inner 0']) {
      await _tabTo(tester, _remove(row));
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await tester.pumpAndSettle();
      expect(scroll.offset, greaterThan(300), reason: row);
      scroll.jumpTo(0);
      await tester.pump();
    }
  }, variant: _desktop);

  for (final keyed in [true, false]) {
    final which = keyed ? 'that show their number' : 'with no key';
    testWidgets('rows $which can be dragged with the text of the page '
        'selected', (tester) async {
      final rows = ['A', 'B', 'C'];
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(defaultTokens),
          home: AdminScope(
            child: Scaffold(
              body: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Questions'),
                  StatefulBuilder(
                    builder: (context, setState) => Repeater(
                      itemCount: rows.length,
                      keyForItem: keyed ? (i) => ValueKey(rows[i]) : null,
                      itemBuilder: (_, i) => Column(
                        children: [
                          if (keyed) Text('Question ${i + 1}'),
                          Text('What about ${rows[i]}?'),
                        ],
                      ),
                      onReorder: (from, to) =>
                          setState(() => rows.insert(to, rows.removeAt(from))),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      final modifier = defaultTargetPlatform == TargetPlatform.macOS
          ? LogicalKeyboardKey.metaLeft
          : LogicalKeyboardKey.controlLeft;
      Future<void> selectAll() async {
        await tester.tap(find.text('Questions'), kind: PointerDeviceKind.mouse);
        await tester.pump(kDoubleTapTimeout);
        await tester.sendKeyDownEvent(modifier);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
        await tester.sendKeyUpEvent(modifier);
        await tester.pumpAndSettle();
      }

      for (final order in ['BAC', 'ABC', 'BAC']) {
        await selectAll();
        final handles = find.byType(ReorderableDragStartListener);
        final from = tester.getCenter(handles.first);
        final to = tester.getCenter(handles.at(1));
        final drag = await tester.startGesture(
          from,
          kind: PointerDeviceKind.mouse,
        );
        for (var i = 0; i < 10; i++) {
          await drag.moveBy((to - from) * 0.11);
          await tester.pump(const Duration(milliseconds: 16));
        }
        await tester.pumpAndSettle();
        await drag.up();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(rows.join(), order);
      }
      await selectAll();
      expect(tester.takeException(), isNull);
    }, variant: _desktop);
  }

  testWidgets('Page Down scrolls what is in a row, and is the app\'s to turn '
      'off', (tester) async {
    tester.view
      ..physicalSize = const Size(900, 700)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final page = ScrollController();
    final inRow = ScrollController();
    final pressed = FocusNode();
    addTearDown(page.dispose);
    addTearDown(inRow.dispose);
    addTearDown(pressed.dispose);
    Widget list(Axis axis, {required double end, bool off = false}) =>
        MaterialApp(
          theme: buildAppTheme(defaultTokens),
          home: Actions(
            actions: {if (off) ScrollIntent: DoNothingAction()},
            child: Scaffold(
              body: SingleChildScrollView(
                controller: page,
                child: Column(
                  children: [
                    Repeater(
                      itemCount: 2,
                      onReorder: (_, _) {},
                      itemBuilder: (_, i) => i > 0
                          ? const Text('Second')
                          : SizedBox(
                              height: 200,
                              child: ListView(
                                controller: inRow,
                                scrollDirection: axis,
                                children: [
                                  TextButton(
                                    focusNode: pressed,
                                    onPressed: () {},
                                    child: const Text('In the row'),
                                  ),
                                  SizedBox.square(dimension: end),
                                ],
                              ),
                            ),
                    ),
                    const SizedBox(height: 3000),
                  ],
                ),
              ),
            ),
          ),
        );

    for (final (axis, end, off, moved) in [
      (Axis.vertical, 2000.0, false, (page: false, inRow: true)),
      (Axis.vertical, 10.0, false, (page: true, inRow: false)),
      (Axis.horizontal, 2000.0, false, (page: true, inRow: false)),
      (Axis.vertical, 2000.0, true, (page: false, inRow: false)),
    ]) {
      await tester.pumpWidget(list(axis, end: end, off: off));
      pressed.requestFocus();
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        (page: page.offset > 0, inRow: inRow.offset > 0),
        moved,
        reason: '$axis, $end, off: $off',
      );
      page.jumpTo(0);
      await tester.pumpWidget(const SizedBox());
    }
  }, variant: _desktop);

  testWidgets('a screen reader hears which row it can move', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, const _Questions(['A', 'B']));
    final row = tester.getSemantics(find.bySemanticsLabel('Move item 2'));
    final actions = row.getSemanticsData().customSemanticsActionIds!.map(
      (id) => CustomSemanticsAction.getAction(id)!.label,
    );
    expect(actions, containsAll(['Move up']));
    semantics.dispose();
  }, variant: _desktop);
}
