import 'dart:async';
import 'dart:io';

import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _text = 'Half a note';

/// What a field may be left with: the cursor within its text, and part of
/// its text selected, backwards too.
const _selections = <String, TextSelection>{
  'the cursor within the text': TextSelection.collapsed(offset: 4),
  'part of the text selected': TextSelection(baseOffset: 5, extentOffset: 9),
  'part selected backwards': TextSelection(baseOffset: 9, extentOffset: 5),
};

const _all = TextSelection(baseOffset: 0, extentOffset: _text.length);

/// Each way the kit opens a pop-up over a page, by name.
final _openers =
    <String, Future<void> Function(BuildContext context, Widget body)>{
      'showModal': (context, body) =>
          showModal<void>(context, builder: (_) => Modal(body: body)),
      'showSideSheet': (context, body) =>
          showSideSheet<void>(context, builder: (_) => SideSheet(child: body)),
      'ModalAnchor.show': (context, body) =>
          ModalAnchor.of(context).show<void>(builder: (_) => Modal(body: body)),
      'ModalAnchor.showSheet': (context, body) =>
          ModalAnchor.of(context)
              .showSheet<void>(builder: (_) => SideSheet(child: body)),
    };

/// The fields that are no [InputField], by name, each to hold [_digits].
final _kinds = <String, Widget Function()>{
  'Field': () => Field(LocalScope().text('note'), label: 'Note'),
  'TextBody': () => TextBody(onChanged: (_) {}),
  'NumberBody': () => NumberBody(onChanged: (_) {}),
  'MaskedBody': () => MaskedBody(mask: '####', onChanged: (_) {}),
  'MaskedBody with a ghost': () =>
      MaskedBody(mask: '####', ghostMask: true, onChanged: (_) {}),
  'TagsBody': () => TagsBody(onChanged: (_) {}),
  'KeyValueBody': () =>
      KeyValueBody(value: const {'1': '2'}, onChanged: (_) {}),
  'MentionField': () => const MentionField(candidates: []),
  'SearchField': () => SearchField(onChanged: (_) {}),
  'PasswordField': () => PasswordField(onChanged: (_) {}),
};

const _digits = '246';

/// A field with the keyboard, and the context it is built in.
class const _Form({required final ValueChanged<BuildContext> onContext})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    onContext(context);
    return const InputField(label: 'Note', autofocus: true);
  }
}

Future<void> _pump(WidgetTester tester, Widget body) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(defaultTokens),
      home: AdminScope(child: Scaffold(body: body)),
    ),
  );
  await tester.pumpAndSettle();
}

EditableTextState _field(WidgetTester tester, [String label = 'Note']) =>
    tester.state(
      find.descendant(
        of: find.byWidgetPredicate((w) => w is InputField && w.label == label),
        matching: find.byType(EditableText),
      ),
    );

/// Leaves the field labelled [label], which has the keyboard, with [_text]
/// and [selection] in it.
Future<void> _type(
  WidgetTester tester,
  TextSelection selection, [
  String label = 'Note',
]) async {
  expect(_field(tester, label).widget.focusNode.hasPrimaryFocus, isTrue);
  tester.testTextInput.updateEditingValue(
    TextEditingValue(text: _text, selection: selection),
  );
  await tester.pumpAndSettle();
  expect(_field(tester, label).textEditingValue.selection, selection);
}

/// That the field labelled [label] has the keyboard back, with [_text] and
/// [selection] in it.
void _expectBack(
  WidgetTester tester,
  TextSelection selection, [
  String label = 'Note',
]) {
  final field = _field(tester, label);
  expect(field.widget.focusNode.hasPrimaryFocus, isTrue);
  expect(field.textEditingValue.text, _text);
  expect(field.textEditingValue.selection, selection);
}

/// Asks a question over [editable], which has the keyboard, with the cursor
/// within the [_digits] typed in it, and answers it.
Future<void> _question(WidgetTester tester, Finder editable) async {
  const value = TextEditingValue(
    text: _digits,
    selection: TextSelection.collapsed(offset: 1),
  );
  EditableTextState field() => tester.state(editable);
  expect(field().widget.focusNode.hasPrimaryFocus, isTrue);
  tester.testTextInput.updateEditingValue(value);
  await tester.pumpAndSettle();
  unawaited(
    showConfirmDialog(
      tester.element(editable),
      title: 'Leave?',
      message: 'It is not saved.',
    ),
  );
  await tester.pumpAndSettle();
  expect(find.text('Leave?'), findsOneWidget);
  expect(field().widget.focusNode.hasFocus, isFalse);

  await _press(tester, LogicalKeyboardKey.escape);
  expect(find.text('Leave?'), findsNothing);
  expect(field().widget.focusNode.hasPrimaryFocus, isTrue);
  expect(field().textEditingValue, value);
}

Future<void> _press(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

Future<void> _shiftTab(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.pumpAndSettle();
}

/// A test on a desktop, where a one-line field selects all of its text as it
/// takes the keyboard.
void _desktop(String description, WidgetTesterCallback callback) => testWidgets(
  description,
  callback,
  variant: TargetPlatformVariant.only(TargetPlatform.macOS),
);

void main() {
  for (final MapEntry(key: left, value: selection) in _selections.entries) {
    group('left with $left, a field of', () {
      _desktop('a page comes back from a question as it was', (tester) async {
        late BuildContext page;
        await _pump(tester, _Form(onContext: (context) => page = context));
        await _type(tester, selection);
        unawaited(
          showConfirmDialog(page, title: 'Leave?', message: 'It is not saved.'),
        );
        await tester.pumpAndSettle();
        expect(find.text('Leave?'), findsOneWidget);

        await _press(tester, LogicalKeyboardKey.escape);
        expect(find.text('Leave?'), findsNothing);
        _expectBack(tester, selection);
      });

      for (final MapEntry(key: name, value: open) in _openers.entries) {
        _desktop('a page comes back from $name as it was', (tester) async {
          late BuildContext page;
          await _pump(tester, _Form(onContext: (context) => page = context));
          await _type(tester, selection);
          unawaited(open(page, const InputField(label: 'Over')));
          await tester.pumpAndSettle();
          await _press(tester, LogicalKeyboardKey.tab);
          expect(_field(tester, 'Over').widget.focusNode.hasFocus, isTrue);

          await _press(tester, LogicalKeyboardKey.escape);
          expect(find.text('Over'), findsNothing);
          _expectBack(tester, selection);
        });

        _desktop('$name comes back from a question as it was', (tester) async {
          late BuildContext page;
          late BuildContext popUp;
          await _pump(
            tester,
            Builder(
              builder: (context) {
                page = context;
                return const SizedBox.expand();
              },
            ),
          );
          unawaited(open(page, _Form(onContext: (context) => popUp = context)));
          await tester.pumpAndSettle();
          await _type(tester, selection);
          unawaited(
            showConfirmDialog(
              popUp,
              title: 'Discard?',
              message: 'It is not saved.',
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('Discard?'), findsOneWidget);

          await _press(tester, LogicalKeyboardKey.escape);
          expect(find.text('Discard?'), findsNothing);
          _expectBack(tester, selection);
        });
      }

      _desktop('a page comes back from its context menu as it was', (
        tester,
      ) async {
        await _pump(
          tester,
          ContextMenuRegion(
            entries: (_) => [MenuItem('Archive', onSelect: () {})],
            child: _Form(onContext: (_) {}),
          ),
        );
        await _type(tester, selection);
        await _press(tester, LogicalKeyboardKey.contextMenu);
        expect(find.text('Archive'), findsOneWidget);
        expect(_field(tester).widget.focusNode.hasFocus, isFalse);

        await _press(tester, LogicalKeyboardKey.escape);
        expect(find.text('Archive'), findsNothing);
        _expectBack(tester, selection);
      });

      _desktop('a page comes back from a popover on it as it was', (
        tester,
      ) async {
        final inside = FocusNode();
        addTearDown(inside.dispose);
        late PopoverController popover;
        await _pump(
          tester,
          Popover(
            anchor: (context, controller) {
              popover = controller;
              return _Form(onContext: (_) {});
            },
            content: (context, controller) =>
                Button('Inside', focusNode: inside, onPressed: () {}),
          ),
        );
        await _type(tester, selection);
        popover.open();
        await tester.pumpAndSettle();
        inside.requestFocus();
        await tester.pumpAndSettle();
        expect(_field(tester).widget.focusNode.hasFocus, isFalse);

        await _press(tester, LogicalKeyboardKey.escape);
        expect(find.text('Inside'), findsNothing);
        _expectBack(tester, selection);
      });

      _desktop('a page comes back from another window as it was', (
        tester,
      ) async {
        FocusManager.instance.listenToApplicationLifecycleChangesIfSupported();
        await _pump(tester, _Form(onContext: (_) {}));
        await _type(tester, selection);
        for (final state in [
          AppLifecycleState.inactive,
          AppLifecycleState.resumed,
        ]) {
          tester.binding.handleAppLifecycleStateChanged(state);
          await tester.pumpAndSettle();
          expect(
            _field(tester).widget.focusNode.hasFocus,
            state == AppLifecycleState.resumed,
          );
        }
        _expectBack(tester, selection);
      });

      _desktop('a page comes back as it was from a question left for another '
          'window', (tester) async {
        FocusManager.instance.listenToApplicationLifecycleChangesIfSupported();
        late BuildContext page;
        await _pump(tester, _Form(onContext: (context) => page = context));
        await _type(tester, selection);
        unawaited(
          showConfirmDialog(page, title: 'Leave?', message: 'Unsaved.'),
        );
        await tester.pumpAndSettle();
        for (final state in [
          AppLifecycleState.inactive,
          AppLifecycleState.resumed,
        ]) {
          tester.binding.handleAppLifecycleStateChanged(state);
          await tester.pumpAndSettle();
        }
        await _press(tester, LogicalKeyboardKey.escape);
        expect(find.text('Leave?'), findsNothing);
        _expectBack(tester, selection);
      });
    });
  }

  group('all of the text is selected as', () {
    const cursor = TextSelection.collapsed(offset: 4);

    _desktop('Tab enters the field', (tester) async {
      await _pump(
        tester,
        Column(
          children: [
            _Form(onContext: (_) {}),
            const InputField(label: 'Next'),
          ],
        ),
      );
      await _type(tester, cursor);
      await _press(tester, LogicalKeyboardKey.tab);
      expect(_field(tester, 'Next').widget.focusNode.hasFocus, isTrue);
      await _shiftTab(tester);
      _expectBack(tester, _all);
    });

    _desktop('Tab enters the field after a dialog has closed over it', (
      tester,
    ) async {
      late BuildContext page;
      await _pump(
        tester,
        Column(
          children: [
            _Form(onContext: (context) => page = context),
            const InputField(label: 'Next'),
          ],
        ),
      );
      await _type(tester, cursor);
      unawaited(showConfirmDialog(page, title: 'Leave?', message: 'Unsaved.'));
      await tester.pumpAndSettle();
      await _press(tester, LogicalKeyboardKey.escape);
      _expectBack(tester, cursor);

      await _press(tester, LogicalKeyboardKey.tab);
      expect(_field(tester, 'Next').widget.focusNode.hasFocus, isTrue);
      await _shiftTab(tester);
      _expectBack(tester, _all);
    });

    _desktop('Tab enters the field once a dialog has handed the keyboard to '
        'another', (tester) async {
      final next = FocusNode();
      addTearDown(next.dispose);
      late BuildContext page;
      await _pump(
        tester,
        Column(
          children: [
            _Form(onContext: (context) => page = context),
            InputField(label: 'Next', focusNode: next),
          ],
        ),
      );
      await _type(tester, cursor);
      unawaited(
        showConfirmDialog(
          page,
          title: 'Go on?',
          message: 'To the next field.',
        ).then((_) => next.requestFocus()),
      );
      await tester.pumpAndSettle();
      await _press(tester, LogicalKeyboardKey.escape);
      expect(next.hasFocus, isTrue);

      await _shiftTab(tester);
      _expectBack(tester, _all);
    });

    _desktop('Tab comes back to the field from a popover it had gone into', (
      tester,
    ) async {
      late PopoverController popover;
      await _pump(
        tester,
        Popover(
          autofocus: false,
          closeOnFocusOut: false,
          anchor: (context, controller) {
            popover = controller;
            return _Form(onContext: (_) {});
          },
          content: (context, controller) => Button('Inside', onPressed: () {}),
        ),
      );
      popover.open();
      await tester.pumpAndSettle();
      await _type(tester, cursor);
      await _press(tester, LogicalKeyboardKey.tab);
      expect(find.text('Inside'), findsOneWidget);
      expect(_field(tester).widget.focusNode.hasFocus, isFalse);

      await _shiftTab(tester);
      _expectBack(tester, _all);
    });
  });

  for (final (how, back) in [
    // Tab released outside the window: Flutter still has it down.
    (
      'a click, Tab never released',
      (WidgetTester tester) async {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();
        expect(_field(tester, 'Next').widget.focusNode.hasFocus, isTrue);
        await tester.tap(find.byType(EditableText).first);
      },
    ),
    (
      'Tab',
      (WidgetTester tester) async {
        await _press(tester, LogicalKeyboardKey.tab);
        expect(_field(tester, 'Next').widget.focusNode.hasFocus, isTrue);
        await _shiftTab(tester);
      },
    ),
  ]) {
    _desktop('a field left with Tab and entered again with $how comes back '
        'from a dialog as it was', (tester) async {
      const cursor = TextSelection.collapsed(offset: 4);
      late BuildContext page;
      await _pump(
        tester,
        Column(
          children: [
            _Form(onContext: (context) => page = context),
            const InputField(label: 'Next'),
          ],
        ),
      );
      await back(tester);
      await tester.pumpAndSettle();
      await _type(tester, cursor);
      unawaited(showConfirmDialog(page, title: 'Leave?', message: 'Unsaved.'));
      await tester.pumpAndSettle();
      await _press(tester, LogicalKeyboardKey.escape);
      expect(find.text('Leave?'), findsNothing);
      _expectBack(tester, cursor);
    });
  }

  _desktop('a field whose text was replaced under a dialog comes back with '
      'the cursor after it', (tester) async {
    final controller = TextEditingController(text: _text);
    addTearDown(controller.dispose);
    late BuildContext page;
    await _pump(
      tester,
      Builder(
        builder: (context) {
          page = context;
          return InputField(
            label: 'Note',
            controller: controller,
            autofocus: true,
          );
        },
      ),
    );
    unawaited(showConfirmDialog(page, title: 'Reset?', message: 'To a draft.'));
    await tester.pumpAndSettle();
    controller.text = 'Draft';
    await _press(tester, LogicalKeyboardKey.escape);
    expect(_field(tester).widget.focusNode.hasPrimaryFocus, isTrue);
    expect(
      controller.value,
      const TextEditingValue(
        text: 'Draft',
        selection: TextSelection.collapsed(offset: 5),
      ),
    );
  });

  group('a field comes back from a question as it was:', () {
    for (final MapEntry(key: name, value: build) in _kinds.entries) {
      _desktop(name, (tester) async {
        await _pump(tester, build());
        final editable = find.byType(EditableText).first;
        await tester.tap(editable);
        await tester.pumpAndSettle();
        await _question(tester, editable);
      });
    }

    _desktop("a table's cell editor", (tester) async {
      await _pump(
        tester,
        CollectionTable<String>(
          rows: const ['Alpha'],
          rowKey: (row) => row,
          columns: [
            TableColumn(
              id: 'name',
              label: 'Name',
              cell: Text.new,
              editBuilder: (row, session) => TableTextEditor(
                session: session,
                value: row,
                onCommit: (_) {},
              ),
            ),
          ],
        ),
      );
      await _press(tester, LogicalKeyboardKey.tab);
      await _press(tester, LogicalKeyboardKey.f2);
      await _question(tester, find.byType(EditableText));
    });
  });

  test('every one-line text field of the kit keeps its selection', () {
    // The value of `selectAllOnFocus` is KeptSelection's to give, or false in
    // a search box that opens on what was typed outside it.
    const others = {
      // Many lines, which never select all.
      'lib/src/fields/ui/code_body.dart',
      // A part of a date, always to be typed over.
      'lib/src/fields/ui/date_body.dart',
      // Reads a default of a field it does not show.
      'lib/src/common/ui/field_menu_region.dart',
    };
    final field = RegExp(r'(?<!\w)(TextField|TextFormField|EditableText)\(');
    final kept = RegExp(
      r'KeptSelection\(\s*builder: \(context, (selectAllOnFocus|_)\) => '
      r'TextField\(',
    );
    final given = RegExp('selectAllOnFocus: (selectAllOnFocus|false),');
    for (final file in Directory(
      'lib',
    ).listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart') || others.contains(file.path)) continue;
      final code = file.readAsStringSync().replaceAll(RegExp('//.*'), '');
      final fields = field.allMatches(code).length;
      expect(
        (kept.allMatches(code).length, given.allMatches(code).length),
        (fields, fields),
        reason: '${file.path}: build it in a KeptSelection',
      );
    }
  });
}
