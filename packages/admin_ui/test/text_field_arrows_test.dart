import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The keys that move a caret, in a text field on a page whose text can be
/// selected. The page hears some of them too, to grow the text selected on
/// it: each goes to one or the other. As on a desktop, where the keys come to
/// Flutter; in a browser most are the browser's own.

const _note = 'one two\nthree four';

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  bool selectableText = true,
  Map<Type, Action<Intent>> appActions = const {},
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(defaultTokens),
      home: Actions(
        actions: appActions,
        child: AdminScope(
          selectableText: selectableText,
          child: Material(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: .start,
                children: [
                  const Text('Order 1042 shipped'),
                  const Text('Two parcels'),
                  const Text('Three weeks'),
                  SizedBox(width: 300, child: child),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _click(WidgetTester tester, Finder finder) async {
  await tester.tap(finder, kind: PointerDeviceKind.mouse);
  await tester.pumpAndSettle();
}

final _field = find.byType(EditableText);

TextEditingController _text(WidgetTester tester) =>
    tester.widget<EditableText>(_field).controller;

/// The caret of the one field on screen, or where its selection starts and
/// ends.
(int, int) _caret(WidgetTester tester) {
  final selection = _text(tester).selection;
  return (selection.baseOffset, selection.extentOffset);
}

Future<void> _putCaret(WidgetTester tester, int from, [int? to]) async {
  _text(tester).selection = TextSelection(
    baseOffset: from,
    extentOffset: to ?? from,
  );
  await tester.pump();
}

Future<void> _key(
  WidgetTester tester,
  LogicalKeyboardKey key, {
  List<LogicalKeyboardKey> held = const [],
}) async {
  for (final modifier in held) {
    await tester.sendKeyDownEvent(modifier);
  }
  await tester.sendKeyEvent(key);
  for (final modifier in held.reversed) {
    await tester.sendKeyUpEvent(modifier);
  }
  await tester.pumpAndSettle();
}

Future<void> _shiftAnd(WidgetTester tester, LogicalKeyboardKey key) =>
    _key(tester, key, held: const [LogicalKeyboardKey.shiftLeft]);

/// What is selected of the texts on the page.
List<String> _selected(WidgetTester tester) => [
  for (final text in tester.renderObjectList<RenderParagraph>(
    find.byType(RichText),
  ))
    for (final part in text.selections)
      if (!part.isCollapsed) part.textInside(text.text.toPlainText()),
];

/// Drags the mouse over the first five letters of [text].
Future<void> _select(WidgetTester tester, String text) async {
  final box = tester.getRect(find.text(text));
  final from = box.centerLeft + const Offset(1, 0);
  final to = from + Offset(box.width * 5 / text.length, 0);
  final mouse = await tester.startGesture(from, kind: PointerDeviceKind.mouse);
  for (var step = 1; step <= 30; step++) {
    await mouse.moveTo(Offset.lerp(from, to, step / 30)!);
  }
  await mouse.up();
  await tester.pumpAndSettle();
  expect(_selected(tester), [text.substring(0, 5)]);
}

const _moves = [
  LogicalKeyboardKey.arrowUp,
  LogicalKeyboardKey.arrowDown,
  LogicalKeyboardKey.arrowLeft,
  LogicalKeyboardKey.arrowRight,
  LogicalKeyboardKey.pageUp,
  LogicalKeyboardKey.pageDown,
  LogicalKeyboardKey.home,
  LogicalKeyboardKey.end,
  // Arrows as well, on Linux with Num Lock off.
  LogicalKeyboardKey.numpad8,
  LogicalKeyboardKey.numpad2,
  LogicalKeyboardKey.numpad7,
  LogicalKeyboardKey.numpad1,
  // Select all and copy; with Control on macOS, the start and the end of a
  // line, back, forward, and the previous and the next line.
  LogicalKeyboardKey.keyA,
  LogicalKeyboardKey.keyC,
  LogicalKeyboardKey.keyE,
  LogicalKeyboardKey.keyB,
  LogicalKeyboardKey.keyF,
  LogicalKeyboardKey.keyP,
  LogicalKeyboardKey.keyN,
];

/// Presses every key of [_moves], alone and with each modifier, from a caret
/// and from a selection, and tells what each did: where the caret went, what
/// was copied, what was thrown.
Future<Map<String, String>> _pressEveryKey(WidgetTester tester) async {
  String? copied;
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String?;
      }
      return null;
    },
  );
  final did = <String, String>{};
  for (final modifier in const [
    null,
    LogicalKeyboardKey.altLeft,
    LogicalKeyboardKey.controlLeft,
    LogicalKeyboardKey.metaLeft,
  ]) {
    for (final shift in [false, true]) {
      for (final key in _moves) {
        for (final (from, to) in [(11, 11), (9, 12)]) {
          final held = [?modifier, if (shift) LogicalKeyboardKey.shiftLeft];
          copied = null;
          await _putCaret(tester, from, to);
          await _key(tester, key, held: held);
          final name = [...held, key].map((k) => k.keyLabel).join('+');
          did['$name from $from..$to'] = [
            _caret(tester),
            ?copied,
            ?tester.takeException()?.runtimeType,
          ].join(' ');
        }
      }
    }
  }
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    null,
  );
  return did;
}

Future<void> _openModal(BuildContext context) => showModal<void>(
  context,
  builder: (_) => const Modal(title: 'Note', body: _Note()),
);

/// A note of two lines, which keeps what is typed as an app would.
class const _Note({final int maxLines = 4}) extends StatefulWidget {
  @override
  State<_Note> createState() => _NoteState();
}

class _NoteState extends State<_Note> {
  late var _value = widget.maxLines == 1 ? 'one two three four' : _note;

  @override
  Widget build(BuildContext context) => TextBody(
    value: _value,
    maxLines: widget.maxLines,
    onChanged: (value) => setState(() => _value = value),
  );
}

class _Mention extends StatefulWidget {
  const _Mention();

  @override
  State<_Mention> createState() => _MentionState();
}

class _MentionState extends State<_Mention> {
  final _controller = TextEditingController(text: _note);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MentionField(
    controller: _controller,
    candidates: const [
      MentionCandidate(id: '1', name: 'Ada Lovelace'),
      MentionCandidate(id: '2', name: 'Grace Hopper'),
    ],
    maxLines: 5,
  );
}

/// What an app does with ↑ and ↓ in all of its fields, set above its scope.
class _AppAction({
  final bool enabled = true,

  /// Whether the field does it as well.
  final bool handsBack = false,
}) extends ContextAction<DirectionalCaretMovementIntent> {
  /// The field each call came from.
  final calls = <EditableText?>[];

  @override
  bool get isActionEnabled => enabled;

  @override
  Object? invoke(
    DirectionalCaretMovementIntent intent, [
    BuildContext? context,
  ]) {
    calls.add(context?.findAncestorWidgetOfExactType<EditableText>());
    return handsBack ? callingAction?.invoke(intent) : null;
  }
}

void main() {
  final desktops = TargetPlatformVariant.desktop();

  for (final (name, field) in [
    ('a one-line field', const _Note(maxLines: 1)),
    ('a text area', const _Note()),
  ]) {
    testWidgets('every key does in $name what it does on a page whose text '
        'is not selected', (tester) async {
      await _pump(tester, field, selectableText: false);
      await _click(tester, _field);
      final alone = await _pressEveryKey(tester);

      await tester.pumpWidget(const SizedBox());
      await _pump(tester, field);
      await _click(tester, _field);
      expect(await _pressEveryKey(tester), alone);
      expect(_selected(tester), isEmpty);
    }, variant: desktops);
  }

  // On a phone or a tablet too, which can have a keyboard.
  testWidgets('in a one-line field ↑ goes to its start and ↓ to its end', (
    tester,
  ) async {
    await _pump(tester, const _Note(maxLines: 1));
    await _click(tester, _field);
    await _putCaret(tester, 7);
    await _key(tester, LogicalKeyboardKey.arrowUp);
    expect(_caret(tester), (0, 0));
    await _key(tester, LogicalKeyboardKey.arrowDown);
    expect(_caret(tester), (18, 18));
    await _putCaret(tester, 7);
    await _shiftAnd(tester, LogicalKeyboardKey.arrowUp);
    expect(_caret(tester), (7, 0));
    await _putCaret(tester, 7);
    await _shiftAnd(tester, LogicalKeyboardKey.arrowDown);
    expect(_caret(tester), (7, 18));
  }, variant: TargetPlatformVariant.all());

  for (final (name, child, open) in [
    ('on the page', const _Note(), null),
    ('that takes mentions', const _Mention(), null),
    (
      'in a dialog',
      Builder(
        builder: (context) =>
            Button('Open', onPressed: () => _openModal(context)),
      ),
      'Open',
    ),
    (
      'in a pop-up',
      Popover(
        anchor: (_, popover) => Button('Open', onPressed: popover.toggle),
        content: (_, _) => const SizedBox(width: 300, child: _Note()),
      ),
      'Open',
    ),
    (
      'in a selection area of its own',
      const TextSelectionArea(child: _Note()),
      null,
    ),
  ]) {
    testWidgets('↑ and ↓ go from line to line in a field $name, and Shift '
        'selects', (tester) async {
      await _pump(tester, child);
      if (open != null) await _click(tester, find.text(open));
      await _click(tester, _field);
      await _putCaret(tester, 11);
      await _key(tester, LogicalKeyboardKey.arrowUp);
      expect(_caret(tester), (3, 3));
      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(_caret(tester), (11, 11));
      await _shiftAnd(tester, LogicalKeyboardKey.arrowUp);
      expect(_caret(tester), (11, 3));
      await _shiftAnd(tester, LogicalKeyboardKey.arrowDown);
      expect(_caret(tester), (11, 11));
      expect(_selected(tester), isEmpty);
    }, variant: desktops);
  }

  for (final (does, make, calls, caret) in [
    ('takes ↑', _AppAction.new, 1, 11),
    ('hands ↑ back', () => _AppAction(handsBack: true), 1, 3),
    ('is turned off', () => _AppAction(enabled: false), 0, 11),
  ]) {
    for (final (name, child, selectableText) in [
      ('a field', const _Note(), true),
      (
        'a field in an area of its own',
        const TextSelectionArea(child: _Note()),
        true,
      ),
      ('a field on a page whose text is not selected', const _Note(), false),
    ]) {
      testWidgets('an app\'s own action above the scope that $does does so in '
          '$name', (tester) async {
        final action = make();
        await _pump(
          tester,
          child,
          selectableText: selectableText,
          appActions: {ExtendSelectionVerticallyToAdjacentLineIntent: action},
        );
        await _click(tester, _field);
        await _putCaret(tester, 11);
        await _key(tester, LogicalKeyboardKey.arrowUp);
        expect(action.calls, List.filled(calls, tester.widget(_field)));
        expect(_caret(tester), (caret, caret));
      }, variant: desktops);
    }
  }

  testWidgets('an app\'s own action above the scope can leave the key to the '
      'system', (tester) async {
    await _pump(
      tester,
      const _Note(),
      appActions: {
        ExtendSelectionVerticallyToAdjacentLineIntent: DoNothingAction(
          consumesKey: false,
        ),
      },
    );
    await _click(tester, _field);
    expect(await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp), isFalse);
    // Not macOS, whose own text system gets every key of a field first.
  }, variant: const TargetPlatformVariant({.linux, .windows}));

  group('with text selected on the page', () {
    for (final (name, focused) in [
      ('on the page', false),
      ('on a button', true),
    ]) {
      testWidgets('Shift+↓ and Shift+↑ grow it with the keyboard $name', (
        tester,
      ) async {
        final button = FocusNode();
        addTearDown(button.dispose);
        await _pump(
          tester,
          Button('Print', focusNode: button, onPressed: () {}),
        );
        await _select(tester, 'Order 1042 shipped');
        if (focused) {
          button.requestFocus();
          await tester.pumpAndSettle();
        }
        await _shiftAnd(tester, LogicalKeyboardKey.arrowDown);
        await _shiftAnd(tester, LogicalKeyboardKey.arrowDown);
        expect(_selected(tester), [
          'Order 1042 shipped',
          'Two parcels',
          'Three',
        ]);
        await _shiftAnd(tester, LogicalKeyboardKey.arrowUp);
        expect(_selected(tester), ['Order 1042 shipped', 'Two p']);
        // Alone, an arrow is no key of a selection.
        await _key(tester, LogicalKeyboardKey.arrowDown);
        expect(_selected(tester), ['Order 1042 shipped', 'Two p']);
        expect(button.hasPrimaryFocus, focused);
      }, variant: desktops);
    }

    testWidgets('Shift+↓ grows it in an area inside the page\'s, with the '
        'keyboard on a button', (tester) async {
      final button = FocusNode();
      addTearDown(button.dispose);
      await _pump(
        tester,
        TextSelectionArea(
          child: Column(
            crossAxisAlignment: .start,
            children: [
              const Text('Label printed'),
              const Text('Label pasted'),
              Button('Print', focusNode: button, onPressed: () {}),
            ],
          ),
        ),
      );
      final box = tester.getRect(find.text('Label printed'));
      await tester.tapAt(box.centerLeft + const Offset(1, 0), kind: .mouse);
      await tester.pump(kDoubleTapTimeout);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.tapAt(
        box.centerLeft + Offset(box.width * 5 / 13, 0),
        kind: .mouse,
      );
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      button.requestFocus();
      await tester.pumpAndSettle();
      expect(_selected(tester), ['Label']);
      await _shiftAnd(tester, LogicalKeyboardKey.arrowDown);
      expect(_selected(tester), ['Label printed', 'Label']);
    }, variant: desktops);

    testWidgets('Shift+↓ in a field leaves it as it is', (tester) async {
      await _pump(tester, const _Note());
      await _select(tester, 'Order 1042 shipped');
      tester.widget<EditableText>(_field).focusNode.requestFocus();
      await tester.pumpAndSettle();
      await _putCaret(tester, 3);
      await _shiftAnd(tester, LogicalKeyboardKey.arrowDown);
      expect(_caret(tester), (3, 11));
      expect(_selected(tester), ['Order']);
    }, variant: desktops);
  });

  group('the arrows a field has of its own stay its own:', () {
    testWidgets('a number steps', (tester) async {
      num? value = 5;
      await _pump(
        tester,
        StatefulBuilder(
          builder: (context, setState) => NumberBody(
            value: value,
            onChanged: (next) => setState(() => value = next),
          ),
        ),
      );
      await _click(tester, _field);
      await _key(tester, LogicalKeyboardKey.arrowUp);
      expect(value, 6);
      await _shiftAnd(tester, LogicalKeyboardKey.arrowDown);
      expect(value, -4);
    }, variant: desktops);

    testWidgets('the list of names moves', (tester) async {
      await _pump(tester, const _Mention());
      await _click(tester, _field);
      await tester.enterText(_field, '@');
      await tester.pumpAndSettle();
      expect(find.text('Grace Hopper'), findsOneWidget);
      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(_caret(tester), (1, 1));
      await _key(tester, LogicalKeyboardKey.enter);
      expect(_text(tester).text, contains('Grace Hopper'));
    }, variant: desktops);

    testWidgets('a menu\'s search box moves over the matches', (tester) async {
      String? chosen;
      await _pump(
        tester,
        Menu(
          search: const MenuSearch(),
          entries: [
            for (final name in ['Print label', 'Print slip', 'Archive'])
              MenuItem(name, onSelect: () => chosen = name),
          ],
          builder: (context, menu) => Button('Open', onPressed: menu.toggle),
        ),
      );
      await _click(tester, find.text('Open'));
      await tester.enterText(_field, 'print');
      await tester.pumpAndSettle();
      if (defaultTargetPlatform == .macOS) {
        // The menu leaves these two to the box.
        await _key(
          tester,
          LogicalKeyboardKey.keyP,
          held: const [LogicalKeyboardKey.controlLeft],
        );
        expect(_caret(tester), (0, 0));
        await _key(
          tester,
          LogicalKeyboardKey.keyN,
          held: const [LogicalKeyboardKey.controlLeft],
        );
      }
      expect(_caret(tester), (5, 5));
      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(_caret(tester), (5, 5));
      await _key(tester, LogicalKeyboardKey.enter);
      expect(chosen, 'Print slip');
    }, variant: desktops);
  });

  testWidgets('under Flutter\'s SelectionArea ↑ throws in a field', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SelectionArea(child: Material(child: _FlutterField())),
      ),
    );
    await _click(tester, _field);
    await _putCaret(tester, 11);
    await _key(tester, LogicalKeyboardKey.arrowUp);
    final thrown = tester.takeException();
    // Skipped, not failed: the kit's oldest Flutter may still have the fault
    // when the latest has none, and CI runs this on both.
    if (thrown == null) {
      markTestSkipped(
        'This Flutter has mended '
        'https://github.com/flutter/flutter/issues/192844. Once the oldest '
        'one the kit admits skips this test too, it can go, with _LineKeys in '
        'text_selection_area.dart.',
      );
      return;
    }
    expect(thrown, isA<TypeError>());
  }, variant: TargetPlatformVariant.only(.macOS));
}

/// A field of Flutter's own, with the same two lines.
class _FlutterField extends StatefulWidget {
  const _FlutterField();

  @override
  State<_FlutterField> createState() => _FlutterFieldState();
}

class _FlutterFieldState extends State<_FlutterField> {
  final _controller = TextEditingController(text: _note);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      TextField(controller: _controller, maxLines: 4);
}
