import 'package:admin_ui/admin_ui.dart';
import 'package:admin_ui/src/common/ui/keyboard_focus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'painted_ring.dart';

// The focus shows as a browser's :focus-visible does: not where a click brought
// it, not even where the app moved it after one, but from the next key on. A
// click that leaves it where it is hides nothing.

const _desktops = TargetPlatformVariant({
  TargetPlatform.macOS,
  TargetPlatform.windows,
});

Finder get _rings => paintedRings(defaultTokens);

/// [child] on a page, with free room at the bottom to click on.
Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    theme: buildAppTheme(defaultTokens),
    home: Scaffold(
      body: Align(alignment: Alignment.topLeft, child: child),
    ),
  ),
);

Future<void> _clickBeside(WidgetTester tester) =>
    clickAt(tester, const Offset(400, 590));

Future<void> _key(
  WidgetTester tester, [
  LogicalKeyboardKey key = LogicalKeyboardKey.tab,
]) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

void _strategy(FocusHighlightStrategy strategy) =>
    FocusManager.instance.highlightStrategy = strategy;

/// The button of the primary focus, by its label.
String? get _focusedButton => FocusManager.instance.primaryFocus?.context
    ?.findAncestorWidgetOfExactType<Button>()
    ?.label;

/// A button that calls [open] with its context.
Widget _opener(void Function(BuildContext context) open) => Builder(
  builder: (context) => Button('Open', onPressed: () => open(context)),
);

/// Two buttons, the first with the focus from the start.
Widget _two() => Row(
  children: [
    Button('First', autofocus: true, onPressed: () {}),
    Button('Second', onPressed: () {}),
  ],
);

/// Two rows on their own, a page's only Tab stop.
Widget _table() => SizedBox(
  height: 200,
  child: CollectionTable<String>(
    rows: const ['One', 'Two'],
    rowKey: (row) => row,
    columns: const [TableColumn(id: 'name', label: 'Name', cell: Text.new)],
  ),
);

/// The same rows as cards to tick, whose tap stays on the page.
Widget _cards() => SizedBox(
  height: 200,
  child: CollectionCards<String>(
    rows: const ['One', 'Two'],
    rowKey: (row) => row,
    cardBuilder: (_, row) => Text(row),
    selected: const {},
    onSelectionChanged: (_) {},
    onCardTap: (_) {},
  ),
);

void main() {
  // First, to see what the kit makes once.
  testWidgets('a page leaves nothing undisposed', (tester) async {
    // Flutter's own, made at the first app and kept.
    final inspector = tester.binding.debugShowWidgetInspectorOverrideNotifier;
    final left = <Object>{};
    void onObject(ObjectEvent event) {
      if (event is ObjectCreated) left.add(event.object);
      if (event is ObjectDisposed) left.remove(event.object);
    }

    FlutterMemoryAllocations.instance.addListener(onObject);
    addTearDown(
      () => FlutterMemoryAllocations.instance.removeListener(onObject),
    );
    await _pump(tester, _two());
    await _key(tester);
    await _clickBeside(tester);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    expect([
      for (final object in left)
        if (object is ChangeNotifier && object != inspector) object,
    ], isEmpty);
  });

  group('what a click opens has no ring, and the same by a key has one', () {
    for (final (what, open) in <(String, void Function(BuildContext))>[
      (
        'a confirm dialog',
        (context) => showConfirmDialog(
          context,
          title: 'Delete the note?',
          message: 'It cannot be undone.',
          cancelLabel: 'First',
        ),
      ),
      (
        'a modal',
        (context) => showModal<void>(
          context,
          builder: (_) => Modal(title: 'Note', body: _two()),
        ),
      ),
      (
        'a side sheet',
        (context) => showSideSheet<void>(
          context,
          builder: (_) => SideSheet(title: 'Note', child: _two()),
        ),
      ),
    ]) {
      testWidgets(what, (tester) async {
        await _pump(tester, _opener(open));
        await clickOn(tester, find.text('Open'));
        expect(_focusedButton, 'First');
        expect(_rings, findsNothing);

        // Tab moves the focus on, and shows it there.
        await _key(tester);
        expect(_focusedButton, isNot('First'));
        expect(_rings, findsOneWidget);
        tester.state<NavigatorState>(find.byType(Navigator)).pop();
        await tester.pumpAndSettle();
        expect(find.text('First'), findsNothing);

        Focus.of(tester.element(find.text('Open'))).requestFocus();
        await tester.pump();
        await _key(tester, LogicalKeyboardKey.enter);
        expect(_focusedButton, 'First');
        expect(_rings, findsOneWidget);
      }, variant: _desktops);
    }
  });

  testWidgets('a dialog that a widget of the app opens by a click has no ring '
      'either, on a page with no control of the kit', (tester) async {
    await _pump(
      tester,
      AdminScope(
        child: Builder(
          builder: (context) => GestureDetector(
            onTap: () => showConfirmDialog(
              context,
              title: 'Delete the note?',
              message: 'It cannot be undone.',
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await clickOn(tester, find.text('Open'));
    expect(_focusedButton, 'Cancel');
    expect(_rings, findsNothing);
  }, variant: _desktops);

  testWidgets('the trigger of a menu closed by a click on another button gets '
      'the focus back with no ring', (tester) async {
    await _pump(
      tester,
      Row(
        children: [
          MenuButton(
            icon: Icons.more_horiz,
            entries: [MenuItem('Copy', onSelect: () {})],
          ),
          const SizedBox(width: 200),
          Button('Refresh', onPressed: () {}),
        ],
      ),
    );
    await clickOn(tester, find.byType(MenuButton));
    expect(find.text('Copy'), findsOneWidget);
    await clickOn(tester, find.text('Refresh'));
    expect(find.text('Copy'), findsNothing);
    expect(
      Focus.of(tester.element(find.byIcon(Icons.more_horiz))).hasPrimaryFocus,
      isTrue,
    );
    expect(_rings, findsNothing);

    // Closed by Escape, it has one.
    await clickOn(tester, find.byType(MenuButton));
    await _key(tester, LogicalKeyboardKey.escape);
    expect(find.text('Copy'), findsNothing);
    expect(_rings, findsOneWidget);
  }, variant: _desktops);

  testWidgets('so does a trigger that a key lit, whose menu a click opened', (
    tester,
  ) async {
    await _pump(
      tester,
      MenuButton(
        icon: Icons.more_horiz,
        entries: [MenuItem('Copy', onSelect: () {})],
      ),
    );
    await _key(tester);
    expect(_rings, findsOneWidget);
    await clickOn(tester, find.byType(MenuButton));
    expect(find.text('Copy'), findsOneWidget);
    await _clickBeside(tester);
    expect(find.text('Copy'), findsNothing);
    expect(
      Focus.of(tester.element(find.byIcon(Icons.more_horiz))).hasPrimaryFocus,
      isTrue,
    );
    expect(_rings, findsNothing);
  }, variant: _desktops);

  testWidgets('a menu opened by a click highlights the item under the pointer '
      'or the arrows, with no ring', (tester) async {
    await _pump(
      tester,
      MenuButton(
        icon: Icons.more_horiz,
        entries: [
          MenuItem('Copy', onSelect: () {}),
          MenuItem('Move', onSelect: () {}),
        ],
      ),
    );
    Finder highlighted() => find.byWidgetPredicate(
      (w) =>
          w is DecoratedBox &&
          w.decoration is BoxDecoration &&
          (w.decoration as BoxDecoration).color ==
              defaultTokens.palette.listHighlight,
    );
    bool on(String label) => tester
        .getRect(highlighted())
        .contains(tester.getCenter(find.text(label)));

    await clickOn(tester, find.byType(MenuButton));
    expect(highlighted(), findsNothing);
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.moveTo(tester.getCenter(find.text('Move')));
    await tester.pumpAndSettle();
    expect(on('Move'), isTrue);
    expect(_rings, findsNothing);

    await _key(tester, LogicalKeyboardKey.arrowUp);
    expect(on('Copy'), isTrue);
    expect(_rings, findsNothing);
  }, variant: _desktops);

  testWidgets('a ZoomView that a click gives the keyboard has no ring until a '
      'key', (tester) async {
    await _pump(
      tester,
      const SizedBox(
        width: 400,
        height: 300,
        child: ZoomView(
          contentSize: Size(800, 400),
          child: ColoredBox(color: Color(0xFF3366CC)),
        ),
      ),
    );
    await clickAt(tester, const Offset(100, 100));
    expect(
      Focus.of(tester.element(find.byType(ClipRect).first)).hasFocus,
      isTrue,
    );
    expect(_rings, findsNothing);
    await _key(tester, LogicalKeyboardKey.equal);
    expect(_rings, findsOneWidget);
  }, variant: _desktops);

  testWidgets('a divider dragged by the mouse has the keyboard, and is lit by '
      'the next key', (tester) async {
    await _pump(
      tester,
      SplitView(
        initialSizes: const [200, null],
        children: const [Text('List'), Text('Detail')],
      ),
    );
    final mouse = await tester.startGesture(
      const Offset(200, 300),
      kind: PointerDeviceKind.mouse,
    );
    await mouse.moveBy(const Offset(60, 0));
    await mouse.up();
    await mouse.moveTo(const Offset(600, 300));
    await tester.pumpAndSettle();
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'split view divider',
    );
    final lit = find.byWidgetPredicate(
      (w) =>
          w is Container &&
          w.decoration == BoxDecoration(color: defaultTokens.palette.primary),
    );
    expect(lit, findsNothing);
    expect(_rings, findsNothing);
    await _key(tester, LogicalKeyboardKey.arrowRight);
    expect(lit, findsOneWidget);
    expect(_rings, findsOneWidget);
  }, variant: _desktops);

  testWidgets('a click on another button leaves the ring where Enter still '
      'goes', (tester) async {
    final pressed = <String>[];
    await _pump(
      tester,
      Row(
        children: [
          for (final label in ['Delete', 'Refresh'])
            Button(label, onPressed: () => pressed.add(label)),
        ],
      ),
    );
    await _key(tester);
    await clickOn(tester, find.text('Refresh'));
    expect(_focusedButton, 'Delete');
    expect(
      tester.getRect(_rings).contains(tester.getCenter(find.text('Delete'))),
      isTrue,
    );
    await _key(tester, LogicalKeyboardKey.enter);
    expect(pressed, ['Refresh', 'Delete']);
  }, variant: _desktops);

  testWidgets('a control that takes over the node of the one with the ring has '
      'it too', (tester) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    for (final key in ['rail', 'opened rail']) {
      await _pump(
        tester,
        Tappable(
          key: ValueKey(key),
          focusNode: node,
          onTap: () {},
          child: const Text('Orders'),
        ),
      );
      if (!node.hasPrimaryFocus) await _key(tester);
      expect(_rings, findsOneWidget, reason: key);
    }
  }, variant: _desktops);

  testWidgets('so has one below a widget that builds with its states', (
    tester,
  ) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    final states = WidgetStatesController();
    addTearDown(states.dispose);
    await _pump(tester, Focus(focusNode: node, child: const SizedBox()));
    await _key(tester);
    expect(node.hasPrimaryFocus, isTrue);
    await _pump(
      tester,
      ListenableBuilder(
        listenable: states,
        builder: (_, _) => Tappable(
          focusNode: node,
          statesController: states,
          onTap: () {},
          child: const Text('Orders'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(states.value, {WidgetState.focused});
    expect(_rings, findsOneWidget);
  }, variant: _desktops);

  testWidgets(
    'a control has the ring it had as the user is back in the window',
    (tester) async {
      await _pump(tester, _two());
      Future<void> leaveAndComeBack() async {
        for (final state in [
          AppLifecycleState.inactive,
          AppLifecycleState.resumed,
        ]) {
          tester.binding.handleAppLifecycleStateChanged(state);
          await tester.pumpAndSettle();
        }
      }

      expect(_focusedButton, 'First');
      await _clickBeside(tester);
      await leaveAndComeBack();
      expect(_focusedButton, 'First');
      expect(_rings, findsOneWidget);

      Focus.of(tester.element(find.text('Second'))).requestFocus();
      await tester.pumpAndSettle();
      expect(_rings, findsNothing);
      await leaveAndComeBack();
      expect(_focusedButton, 'Second');
      expect(_rings, findsNothing);
    },
    variant: _desktops,
  );

  group('a click beside leaves the ring that a key lit, and the focus given '
      'back after one shows from the next key on:', () {
    for (final (what, child) in <(String, Widget)>[
      ('Button', Button('Save', onPressed: () {})),
      ('Tappable', Tappable(onTap: () {}, child: const Text('Open'))),
      ('Toggle', Toggle(value: true, onChanged: (_) {})),
      ('Check', Check(value: true, onChanged: (_) {})),
      (
        'Choice',
        Choice<int>(
          value: 1,
          options: const [ChoiceOption(1, 'One')],
          onChanged: (_) {},
        ),
      ),
      (
        'Segmented',
        Segmented<int>(
          value: 1,
          segments: const [SegmentOption(1, 'One'), SegmentOption(2, 'Two')],
          onChanged: (_) {},
        ),
      ),
      (
        'Tabs',
        Tabs(
          tabs: const [TabItem('One'), TabItem('Two')],
          selected: 0,
          onChanged: (_) {},
        ),
      ),
      ('ListRow', ListRow('Note', onTap: () {})),
      (
        'Accordion',
        const Accordion(
          sections: [AccordionSection(title: 'Note', child: Text('Text'))],
        ),
      ),
      (
        'Tree',
        SizedBox(
          height: 200,
          child: Tree(
            roots: const [TreeNode(id: 'a')],
            itemBuilder: (_, id, _) => Text(id),
          ),
        ),
      ),
      (
        'JsonView, a line that folds',
        const JsonView(
          data: {
            'tags': ['new'],
          },
          showToolbar: false,
        ),
      ),
      (
        'JsonView, a plain line',
        const JsonView(data: 'new', showToolbar: false),
      ),
      (
        'MediaListTile',
        MediaListTile(
          thumbnail: const SizedBox(),
          title: 'a.png',
          onTap: () {},
        ),
      ),
      ('BooleanBody, read-only', const BooleanBody(value: true)),
      ('CollectionTable', _table()),
      ('CollectionCards', _cards()),
    ]) {
      testWidgets(what, (tester) async {
        await _pump(tester, child);
        await _key(tester);
        expect(_rings, findsOneWidget);
        final focus = FocusManager.instance.primaryFocus;

        await _clickBeside(tester);
        expect(FocusManager.instance.primaryFocus, focus);
        expect(_rings, findsOneWidget);

        focus!.unfocus();
        await tester.pumpAndSettle();
        expect(_rings, findsNothing);
        focus.requestFocus();
        await tester.pumpAndSettle();
        expect(FocusManager.instance.primaryFocus, focus);
        expect(_rings, findsNothing);

        // The user leaves for another window, and is back.
        for (final modifier in [
          LogicalKeyboardKey.metaLeft,
          LogicalKeyboardKey.altLeft,
          LogicalKeyboardKey.shiftRight,
          LogicalKeyboardKey.controlLeft,
        ]) {
          await _key(tester, modifier);
          expect(_rings, findsNothing);
        }

        await _key(tester, LogicalKeyboardKey.keyX);
        expect(FocusManager.instance.primaryFocus, focus);
        expect(_rings, findsOneWidget);
      }, variant: _desktops);
    }
  });

  group('a click on a row leaves no ring, and the next key shows it, whatever '
      'the key does:', () {
    for (final (what, list) in [('table', _table()), ('cards', _cards())]) {
      for (final key in [
        LogicalKeyboardKey.keyX,
        LogicalKeyboardKey.f2,
        LogicalKeyboardKey.escape,
        LogicalKeyboardKey.arrowDown,
        // The way round to the one Tab stop of the page.
        LogicalKeyboardKey.tab,
      ]) {
        testWidgets('$what, ${key.keyLabel}', (tester) async {
          await _pump(tester, list);
          // The second click comes once a key has lit the list.
          for (final row in ['Two', 'One']) {
            await clickOn(tester, find.text(row));
            expect(_rings, findsNothing);
            for (final modifier in [
              LogicalKeyboardKey.metaLeft,
              LogicalKeyboardKey.shiftRight,
            ]) {
              await _key(tester, modifier);
              expect(_rings, findsNothing);
            }

            await _key(tester, key);
            expect(_rings, findsOneWidget);
            if (key == LogicalKeyboardKey.keyX) {
              expect(
                tester
                    .getRect(_rings)
                    .contains(tester.getCenter(find.text(row))),
                isTrue,
              );
            }
          }
        }, variant: _desktops);
      }
    }
  });

  group('the field whose list gives it the focus back after a click shows it '
      'on its edge, as an input does:', () {
    const options = [
      SelectOption(value: 'a', label: 'Alpha'),
      SelectOption(value: 'b', label: 'Beta'),
    ];
    final june = DateTime(2026, 6, 18);
    // What it is, the field, what a click picks, and whether a click opens the
    // list: the others leave the focus where it was then, and have it back
    // from a list that a key opened.
    for (final (what, field, pick, byClick) in <(String, Widget, Finder, bool)>[
      (
        'Select',
        Select<String>(value: 'a', options: options, onChanged: (_) {}),
        find.text('Beta'),
        true,
      ),
      (
        'Select with a search',
        Select<String>(
          value: 'a',
          options: options,
          searchable: true,
          onChanged: (_) {},
        ),
        find.text('Beta'),
        true,
      ),
      (
        'MultiSelectBody',
        MultiSelectBody(
          value: const {'a'},
          options: options,
          onChanged: (_) {},
        ),
        find.text('Beta'),
        false,
      ),
      (
        'DateBody',
        DateBody(value: june, today: june, onChanged: (_) {}),
        find.text('24'),
        false,
      ),
      (
        'DateRangePicker',
        DateRangePicker(
          value: DateTimeRange(start: june, end: june),
          today: june,
          onChanged: (_) {},
        ),
        find.text('Today'),
        false,
      ),
      (
        'ColorBody',
        ColorBody(value: '#5B5BD6', onChanged: (_) {}),
        find.byWidgetPredicate(
          (w) => w is Tappable && w.semanticLabel == '#2F9E63',
        ),
        false,
      ),
    ]) {
      testWidgets(what, (tester) async {
        await _pump(tester, SizedBox(width: 300, child: field));
        final trigger = find.byType(FieldTrigger);
        final at = tester.getTopLeft(trigger) + const Offset(60, 15);
        bool active() => tester
            .widget<FieldChrome>(
              find.descendant(of: trigger, matching: find.byType(FieldChrome)),
            )
            .active;

        bool open() => tester.widget<FieldTrigger>(trigger).controller.isOpen;

        expect(active(), isFalse);
        if (byClick) {
          await clickAt(tester, at);
        } else {
          await _key(tester);
          await _key(tester, LogicalKeyboardKey.enter);
        }
        expect(open(), isTrue);
        await clickOn(tester, pick);
        if (open()) await clickAt(tester, at);
        expect(open(), isFalse);
        expect(active(), isTrue);
        expect(_rings, findsNothing);

        await _clickBeside(tester);
        expect(active(), isTrue);
        FocusManager.instance.primaryFocus!.unfocus();
        await tester.pumpAndSettle();
        expect(active(), isFalse);
        await _key(tester);
        expect(active(), isTrue);
        await tester.tapAt(const Offset(400, 590));
        await tester.pumpAndSettle();
        expect(active(), isFalse, reason: 'a finger shows none');
      }, variant: _desktops);
    }

    testWidgets('the calendar button of a DateBody typed in', (tester) async {
      await _pump(
        tester,
        SizedBox(
          width: 300,
          child: DateBody(
            value: june,
            today: june,
            editor: DateEditorStyle.inline,
            onChanged: (_) {},
          ),
        ),
      );
      bool active() =>
          tester.widget<FieldChrome>(find.byType(FieldChrome)).active;
      expect(active(), isFalse);
      Focus.of(tester.element(find.byType(FieldChrome))).requestFocus();
      await tester.pump();
      await _key(tester, LogicalKeyboardKey.enter);
      await clickOn(tester, find.text('24'));
      expect(find.text('24'), findsNothing);
      expect(active(), isTrue);
      expect(_rings, findsNothing);
    }, variant: _desktops);
  });

  testWidgets('a control that has the focus from the start is ringed, on a '
      'desktop', (tester) async {
    await _pump(tester, Button('Save', autofocus: true, onPressed: () {}));
    await tester.pumpAndSettle();
    expect(_rings, findsOneWidget);
  }, variant: _desktops);

  testWidgets('a finger shows no ring either, and a key does', (tester) async {
    await _pump(
      tester,
      _opener(
        (context) => showConfirmDialog(
          context,
          title: 'Delete the note?',
          message: 'It cannot be undone.',
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(_focusedButton, 'Cancel');
    expect(_rings, findsNothing);
    await _key(tester);
    expect(_focusedButton, 'Confirm');
    expect(_rings, findsOneWidget);
    await tester.tap(find.text('Delete the note?'));
    await tester.pumpAndSettle();
    expect(_rings, findsNothing);
  });

  testWidgets('an app that asks for the highlight always has it after a click, '
      'and one that asks for none has none', (tester) async {
    addTearDown(() => _strategy(FocusHighlightStrategy.automatic));
    _strategy(FocusHighlightStrategy.alwaysTraditional);
    await _pump(
      tester,
      _opener(
        (context) => showConfirmDialog(
          context,
          title: 'Delete the note?',
          message: 'It cannot be undone.',
        ),
      ),
    );
    await clickOn(tester, find.text('Open'));
    expect(_focusedButton, 'Cancel');
    expect(_rings, findsOneWidget);
    await clickOn(tester, find.text('Delete the note?'));
    expect(_rings, findsOneWidget);

    _strategy(FocusHighlightStrategy.alwaysTouch);
    await _key(tester);
    expect(_focusedButton, 'Confirm');
    expect(_rings, findsNothing);
  }, variant: _desktops);

  for (final (what, input) in <(String, Future<void> Function(WidgetTester))>[
    ('click', _clickBeside),
    ('key', (tester) => _key(tester, LogicalKeyboardKey.metaLeft)),
  ]) {
    testWidgets('an app that starts to ask for the highlight, or stops, has it '
        'so from the next $what on', (tester) async {
      addTearDown(() => _strategy(FocusHighlightStrategy.automatic));
      final node = FocusNode();
      addTearDown(node.dispose);
      await _pump(tester, Button('Save', focusNode: node, onPressed: () {}));
      await _clickBeside(tester);
      node.requestFocus();
      await tester.pumpAndSettle();
      expect(_rings, findsNothing);

      _strategy(FocusHighlightStrategy.alwaysTraditional);
      await input(tester);
      await tester.pumpAndSettle();
      expect(_rings, findsOneWidget);

      _strategy(FocusHighlightStrategy.automatic);
      await input(tester);
      await tester.pumpAndSettle();
      expect(_rings, findsNothing);
    }, variant: _desktops);
  }

  testWidgets('a page rebuilt since the app stopped asking for the highlight '
      'has its ring back at the next key', (tester) async {
    addTearDown(() => _strategy(FocusHighlightStrategy.automatic));
    final node = FocusNode();
    addTearDown(node.dispose);
    Future<void> build() =>
        _pump(tester, Button('Save', focusNode: node, onPressed: () {}));
    _strategy(FocusHighlightStrategy.alwaysTraditional);
    await build();
    await _clickBeside(tester);
    node.requestFocus();
    await tester.pumpAndSettle();
    expect(_rings, findsOneWidget);

    _strategy(FocusHighlightStrategy.automatic);
    await build();
    await tester.pumpAndSettle();
    expect(_rings, findsNothing);
    await _key(tester, LogicalKeyboardKey.keyX);
    expect(node.hasPrimaryFocus, isTrue);
    expect(_rings, findsOneWidget);
  }, variant: _desktops);

  testWidgets('Tappable.states reports focused as the ring shows it', (
    tester,
  ) async {
    final states = WidgetStatesController();
    addTearDown(states.dispose);
    final node = FocusNode();
    addTearDown(node.dispose);
    await _pump(
      tester,
      Tappable.states(
        onTap: () {},
        focusNode: node,
        statesController: states,
        builder: (_, _) => const SizedBox.square(dimension: 40),
      ),
    );
    bool focused() => states.value.contains(WidgetState.focused);

    await _clickBeside(tester);
    node.requestFocus();
    await tester.pumpAndSettle();
    expect(focused(), isFalse);
    await _key(tester, LogicalKeyboardKey.keyX);
    expect(focused(), isTrue);
    await _clickBeside(tester);
    expect(focused(), isTrue);
    await tester.tapAt(const Offset(400, 590));
    await tester.pumpAndSettle();
    expect(node.hasPrimaryFocus, isTrue);
    expect(focused(), isFalse);
  }, variant: _desktops);

  testWidgets('a key rebuilds the focused control alone, and a press none', (
    tester,
  ) async {
    final built = <int>[];
    final first = FocusNode();
    addTearDown(first.dispose);
    await _pump(
      tester,
      Wrap(
        children: [
          for (var i = 0; i < 200; i++)
            Tappable.states(
              onTap: () {},
              focusNode: i == 0 ? first : null,
              builder: (_, _) {
                built.add(i);
                return const SizedBox.square(dimension: 10);
              },
            ),
        ],
      ),
    );
    await _clickBeside(tester);
    first.requestFocus();
    await tester.pumpAndSettle();
    built.clear();
    await _key(tester, LogicalKeyboardKey.keyX);
    expect(built.toSet(), {0});
    built.clear();
    await _key(tester, LogicalKeyboardKey.keyY);
    await _clickBeside(tester);
    expect(built, isEmpty);
  }, variant: _desktops);

  group('a focused state pinned on a control is drawn after a click too:', () {
    for (final (what, control)
        in <(String, Widget Function(WidgetStatesController))>[
          (
            'Button',
            (states) =>
                Button('Save', onPressed: () {}, statesController: states),
          ),
          (
            'IconAction',
            (states) => IconAction(
              Icons.edit,
              label: 'Edit',
              onPressed: () {},
              statesController: states,
            ),
          ),
          (
            'Toggle',
            (states) => Toggle(
              value: true,
              onChanged: (_) {},
              statesController: states,
            ),
          ),
          (
            'Segmented',
            (states) => Segmented<int>(
              value: 1,
              segments: [
                SegmentOption(1, 'One', statesController: states),
                const SegmentOption(2, 'Two'),
              ],
              onChanged: (_) {},
            ),
          ),
        ]) {
      testWidgets(what, (tester) async {
        final states = WidgetStatesController({WidgetState.focused});
        addTearDown(states.dispose);
        await _pump(
          tester,
          _opener(
            (context) => Navigator.of(context).push<void>(
              MaterialPageRoute(
                builder: (_) => Scaffold(body: Center(child: control(states))),
              ),
            ),
          ),
        );
        await clickOn(tester, find.text('Open'));
        expect(find.text('Open'), findsNothing);
        expect(_rings, findsOneWidget);
        await _clickBeside(tester);
        expect(_rings, findsOneWidget);
        await tester.tapAt(const Offset(400, 590));
        await tester.pumpAndSettle();
        expect(_rings, findsNothing, reason: 'a finger shows none');
      }, variant: _desktops);
    }

    testWidgets('FieldTrigger, on its edge', (tester) async {
      final states = WidgetStatesController({WidgetState.focused});
      addTearDown(states.dispose);
      await _pump(
        tester,
        Popover(
          anchor: (context, controller) => FieldTrigger(
            controller: controller,
            statesController: states,
            child: const Text('Beta'),
          ),
          content: (_, _) => const Text('Alpha'),
        ),
      );
      await _clickBeside(tester);
      expect(
        tester.widget<FieldChrome>(find.byType(FieldChrome)).active,
        isTrue,
      );
    }, variant: _desktops);
  });

  for (final (what, before, after)
      in <
        (
          String,
          Future<void> Function(WidgetTester),
          Future<void> Function(WidgetTester),
        )
      >[('press', _key, _clickBeside), ('key', _clickBeside, _key)]) {
    testWidgets('what followed the focus manager of an earlier test hears no '
        '$what of the next one', (tester) async {
      final earlier = KeyboardFocus.instance;
      await before(tester);
      final pressed = earlier.pressed;
      tester.binding.buildOwner!
        ..focusManager.dispose()
        ..focusManager = (FocusManager()..registerGlobalHandlers());
      await _pump(tester, Button('Save', onPressed: () {}));
      await after(tester);
      expect(KeyboardFocus.instance.pressed, !pressed);
      expect(earlier.pressed, pressed);
    });
  }
}
