import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'painted_ring.dart';

// The focus shows as a browser's :focus-visible does: not after a click, not
// even where the app moves it, and again from the next key on.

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

void main() {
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

  testWidgets('a divider dragged by the mouse has the keyboard and shows it at '
      'the next key', (tester) async {
    await _pump(
      tester,
      SplitView(
        initialSizes: const [200, null],
        children: const [Text('List'), Text('Detail')],
      ),
    );
    await tester.dragFrom(
      const Offset(200, 300),
      const Offset(60, 0),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(
      FocusManager.instance.primaryFocus?.debugLabel,
      'split view divider',
    );
    expect(_rings, findsNothing);
    await _key(tester, LogicalKeyboardKey.arrowRight);
    expect(_rings, findsOneWidget);
  }, variant: _desktops);

  group('a click hides the ring, and the next key shows it where it was:', () {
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
    ]) {
      testWidgets(what, (tester) async {
        await _pump(tester, child);
        await _key(tester);
        expect(_rings, findsOneWidget);
        final focus = FocusManager.instance.primaryFocus;

        await _clickBeside(tester);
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
    addTearDown(
      () => FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic,
    );
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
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

    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTouch;
    await _key(tester);
    expect(_focusedButton, 'Confirm');
    expect(_rings, findsNothing);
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
    expect(node.hasPrimaryFocus, isTrue);
    expect(focused(), isFalse);
  }, variant: _desktops);

  testWidgets('a press and a key rebuild the focused control alone', (
    tester,
  ) async {
    final built = <int>[];
    await _pump(
      tester,
      Wrap(
        children: [
          for (var i = 0; i < 200; i++)
            Tappable.states(
              onTap: () {},
              builder: (_, _) {
                built.add(i);
                return const SizedBox.square(dimension: 10);
              },
            ),
        ],
      ),
    );
    await _key(tester);
    built.clear();
    await _clickBeside(tester);
    expect(built.toSet(), {0});
    built.clear();
    await _key(tester, LogicalKeyboardKey.keyX);
    expect(built.toSet(), {0});
    built.clear();
    await _key(tester, LogicalKeyboardKey.keyY);
    expect(built, isEmpty);
  }, variant: _desktops);
}
