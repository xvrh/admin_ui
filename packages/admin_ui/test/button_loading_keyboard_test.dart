import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _desktop = TargetPlatformVariant({
  TargetPlatform.macOS,
  TargetPlatform.windows,
});

/// How the button in the middle of [_Row] stops taking a press while its work
/// runs.
enum _Busy {
  /// `loading: busy`.
  loading,

  /// `loading: busy, onPressed: busy ? null : run`, as many apps write it.
  loadingWithNoCallback,

  /// The spinner on a [SplitButton]'s action.
  split,
}

/// Top, Refund, the button whose work takes a second, After: each press is
/// logged under its button's name.
class const _Row(final List<String> log, final _Busy busy)
    extends StatefulWidget {
  @override
  State<_Row> createState() => _RowState();
}

class _RowState extends State<_Row> {
  bool _loading = false;

  Future<void> _run() async {
    widget.log.add('Send');
    setState(() => _loading = true);
    await Future<void>.delayed(const Duration(seconds: 1));
    if (mounted) setState(() => _loading = false);
  }

  Button _button(String label) =>
      Button(label, onPressed: () => widget.log.add(label));

  @override
  Widget build(BuildContext context) => Row(
    children: [
      _button('Top'),
      _button('Refund'),
      switch (widget.busy) {
        _Busy.loading => Button('Send', loading: _loading, onPressed: _run),
        _Busy.loadingWithNoCallback => Button(
          'Send',
          loading: _loading,
          onPressed: _loading ? null : _run,
        ),
        _Busy.split => SplitButton(
          label: 'Send',
          menuSemanticLabel: 'More',
          loading: _loading,
          onPressed: _run,
          entries: [MenuItem('Later', onSelect: _run)],
        ),
      },
      _button('After'),
    ],
  );
}

Future<void> _pump(
  WidgetTester tester,
  Widget body, {
  AdminTokens? tokens,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(tokens ?? defaultTokens),
      home: AdminScope(child: Scaffold(body: body)),
    ),
  );
  await tester.pump();
}

/// Presses [key], and leaves the time a pressed button takes to come back up,
/// without waiting for a spinner that never settles.
Future<void> _press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 150));
}

/// The label of the button that has the keyboard, or the text in the field
/// that has it.
String? _holder() {
  String? holder;
  final context = FocusManager.instance.primaryFocus?.context;
  if (context?.widget case final EditableText field) {
    return field.controller.text;
  }
  context?.visitAncestorElements((element) {
    holder = switch (element.widget) {
      Button(:final label) => label,
      EditableText(:final controller) => controller.text,
      _ => null,
    };
    return holder == null;
  });
  return holder;
}

Finder _material(String label) =>
    find.ancestor(of: find.text(label), matching: find.byType(Material)).first;

/// The fill, the outline and the colour of the label of the button [label].
(Color?, ShapeBorder?, Color?) _look(WidgetTester tester, String label) {
  final material = tester.widget<Material>(_material(label));
  final text = tester.widget<RichText>(
    find.descendant(of: find.text(label), matching: find.byType(RichText)),
  );
  return (material.color, material.shape, text.text.style?.color);
}

void main() {
  for (final busy in _Busy.values) {
    testWidgets('a button that starts loading keeps the keyboard: '
        '${busy.name}', (tester) async {
      final log = <String>[];
      await _pump(tester, _Row(log, busy));
      for (var i = 0; i < 3; i++) {
        await _press(tester, LogicalKeyboardKey.tab);
      }
      expect(_holder(), 'Send');

      await _press(tester, LogicalKeyboardKey.enter);
      expect(find.byType(Spinner), findsOneWidget);
      expect(_holder(), 'Send', reason: 'as it loads');

      await _press(tester, LogicalKeyboardKey.enter);
      await _press(tester, LogicalKeyboardKey.space);
      expect(log, ['Send'], reason: 'keys do nothing while it loads');

      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(Spinner), findsNothing);
      expect(_holder(), 'Send', reason: 'once it has loaded');

      await _press(tester, LogicalKeyboardKey.enter);
      expect(log, ['Send', 'Send']);

      // Tab goes on from the button while it loads. A split button's menu
      // waits with its action, so it is passed over.
      await _press(tester, LogicalKeyboardKey.tab);
      expect(_holder(), 'After');
      await tester.pump(const Duration(seconds: 1));
    }, variant: _desktop);
  }

  testWidgets('holding Enter on a button that loads presses no other one', (
    tester,
  ) async {
    final log = <String>[];
    await _pump(tester, _Row(log, _Busy.loading));
    for (var i = 0; i < 3; i++) {
      await _press(tester, LogicalKeyboardKey.tab);
    }
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    expect(log, ['Send']);
    await tester.pump(const Duration(seconds: 2));
  }, variant: _desktop);

  testWidgets('a split button whose menu started the loading keeps the '
      'keyboard on its caret', (tester) async {
    final log = <String>[];
    await _pump(tester, _Row(log, _Busy.split));
    for (var i = 0; i < 4; i++) {
      await _press(tester, LogicalKeyboardKey.tab);
    }
    expect(_holder(), 'More');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(log, ['Send']);
    expect(_holder(), 'More', reason: 'as the action loads');

    await _press(tester, LogicalKeyboardKey.enter);
    expect(find.text('Later'), findsNothing, reason: 'the menu waits');
    expect(log, ['Send']);

    await tester.pump(const Duration(seconds: 1));
    expect(_holder(), 'More');
  }, variant: _desktop);

  testWidgets('a button first built loading takes the keyboard, and does '
      'nothing with it', (tester) async {
    var presses = 0;
    await _pump(
      tester,
      Column(
        children: [
          Button('Send', loading: true, onPressed: () => presses++),
          const Button('Off'),
          Button('After', onPressed: () {}),
        ],
      ),
    );
    await _press(tester, LogicalKeyboardKey.tab);
    expect(_holder(), 'Send');
    await _press(tester, LogicalKeyboardKey.enter);
    expect(presses, 0);
    // One that is only disabled still takes none.
    await _press(tester, LogicalKeyboardKey.tab);
    expect(_holder(), 'After');
  }, variant: _desktop);

  testWidgets('a loading button looks as it does at rest under the pointer '
      'and as it is pressed', (tester) async {
    final states = WidgetStatesController();
    addTearDown(states.dispose);
    await _pump(
      tester,
      Center(
        child: Button(
          'Send',
          loading: true,
          onPressed: () {},
          statesController: states,
        ),
      ),
    );
    final rest = _look(tester, 'Send');
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(_material('Send')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(_look(tester, 'Send'), rest, reason: 'hovered');
    await mouse.down(tester.getCenter(_material('Send')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(_look(tester, 'Send'), rest, reason: 'pressed');
    expect(states.value, contains(WidgetState.disabled));
    expect(states.value, isNot(contains(WidgetState.pressed)));
    await mouse.up();
    await tester.pump(const Duration(milliseconds: 200));
    expect(_look(tester, 'Send'), rest);
  }, variant: _desktop);

  testWidgets('a loading button is announced as one that takes no press', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, Button('Send', loading: true, onPressed: () {}));
    expect(
      tester.getSemantics(find.bySemanticsLabel(RegExp('Send'))),
      isSemantics(
        isButton: true,
        hasEnabledState: true,
        isEnabled: false,
        hasTapAction: false,
        isFocusable: true,
      ),
    );
    semantics.dispose();
  }, variant: _desktop);

  testWidgets('Save keeps the keyboard as it saves and once nothing is left '
      'to save', (tester) async {
    final form = ValueFormController<String>(
      read: (scope) => scope.text('name').value,
      write: (scope, value) => scope.text('name').set(value),
      initial: '',
      onSubmit: (_) => Future<void>.delayed(const Duration(seconds: 1)),
    );
    addTearDown(form.dispose);
    await _pump(
      tester,
      ValueForm(
        controller: form,
        child: Column(
          children: [
            Field(form.scope.text('name'), label: 'Name'),
            FormSaveBar(controller: form),
            Button('After', onPressed: () {}),
          ],
        ),
      ),
    );
    await tester.tap(find.byType(EditableText), kind: PointerDeviceKind.mouse);
    await tester.pump();
    tester.testTextInput.enterText('abc');
    await tester.pump();
    await _press(tester, LogicalKeyboardKey.tab);
    expect(_holder(), 'Save');

    await _press(tester, LogicalKeyboardKey.enter);
    expect(form.status, FormStatus.submitting);
    expect(_holder(), 'Save', reason: 'as it saves');

    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    final save = tester.widget<Button>(find.widgetWithText(Button, 'Save'));
    expect(save.onPressed, isNull);
    expect(_holder(), 'Save', reason: 'saved, and disabled');
    await _press(tester, LogicalKeyboardKey.space);
    expect(form.value, 'abc');

    await _press(tester, LogicalKeyboardKey.tab);
    expect(_holder(), 'After');
    // Left, it is a disabled button like any other.
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await _press(tester, LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    expect(_holder(), 'abc');
  }, variant: _desktop);

  // What a disabled button is wrapped in depends on both: a tooltip for the
  // hint, an opacity in a theme that fades it.
  for (final (hint, tokens, name) in [
    (null, defaultTokens, 'as it is'),
    ('Already sent', defaultTokens, 'with a hint'),
    (null, shadcnTheme.tokens, 'faded'),
  ]) {
    testWidgets('a button disabled by its own press keeps the keyboard until '
        'it moves on: $name', (tester) async {
      var sent = false;
      await _pump(
        tester,
        tokens: tokens,
        StatefulBuilder(
          builder: (context, setState) => Column(
            children: [
              Button('Top', onPressed: () {}),
              Button(
                'Send',
                onPressed: sent ? null : () => setState(() => sent = true),
                disabledHint: hint,
              ),
              Button('After', onPressed: () {}),
            ],
          ),
        ),
      );
      await _press(tester, LogicalKeyboardKey.tab);
      await _press(tester, LogicalKeyboardKey.tab);
      await _press(tester, LogicalKeyboardKey.enter);
      expect(sent, isTrue);
      expect(_holder(), 'Send');
      await _press(tester, LogicalKeyboardKey.enter);
      expect(_holder(), 'Send');
      await _press(tester, LogicalKeyboardKey.tab);
      expect(_holder(), 'After');
      await _press(tester, LogicalKeyboardKey.tab);
      expect(_holder(), 'Top');
      await _press(tester, LogicalKeyboardKey.tab);
      expect(_holder(), 'After');
    }, variant: _desktop);
  }

  testWidgets('a confirm dialog keeps the keyboard on its button as the '
      'action runs, and gives it to Cancel once it failed', (tester) async {
    var runs = 0;
    late BuildContext page;
    await _pump(
      tester,
      Builder(
        builder: (context) {
          page = context;
          return const SizedBox.expand();
        },
      ),
    );
    final answer = showConfirmDialog(
      page,
      title: 'Delete it?',
      message: 'It cannot be undone.',
      confirmLabel: 'Delete',
      onConfirm: () async {
        runs++;
        await Future<void>.delayed(const Duration(seconds: 1));
        if (runs == 1) throw Exception('offline');
      },
    );
    await tester.pumpAndSettle();
    expect(_holder(), 'Cancel');
    await _press(tester, LogicalKeyboardKey.tab);
    expect(_holder(), 'Delete');
    await _press(tester, LogicalKeyboardKey.enter);
    expect(_holder(), 'Delete', reason: 'as it runs');
    await _press(tester, LogicalKeyboardKey.enter);
    expect(runs, 1);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(_holder(), 'Cancel', reason: 'the safe choice, after a failure');

    await _press(tester, LogicalKeyboardKey.tab);
    await _press(tester, LogicalKeyboardKey.enter);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(await answer, isTrue);
    expect(runs, 2);
  }, variant: _desktop);

  testWidgets('the next-page arrow keeps the keyboard on the last page', (
    tester,
  ) async {
    var page = 2;
    final asked = <int>[];
    await _pump(
      tester,
      StatefulBuilder(
        builder: (context, setState) => Column(
          children: [
            Pagination(
              page: page,
              pageCount: 3,
              onChanged: (next) {
                asked.add(next);
                setState(() => page = next);
              },
            ),
            Button('After', onPressed: () {}),
          ],
        ),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await _press(tester, LogicalKeyboardKey.tab);
    }
    final next = find.byIcon(defaultTokens.icons.chevronForward);
    bool nextHasIt() => Focus.of(tester.element(next)).hasPrimaryFocus;
    expect(nextHasIt(), isTrue);
    await _press(tester, LogicalKeyboardKey.enter);
    expect(nextHasIt(), isTrue);
    await _press(tester, LogicalKeyboardKey.enter);
    await _press(tester, LogicalKeyboardKey.space);
    expect(asked, [3], reason: 'the last page has no next one');
    await _press(tester, LogicalKeyboardKey.tab);
    expect(_holder(), 'After');
  }, variant: _desktop);
}
