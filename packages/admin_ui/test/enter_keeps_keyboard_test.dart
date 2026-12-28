import 'dart:io';

import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _desktop = TargetPlatformVariant({
  TargetPlatform.macOS,
  TargetPlatform.windows,
});

const _phones = TargetPlatformVariant({
  TargetPlatform.android,
  TargetPlatform.iOS,
});

/// Every field of the kit that holds one line and is no pop-up's search box,
/// by name, each to be given digits.
final _fields = <String, Widget Function()>{
  'InputField': () => const InputField(label: 'Name'),
  'SearchField': () => SearchField(onChanged: (_) {}),
  'PasswordField': () => PasswordField(onChanged: (_) {}),
  'Field': () => Field(LocalScope().text('name'), label: 'Name'),
  'TextBody': () => TextBody(onChanged: (_) {}),
  'NumberBody': () => NumberBody(onChanged: (_) {}),
  'MaskedBody': () => MaskedBody(mask: '####', onChanged: (_) {}),
  'the key of a KeyValueBody': () =>
      KeyValueBody(value: const {'1': '2'}, onChanged: (_) {}),
  'the value of a KeyValueBody': () =>
      KeyValueBody(value: const {'1': '2'}, onChanged: (_) {}),
  'TranslatableField': () => TranslatableField(
    label: 'Name',
    locales: const [LocaleInfo(code: 'en', status: LocaleStatus.source)],
    sourceLocale: 'en',
    activeLocale: 'en',
    visibleLocales: const {'en'},
    values: const {'en': ''},
    onChanged: (_, _) {},
    onActiveLocaleChanged: (_) {},
    onVisibleLocalesChanged: (_) {},
  ),
};

Future<void> _pump(
  WidgetTester tester,
  Widget body, {
  VoidCallback? onTop,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(defaultTokens),
      home: AdminScope(
        child: Scaffold(
          body: Column(
            children: [
              Button('Top', onPressed: onTop ?? () {}),
              body,
              Button('After', onPressed: () {}),
            ],
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _key(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

/// Enter as an engine delivers it to a text field: the key, then, as nothing
/// took it, the [action] of the field.
Future<void> _enter(
  WidgetTester tester, [
  TextInputAction action = TextInputAction.done,
]) async {
  final handled = await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  if (!handled) await tester.testTextInput.receiveAction(action);
  // Not until it settles: a form's spinner never does.
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

FocusNode _node(WidgetTester tester, Finder editable) =>
    tester.widget<EditableText>(editable).focusNode;

/// Asks the keyboard for [node] as it is built.
class const _Asks(final FocusNode node) extends StatefulWidget {
  @override
  State<_Asks> createState() => _AsksState();
}

class _AsksState extends State<_Asks> {
  @override
  void initState() {
    super.initState();
    widget.node.requestFocus();
  }

  @override
  Widget build(BuildContext context) => const SizedBox();
}

/// Whether the button [label] has the keyboard.
bool _on(WidgetTester tester, String label) =>
    Focus.of(tester.element(find.text(label))).hasPrimaryFocus;

void main() {
  for (final MapEntry(key: name, value: make) in _fields.entries) {
    final at = name.startsWith('the value') ? 1 : 0;
    testWidgets('Enter leaves the keyboard in $name, and Tab goes on from '
        'there', (tester) async {
      await _pump(tester, make());
      final editable = find.byType(EditableText).at(at);
      await tester.tap(editable, kind: PointerDeviceKind.mouse);
      await tester.pump();
      tester.testTextInput.enterText('12');
      await tester.pump();

      await _enter(tester);
      expect(_node(tester, editable).hasPrimaryFocus, isTrue);
      expect(tester.testTextInput.hasAnyClients, isTrue);
      tester.testTextInput.enterText('123');
      await tester.pump();
      final text = tester.widget<EditableText>(editable).controller.text;
      expect(text.replaceAll(',', ''), '123', reason: 'typed after Enter');

      await _key(tester, LogicalKeyboardKey.tab);
      expect(_node(tester, editable).hasFocus, isFalse);
      expect(_on(tester, 'Top'), isFalse);
    }, variant: _desktop);

    testWidgets('done closes the keyboard of a phone in $name', (tester) async {
      await _pump(tester, make());
      final editable = find.byType(EditableText).at(at);
      await tester.tap(editable);
      await tester.pump();
      expect(tester.testTextInput.isVisible, isTrue);
      tester.testTextInput.enterText('12');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(_node(tester, editable).hasFocus, isFalse);
      expect(tester.testTextInput.isVisible, isFalse);
    }, variant: _phones);
  }

  testWidgets('nothing that listens hears the keyboard move on Enter', (
    tester,
  ) async {
    final node = FocusNode();
    addTearDown(node.dispose);
    await _pump(tester, InputField(label: 'Name', focusNode: node));
    await tester.tap(find.byType(EditableText), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(node.hasPrimaryFocus, isTrue);
    var moves = 0;
    void moved() => moves++;
    node.addListener(moved);
    FocusManager.instance.addListener(moved);
    tester.testTextInput.log.clear();
    await _enter(tester);
    FocusManager.instance.removeListener(moved);
    expect(moves, 0);
    expect(node.hasPrimaryFocus, isTrue);
    expect(
      tester.testTextInput.log.map((call) => call.method),
      isNot(
        anyOf(contains('TextInput.clearClient'), contains('TextInput.hide')),
      ),
      reason: 'an input method stays where it is',
    );
  }, variant: _desktop);

  group('Enter in a field that is then', () {
    /// Goes from the button before the field [make] builds into its text,
    /// presses Enter in it, and holds it down as [then] happens; and then
    /// presses it again.
    Future<void> press(
      WidgetTester tester,
      Widget Function() make,
      VoidCallback then, {
      int at = 0,
    }) async {
      var tops = 0;
      late StateSetter update;
      await _pump(
        tester,
        StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            return make();
          },
        ),
        onTop: () => tops++,
      );
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_on(tester, 'Top'), isTrue);
      final editable = find.byType(EditableText).at(at);
      await tester.tap(editable, kind: PointerDeviceKind.mouse);
      await tester.pump();
      expect(_node(tester, editable).hasPrimaryFocus, isTrue);
      if (!await tester.sendKeyDownEvent(LogicalKeyboardKey.enter)) {
        await tester.testTextInput.receiveAction(TextInputAction.done);
      }
      update(then);
      await tester.pumpAndSettle();
      expect(tester.testTextInput.hasAnyClients, isFalse);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(tops, 0, reason: 'the button used before is not pressed');
    }

    for (final MapEntry(key: name, value: make) in {
      ..._fields,
      'TagsBody': () => TagsBody(onChanged: (_) {}),
      'MentionField': () => const MentionField(candidates: [], maxLines: 1),
    }.entries) {
      testWidgets('disabled presses nothing else: $name', (tester) async {
        var enabled = true;
        await press(
          tester,
          () => FieldStateScope(enabled: enabled, child: make()),
          () => enabled = false,
          at: name.startsWith('the value') ? 1 : 0,
        );
      }, variant: _desktop);
    }

    testWidgets('disabled as its form is submitted presses nothing else', (
      tester,
    ) async {
      var tops = 0;
      final submitted = <(String, String)>[];
      await _pump(
        tester,
        StatefulBuilder(
          builder: (context, setState) => ChangePasswordForm(
            submitting: submitted.isNotEmpty,
            onSubmit: (current, password) =>
                setState(() => submitted.add((current, password))),
          ),
        ),
        onTop: () => tops++,
      );
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.tab);
      for (final (text, action) in [
        ('before', TextInputAction.next),
        ('long enough', TextInputAction.next),
        ('long enough', TextInputAction.done),
      ]) {
        expect(tester.testTextInput.hasAnyClients, isTrue);
        tester.testTextInput.enterText(text);
        await _enter(tester, action);
      }
      expect(submitted, [('before', 'long enough')]);
      expect(tester.testTextInput.hasAnyClients, isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(tops, 0);
    }, variant: _desktop);

    testWidgets('disabled under a dialog presses nothing else once it closes', (
      tester,
    ) async {
      var tops = 0;
      var enabled = true;
      late StateSetter update;
      late BuildContext page;
      await _pump(
        tester,
        StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            page = context;
            return InputField(label: 'Name', enabled: enabled);
          },
        ),
        onTop: () => tops++,
      );
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.tab);
      await _enter(tester);
      showModal<void>(
        page,
        builder: (context) =>
            const Modal(body: InputField(label: 'Why', autofocus: true)),
      ).ignore();
      await tester.pumpAndSettle();
      final why = find.byType(EditableText).last;
      expect(_node(tester, why).hasPrimaryFocus, isTrue);
      update(() => enabled = false);
      await tester.pumpAndSettle();
      expect(_node(tester, why).hasPrimaryFocus, isTrue);
      Navigator.pop(tester.element(why));
      await tester.pumpAndSettle();
      expect(_on(tester, 'Top'), isFalse);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(tops, 0);
    }, variant: _desktop);

    testWidgets('taken from the page presses nothing else', (tester) async {
      var editing = true;
      await press(
        tester,
        () => editing ? const InputField(label: 'Name') : const Text('Name'),
        () => editing = false,
      );
    }, variant: _desktop);

    testWidgets('taken from the page with what hears its keys presses nothing '
        'else', (tester) async {
      var editing = true;
      await press(
        tester,
        () => editing
            ? CallbackShortcuts(
                bindings: {
                  const SingleActivator(LogicalKeyboardKey.escape): () {},
                },
                child: const InputField(label: 'Name'),
              )
            : const Text('Name'),
        () => editing = false,
      );
    }, variant: _desktop);

    testWidgets('taken from the page by what a dialog asks presses nothing '
        'else', (tester) async {
      for (final disabled in [true, false]) {
        await tester.pumpWidget(const SizedBox());
        var tops = 0;
        var editing = true;
        await _pump(
          tester,
          StatefulBuilder(
            builder: (context, setState) => editing || disabled
                ? InputField(
                    label: 'Name',
                    enabled: editing,
                    onSubmitted: (_) => showConfirmDialog(
                      context,
                      title: 'Rename it?',
                      message: 'Its links change.',
                      confirmLabel: 'Yes',
                      onConfirm: () async {
                        setState(() => editing = false);
                        await Future<void>.delayed(const Duration(seconds: 1));
                      },
                    ),
                  )
                : const Text('Name'),
          ),
          onTop: () => tops++,
        );
        await _key(tester, LogicalKeyboardKey.tab);
        await _key(tester, LogicalKeyboardKey.tab);
        await _enter(tester);
        await _key(tester, LogicalKeyboardKey.tab);
        expect(_on(tester, 'Yes'), isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('Yes'), findsOneWidget, reason: 'still saving');
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();
        expect(find.text('Yes'), findsNothing);
        await _key(tester, LogicalKeyboardKey.enter);
        expect(tops, 0, reason: disabled ? 'disabled' : 'taken away');
      }
    }, variant: _desktop);

    testWidgets('taken from a popover presses nothing else in it', (
      tester,
    ) async {
      var removed = 0;
      var editing = true;
      await _pump(
        tester,
        Popover(
          anchor: (context, popover) =>
              Button('Open', expanded: popover.isOpen, onPressed: popover.open),
          content: (context, _) => StatefulBuilder(
            builder: (context, setState) => SizedBox(
              width: 300,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Button('Remove', onPressed: () => removed++),
                  if (editing)
                    InputField(
                      label: 'Name',
                      onSubmitted: (_) => setState(() => editing = false),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      Focus.of(tester.element(find.text('Remove'))).requestFocus();
      await tester.pump();
      await _key(tester, LogicalKeyboardKey.tab);
      expect(tester.testTextInput.hasAnyClients, isTrue);
      await _enter(tester);
      expect(editing, isFalse);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(removed, 0);
    }, variant: _desktop);

    for (final granularity in [
      DateGranularity.date,
      DateGranularity.dateTime,
    ]) {
      testWidgets('taken from the page with the date it is a cell of presses '
          'nothing else: ${granularity.name}', (tester) async {
        var tops = 0;
        var editing = true;
        late StateSetter update;
        await _pump(
          tester,
          StatefulBuilder(
            builder: (context, setState) {
              update = setState;
              return editing
                  ? DateBody(
                      value: DateTime(2026, 6, 18, 9, 30),
                      granularity: granularity,
                      onChanged: (_) {},
                    )
                  : const Text('18 June');
            },
          ),
          onTop: () => tops++,
        );
        await _key(tester, LogicalKeyboardKey.tab);
        await tester.tap(find.byType(DateBody), kind: PointerDeviceKind.mouse);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byType(EditableText).first,
          kind: PointerDeviceKind.mouse,
        );
        await tester.pump();
        await _enter(tester);
        expect(tester.testTextInput.hasAnyClients, isTrue);
        update(() => editing = false);
        await tester.pumpAndSettle();
        await _key(tester, LogicalKeyboardKey.enter);
        expect(tops, 0);
      }, variant: _desktop);
    }

    testWidgets('moved on the page keeps the keyboard', (tester) async {
      final key = GlobalKey();
      var wide = true;
      late StateSetter update;
      await _pump(
        tester,
        StatefulBuilder(
          builder: (context, setState) {
            update = setState;
            final field = InputField(key: key, label: 'Name');
            return wide ? field : Center(child: field);
          },
        ),
      );
      final editable = find.byType(EditableText);
      await tester.tap(editable, kind: PointerDeviceKind.mouse);
      await _enter(tester);
      update(() => wide = false);
      await tester.pumpAndSettle();
      expect(_node(tester, editable).hasPrimaryFocus, isTrue);
      expect(tester.testTextInput.hasAnyClients, isTrue);
    }, variant: _desktop);
  });

  group('the control the app asks the keyboard for as Enter takes the field '
      'away has it:', () {
    // With keys the new control is built ahead of the field that goes, and
    // without after it.
    for (final keyed in [true, false]) {
      for (final asks in ['at once', 'as it is built', 'after the frame']) {
        testWidgets('the next step${keyed ? ', with keys' : ''}, $asks', (
          tester,
        ) async {
          final code = FocusNode();
          addTearDown(code.dispose);
          var sent = false;
          await _pump(
            tester,
            StatefulBuilder(
              builder: (context, setState) => Column(
                children: [
                  if (sent && asks == 'as it is built') _Asks(code),
                  if (sent)
                    InputField(
                      key: keyed ? const ValueKey('code') : null,
                      label: 'Code',
                      focusNode: code,
                    )
                  else
                    InputField(
                      key: keyed ? const ValueKey('email') : null,
                      label: 'Email',
                      onSubmitted: (_) {
                        setState(() => sent = true);
                        if (asks == 'at once') code.requestFocus();
                        if (asks == 'after the frame') {
                          WidgetsBinding.instance.addPostFrameCallback(
                            (_) => code.requestFocus(),
                          );
                        }
                      },
                    ),
                ],
              ),
            ),
          );
          await _key(tester, LogicalKeyboardKey.tab);
          await _key(tester, LogicalKeyboardKey.tab);
          await _enter(tester);
          expect(sent, isTrue);
          expect(code.hasPrimaryFocus, isTrue);
          expect(tester.testTextInput.hasAnyClients, isTrue);
        }, variant: _desktop);
      }

      for (final before in [true, false]) {
        testWidgets('a button ${before ? 'before' : 'after'} it'
            '${keyed ? ', with a key' : ''}', (tester) async {
          final rename = FocusNode();
          addTearDown(rename.dispose);
          var editing = true;
          await _pump(
            tester,
            StatefulBuilder(
              builder: (context, setState) {
                final button = Button(
                  'Rename',
                  focusNode: rename,
                  onPressed: () {},
                );
                return Column(
                  children: [
                    if (!editing && before) button,
                    if (editing)
                      InputField(
                        key: keyed ? const ValueKey('name') : null,
                        label: 'Name',
                        onSubmitted: (_) {
                          setState(() => editing = false);
                          rename.requestFocus();
                        },
                      ),
                    if (!editing && !before) button,
                  ],
                );
              },
            ),
          );
          await _key(tester, LogicalKeyboardKey.tab);
          await _key(tester, LogicalKeyboardKey.tab);
          await _enter(tester);
          expect(_on(tester, 'Rename'), isTrue);
        }, variant: _desktop);
      }
    }

    testWidgets('the field of the row that Enter adds to a list', (
      tester,
    ) async {
      final nodes = [FocusNode()];
      addTearDown(() {
        for (final node in nodes) {
          node.dispose();
        }
      });
      await _pump(
        tester,
        StatefulBuilder(
          builder: (context, setState) => Column(
            children: [
              // The last row is a field, and the others the text it held.
              for (final (i, node) in nodes.indexed)
                if (node == nodes.last)
                  InputField(
                    key: ValueKey(i),
                    label: 'Row $i',
                    focusNode: node,
                    onSubmitted: (_) {
                      setState(() => nodes.add(FocusNode()));
                      nodes.last.requestFocus();
                    },
                  )
                else
                  Text('Row $i', key: ValueKey('text $i')),
            ],
          ),
        ),
      );
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.tab);
      for (var i = 1; i < 4; i++) {
        await _enter(tester);
        expect(nodes, hasLength(i + 1));
        expect(nodes.last.hasPrimaryFocus, isTrue);
      }
    }, variant: _desktop);
  });

  testWidgets('a table has the keyboard back when the row of the cell that is '
      'edited goes, with no Enter', (tester) async {
    var tops = 0;
    var names = ['Alpha', 'Bravo', 'Cherry'];
    late StateSetter update;
    await _pump(
      tester,
      StatefulBuilder(
        builder: (context, setState) {
          update = setState;
          return SizedBox(
            height: 300,
            child: CollectionTable<String>(
              rows: names,
              rowKey: (name) => name,
              columns: [
                TableColumn(
                  id: 'name',
                  label: 'Name',
                  cell: Text.new,
                  editBuilder: (name, session) => TableTextEditor(
                    session: session,
                    value: name,
                    onCommit: (_) {},
                  ),
                ),
              ],
            ),
          );
        },
      ),
      onTop: () => tops++,
    );
    bool inTable() =>
        FocusManager.instance.primaryFocus?.context
            ?.findAncestorWidgetOfExactType<CollectionTable<String>>() !=
        null;
    await _key(tester, LogicalKeyboardKey.tab);
    await tester.tap(find.text('Bravo'), kind: PointerDeviceKind.mouse);
    await tester.pump(kDoubleTapTimeout);
    await _key(tester, LogicalKeyboardKey.f2);
    expect(tester.testTextInput.hasAnyClients, isTrue);
    update(() => names = ['Alpha', 'Cherry']);
    await tester.pumpAndSettle();
    expect(find.byType(EditableText), findsNothing);
    expect(inTable(), isTrue);
    await _key(tester, LogicalKeyboardKey.arrowDown);
    expect(inTable(), isTrue);
    await _key(tester, LogicalKeyboardKey.enter);
    expect(tops, 0);
  }, variant: _desktop);

  testWidgets('a shortcut of the page that swaps the field it is pressed in is '
      'heard each time', (tester) async {
    var record = 1;
    await _pump(
      tester,
      StatefulBuilder(
        builder: (context, setState) => CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.f3): () =>
                setState(() => record++),
          },
          child: Column(
            children: [
              Button('Back', onPressed: () {}),
              InputField(key: ValueKey(record), label: 'Record $record'),
            ],
          ),
        ),
      ),
    );
    for (var i = 0; i < 3; i++) {
      await _key(tester, LogicalKeyboardKey.tab);
    }
    expect(tester.testTextInput.hasAnyClients, isTrue);
    for (var i = 0; i < 3; i++) {
      await _key(tester, LogicalKeyboardKey.f3);
    }
    expect(record, 4);
  }, variant: _desktop);

  testWidgets('a field taken from the page by Escape gives the keyboard back '
      'to the button that showed it', (tester) async {
    var editing = false;
    await _pump(
      tester,
      StatefulBuilder(
        builder: (context, setState) => Column(
          children: [
            Button('Rename', onPressed: () => setState(() => editing = true)),
            if (editing)
              CallbackShortcuts(
                bindings: {
                  const SingleActivator(LogicalKeyboardKey.escape): () =>
                      setState(() => editing = false),
                },
                child: const InputField(label: 'Name'),
              ),
          ],
        ),
      ),
    );
    await _key(tester, LogicalKeyboardKey.tab);
    await _key(tester, LogicalKeyboardKey.tab);
    await _key(tester, LogicalKeyboardKey.enter);
    await _key(tester, LogicalKeyboardKey.tab);
    expect(tester.testTextInput.hasAnyClients, isTrue);
    await _key(tester, LogicalKeyboardKey.escape);
    expect(editing, isFalse);
    expect(_on(tester, 'Rename'), isTrue);
  }, variant: _desktop);

  testWidgets('Enter held down submits a field once, and a second press '
      'submits it again', (tester) async {
    final submitted = <String>[];
    await _pump(tester, InputField(label: 'Tag', onSubmitted: submitted.add));
    await tester.tap(find.byType(EditableText), kind: PointerDeviceKind.mouse);
    await tester.pump();
    tester.testTextInput.enterText('red');
    for (final send in [
      tester.sendKeyDownEvent,
      tester.sendKeyRepeatEvent,
      tester.sendKeyRepeatEvent,
    ]) {
      if (!await send(LogicalKeyboardKey.enter)) {
        await tester.testTextInput.receiveAction(TextInputAction.done);
      }
      await tester.pump();
    }
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    expect(submitted, ['red']);
    await _enter(tester);
    expect(submitted, ['red', 'red']);
  }, variant: _desktop);

  testWidgets('Enter held down in a field of many lines is its own', (
    tester,
  ) async {
    await _pump(tester, const InputField(label: 'Note', maxLines: 3));
    await tester.tap(find.byType(EditableText), kind: PointerDeviceKind.mouse);
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    expect(
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter),
      isFalse,
      reason: 'left to the platform, which types a line break',
    );
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
  }, variant: _desktop);

  testWidgets('a field is submitted once by Enter, with the keyboard still '
      'in it', (tester) async {
    final submitted = <String>[];
    await _pump(tester, SearchField(onSubmitted: submitted.add));
    await _key(tester, LogicalKeyboardKey.tab);
    await _key(tester, LogicalKeyboardKey.tab);
    tester.testTextInput.enterText('carl');
    await _enter(tester, TextInputAction.search);
    expect(submitted, ['carl']);
    tester.testTextInput.enterText('carl g');
    await _enter(tester, TextInputAction.search);
    expect(submitted, ['carl', 'carl g']);
    // Over the clear button there is with a text in the field.
    await _key(tester, LogicalKeyboardKey.tab);
    await _key(tester, LogicalKeyboardKey.tab);
    expect(_on(tester, 'After'), isTrue);
  }, variant: _desktop);

  testWidgets('the word an input method was composing is kept as Enter ends '
      'the editing', (tester) async {
    await _pump(tester, const InputField(label: 'Name'));
    final editable = find.byType(EditableText);
    await tester.tap(editable, kind: PointerDeviceKind.mouse);
    await tester.pump();
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'abc',
        selection: TextSelection.collapsed(offset: 3),
        composing: TextRange(start: 0, end: 3),
      ),
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    final value = tester.widget<EditableText>(editable).controller.value;
    expect(value.text, 'abc');
    expect(value.composing, TextRange.empty);
  }, variant: _desktop);

  testWidgets('a field whose action is the next field still goes to it', (
    tester,
  ) async {
    await _pump(
      tester,
      const Column(
        children: [
          InputField(label: 'One', textInputAction: TextInputAction.next),
          InputField(label: 'Two', textInputAction: TextInputAction.previous),
        ],
      ),
    );
    final fields = find.byType(EditableText);
    await tester.tap(fields.first, kind: PointerDeviceKind.mouse);
    await tester.pump();
    await _enter(tester, TextInputAction.next);
    expect(_node(tester, fields.last).hasPrimaryFocus, isTrue);
    await _enter(tester, TextInputAction.previous);
    expect(_node(tester, fields.first).hasPrimaryFocus, isTrue);
  }, variant: TargetPlatformVariant.all());

  group('Enter in a number', () {
    /// A field of a number that is always one, as a [NumberField]'s: a host
    /// that does not take an empty text.
    Future<Finder> pump(WidgetTester tester, List<num?> reported) async {
      num value = 24;
      await _pump(
        tester,
        StatefulBuilder(
          builder: (context, setState) => NumberBody(
            value: value,
            max: 5000,
            onChanged: (v) {
              reported.add(v);
              if (v != null) setState(() => value = v);
            },
          ),
        ),
      );
      final editable = find.byType(EditableText);
      await tester.tap(editable, kind: PointerDeviceKind.mouse);
      await tester.pump();
      return editable;
    }

    testWidgets('writes it as the locale does, with the caret after it', (
      tester,
    ) async {
      final reported = <num?>[];
      final editable = await pump(tester, reported);
      tester.testTextInput.enterText('1234');
      await tester.pump();
      await _enter(tester);
      expect(reported, [1234]);
      expect(
        tester.widget<EditableText>(editable).controller.value,
        const TextEditingValue(
          text: '1,234',
          selection: TextSelection.collapsed(offset: 5),
        ),
      );
      tester.testTextInput.enterText('12345');
      await _enter(tester);
      expect(reported, [1234, 5000]);
      expect(tester.widget<EditableText>(editable).controller.text, '5,000');
    }, variant: _desktop);

    testWidgets('that was cleared brings back the one the host kept', (
      tester,
    ) async {
      final reported = <num?>[];
      final editable = await pump(tester, reported);
      tester.testTextInput.enterText('');
      await _enter(tester);
      expect(
        tester.widget<EditableText>(editable).controller.value,
        const TextEditingValue(
          text: '24',
          selection: TextSelection.collapsed(offset: 2),
        ),
      );
      tester.testTextInput.enterText('');
      await _key(tester, LogicalKeyboardKey.tab);
      expect(tester.widget<EditableText>(editable).controller.text, '24');
    }, variant: _desktop);
  });

  group('Enter in a date', () {
    Future<List<DateTime?>> pump(
      WidgetTester tester,
      DateEditorStyle editor,
    ) async {
      final reported = <DateTime?>[];
      DateTime? value = DateTime(2026, 6, 18);
      await _pump(
        tester,
        StatefulBuilder(
          builder: (context, setState) => DateBody(
            value: value,
            today: DateTime(2026, 6, 18),
            editor: editor,
            onChanged: (v) {
              reported.add(v);
              setState(() => value = v);
            },
          ),
        ),
      );
      return reported;
    }

    testWidgets('finishes the cell, and the next digits replace it', (
      tester,
    ) async {
      final reported = await pump(tester, DateEditorStyle.segmented);
      await tester.tap(find.byType(DateBody), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      final month = find.byType(EditableText).first;
      await tester.tap(month, kind: PointerDeviceKind.mouse);
      await tester.pump();
      tester.testTextInput.enterText('1');
      await tester.pump();
      await _enter(tester);
      expect(_node(tester, month).hasPrimaryFocus, isTrue);
      expect(
        tester.widget<EditableText>(month).controller.value,
        const TextEditingValue(
          text: '01',
          selection: TextSelection(baseOffset: 0, extentOffset: 2),
        ),
      );
      expect(reported.last, DateTime(2026, 1, 18));
    }, variant: _desktop);

    testWidgets('typed in one field writes it out as leaving it does', (
      tester,
    ) async {
      final reported = await pump(tester, DateEditorStyle.inline);
      final editable = find.byType(EditableText);
      await tester.tap(editable, kind: PointerDeviceKind.mouse);
      await tester.pump();
      // A key at a time: a text that comes whole is a paste, read at once.
      for (final text in ['0', '07', '07/04', '07/04/2', '07/04/27']) {
        tester.testTextInput.enterText(text);
        await tester.pump();
      }
      expect(reported, isEmpty, reason: 'a year of four digits may follow');
      await _enter(tester);
      expect(reported, [DateTime(2027, 7, 4)]);
      expect(_node(tester, editable).hasPrimaryFocus, isTrue);
      expect(
        tester.widget<EditableText>(editable).controller.value,
        const TextEditingValue(
          text: '07/04/2027',
          selection: TextSelection.collapsed(offset: 10),
        ),
      );
    }, variant: _desktop);
  });

  testWidgets('Enter in the reply to a comment sends it, and the next one can '
      'be typed', (tester) async {
    final sent = <String>[];
    await _pump(
      tester,
      CommentsButton(count: 0, messages: const [], onReply: sent.add),
    );
    await tester.tap(
      find.byType(CommentsButton),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    final reply = find.byType(EditableText);
    await tester.tap(reply, kind: PointerDeviceKind.mouse);
    await tester.pump();
    for (final text in ['One', 'Two']) {
      expect(_node(tester, reply).hasPrimaryFocus, isTrue);
      tester.testTextInput.enterText(text);
      await _enter(tester);
    }
    expect(sent, ['One', 'Two']);
  }, variant: _desktop);

  testWidgets('Enter in a bound of a filter leaves the keyboard there, and in '
      'the text of one applies it', (tester) async {
    var active = const <FilterCondition>[];
    await _pump(
      tester,
      StatefulBuilder(
        builder: (context, setState) => FilterBar(
          fields: const [
            NumberRangeFilterField('total', 'Total'),
            TextFilterField('name', 'Name'),
          ],
          active: active,
          onChanged: (next) => setState(() => active = next),
        ),
      ),
    );
    await tester.tap(find.text('Total'), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    final box = find.byType(EditableText);
    await tester.tap(box.first, kind: PointerDeviceKind.mouse);
    await tester.pump();
    tester.testTextInput.enterText('12');
    await _enter(tester);
    expect(_node(tester, box.first).hasPrimaryFocus, isTrue);
    await _key(tester, LogicalKeyboardKey.tab);
    expect(_node(tester, box.last).hasPrimaryFocus, isTrue);
    await _key(tester, LogicalKeyboardKey.escape);

    await tester.tap(find.text('Name'), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    await tester.tap(box, kind: PointerDeviceKind.mouse);
    await tester.pump();
    tester.testTextInput.enterText('ada');
    await _enter(tester);
    expect((active.single as TextFilter).value, 'ada');
    expect(box, findsNothing);
  }, variant: _desktop);

  testWidgets('Enter on a colour that is no colour stays in the box, and on '
      'one closes the picker', (tester) async {
    String? value;
    await _pump(
      tester,
      StatefulBuilder(
        builder: (context, setState) => ColorBody(
          value: value,
          onChanged: (v) => setState(() => value = v),
        ),
      ),
    );
    await _key(tester, LogicalKeyboardKey.tab);
    await _key(tester, LogicalKeyboardKey.tab);
    final trigger = FocusManager.instance.primaryFocus;
    await _key(tester, LogicalKeyboardKey.enter);
    final hex = find.byType(EditableText);
    await tester.tap(hex, kind: PointerDeviceKind.mouse);
    await tester.pump();
    tester.testTextInput.enterText('12');
    await _enter(tester);
    expect(_node(tester, hex).hasPrimaryFocus, isTrue);
    tester.testTextInput.enterText('123456');
    await _enter(tester);
    expect(value, '#123456');
    expect(hex, findsNothing);
    expect(FocusManager.instance.primaryFocus, trigger);
  }, variant: _desktop);

  test('every one-line text field of the kit says what Enter does', () {
    const others = {
      // Many lines, where Enter is one more.
      'lib/src/fields/ui/code_body.dart',
      // Its cell answers Enter.
      'lib/src/collection/ui/table_edit_session.dart',
      // Search boxes, whose pop-up answers Enter.
      'lib/src/common/ui/command_palette.dart',
      'lib/src/common/ui/listbox.dart',
      'lib/src/fields/ui/reference_body.dart',
      'lib/src/forms/insert_picker.dart',
      // Reads a default of a field it does not show.
      'lib/src/common/ui/field_menu_region.dart',
    };
    final field = RegExp(r'(?<!\w)(TextField|TextFormField|EditableText)\(');
    for (final file in Directory(
      'lib',
    ).listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart') || others.contains(file.path)) continue;
      final code = file.readAsStringSync().replaceAll(RegExp('//.*'), '');
      expect(
        'onEditingComplete:'.allMatches(code).length,
        field.allMatches(code).length,
        reason: '${file.path}: give it enterKeepsFocus',
      );
    }
  });
}
