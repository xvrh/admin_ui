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

/// A focus manager that counts what listens to it.
class _Counted extends FocusManager {
  final _listeners = <VoidCallback>[];

  int get count => _listeners.length;

  @override
  void addListener(VoidCallback listener) {
    _listeners.add(listener);
    super.addListener(listener);
  }

  @override
  void removeListener(VoidCallback listener) {
    _listeners.remove(listener);
    super.removeListener(listener);
  }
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

  group('what opens over the page as Enter takes the field away or disables it '
      'has the keyboard:', () {
    final overs = <String, void Function(BuildContext context)>{
      'a dialog': (context) => showDialog<void>(
        context: context,
        builder: (_) => const Dialog(child: Text('Over')),
      ),
      'a page': (context) => Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => const Text('Over')),
      ),
    };
    // The page, and what is in it with a focus scope of its own: a dialog is
    // over these too.
    final places = <String, Widget Function(WidgetBuilder page)>{
      '': (page) => Builder(builder: page),
      ', in a navigator of the page': (page) => SizedBox(
        height: 200,
        child: Navigator(
          onGenerateRoute: (_) => MaterialPageRoute<void>(builder: page),
        ),
      ),
      ', in a side sheet of the page': (page) => Builder(
        builder: (context) => Button(
          'Open',
          onPressed: () => ModalAnchor.of(context).showSheet<void>(
            builder: (context) => Material(child: page(context)),
          ),
        ),
      ),
    };
    // What the app awaits before it takes the field away.
    final asks = <String, Future<void> Function(BuildContext context)>{
      'at once': (context) async {},
      'after a wait': (context) =>
          Future<void>.delayed(const Duration(milliseconds: 300)),
      'once a dialog has asked': (context) => showConfirmDialog(
        context,
        title: 'Rename it?',
        message: 'Its links change.',
        confirmLabel: 'Go on',
      ),
      'once a field of a dialog has asked': (context) => showDialog<void>(
        context: context,
        builder: (context) => Dialog(
          child: InputField(
            label: 'Reason',
            autofocus: true,
            onSubmitted: (_) => Navigator.pop(context),
          ),
        ),
      ),
    };
    for (final (over, place, field, ask) in [
      for (final over in overs.keys)
        for (final place in places.keys)
          // A page pushed on the navigator in the page is not over the button
          // before it.
          if (over == 'a dialog' || !place.contains('navigator'))
            for (final field in ['taken away', 'disabled', 'in a popover'])
              for (final ask in asks.keys) (over, place, field, ask),
    ]) {
      testWidgets('$over, the field $field $ask$place', (tester) async {
        var tops = 0;
        var editing = true;
        await _pump(
          tester,
          places[place]!(
            (context) => StatefulBuilder(
              builder: (context, setState) {
                Widget input(VoidCallback ends) => InputField(
                  label: 'Name',
                  enabled: editing,
                  onSubmitted: (_) async {
                    await asks[ask]!(context);
                    ends();
                    if (context.mounted) overs[over]!(context);
                  },
                );
                return switch (field) {
                  'in a popover' => Popover(
                    anchor: (_, popover) =>
                        Button('Rename', onPressed: popover.open),
                    content: (_, popover) =>
                        SizedBox(width: 200, child: input(popover.close)),
                  ),
                  'taken away' when !editing => const Text('Name'),
                  _ => input(() => setState(() => editing = false)),
                };
              },
            ),
          ),
          onTop: () => tops++,
        );
        await _key(tester, LogicalKeyboardKey.tab);
        for (final button in ['Open', 'Rename']) {
          if (find.text(button).evaluate().isEmpty) continue;
          await tester.tap(find.text(button), kind: PointerDeviceKind.mouse);
          await tester.pumpAndSettle();
        }
        await tester.tap(
          find.byType(EditableText),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pump();
        await _enter(tester);
        await tester.pumpAndSettle();
        if (find.text('Go on').evaluate().isNotEmpty) {
          await tester.tap(find.text('Go on'), kind: PointerDeviceKind.mouse);
        } else if (ask == 'once a field of a dialog has asked') {
          expect(find.byType(EditableText), findsNWidgets(2));
          await _enter(tester);
        }
        await tester.pumpAndSettle();
        expect(
          FocusManager.instance.primaryFocus,
          FocusScope.of(tester.element(find.text('Over'))),
        );
        await _key(tester, LogicalKeyboardKey.enter);
        if (over == 'a dialog') {
          await _key(tester, LogicalKeyboardKey.escape);
          expect(find.text('Over'), findsNothing);
          await _key(tester, LogicalKeyboardKey.enter);
        }
        expect(tops, 0);
      }, variant: _desktop);
    }
  });

  testWidgets('a route that opens on Enter without taking the keyboard leaves '
      'it in the field', (tester) async {
    await _pump(
      tester,
      Builder(
        builder: (context) => InputField(
          label: 'Name',
          onSubmitted: (_) => Navigator.push(
            context,
            DialogRoute<void>(
              context: context,
              requestFocus: false,
              builder: (_) => const Dialog(child: Text('Over')),
            ),
          ),
        ),
      ),
    );
    final name = find.byType(EditableText);
    await tester.tap(name, kind: PointerDeviceKind.mouse);
    await tester.pump();
    await _enter(tester);
    await tester.pumpAndSettle();
    expect(find.text('Over'), findsOneWidget);
    expect(_node(tester, name).hasPrimaryFocus, isTrue);
  }, variant: _desktop);

  testWidgets('where the keyboard goes after an Enter is listened to once, and '
      'only while it is in the field', (tester) async {
    final owner = tester.binding.buildOwner!..focusManager.dispose();
    final manager = _Counted()..registerGlobalHandlers();
    owner.focusManager = manager;
    await _pump(
      tester,
      const Column(
        children: [
          InputField(label: 'Name'),
          InputField(label: 'Next'),
        ],
      ),
    );
    final name = find.byType(EditableText).first;
    await tester.tap(name, kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    final before = manager.count;
    for (var i = 0; i < 3; i++) {
      await _enter(tester);
      expect(_node(tester, name).hasPrimaryFocus, isTrue);
      expect(manager.count, before + 1);
    }
    await tester.tap(
      find.byType(EditableText).last,
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(manager.count, before);
  }, variant: _desktop);

  testWidgets('what the app asks for after the frame, on Enter, comes with the '
      'next frame', (tester) async {
    final next = FocusNode();
    addTearDown(next.dispose);
    await _pump(
      tester,
      Column(
        children: [
          InputField(
            label: 'Name',
            onSubmitted: (_) => WidgetsBinding.instance.addPostFrameCallback(
              (_) => next.requestFocus(),
            ),
          ),
          InputField(label: 'Next', focusNode: next),
        ],
      ),
    );
    await tester.tap(
      find.byType(EditableText).first,
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(tester.binding.hasScheduledFrame, isFalse);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pump();
    expect(next.hasPrimaryFocus, isTrue);
  }, variant: _desktop);

  testWidgets('Enter gives the keyboard back to the button of a popover that '
      'the app dismisses', (tester) async {
    final sent = <String>[];
    await _pump(
      tester,
      Popover(
        anchor: (_, popover) => Button('Comment', onPressed: popover.open),
        content: (context, _) => SizedBox(
          width: 200,
          child: Material(
            child: MentionField(
              candidates: const [],
              onSubmit: (body) {
                sent.add(body);
                Popover.dismiss(context);
              },
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Comment'), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(EditableText), kind: PointerDeviceKind.mouse);
    await tester.pump();
    tester.testTextInput.enterText('Done');
    await _enter(tester, TextInputAction.send);
    expect(sent, ['Done']);
    expect(find.byType(EditableText), findsNothing);
    expect(_on(tester, 'Comment'), isTrue);
  }, variant: _desktop);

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

  for (final (what, field, own) in [
    // Left to the platform, which types a line break.
    ('is its own', const InputField(maxLines: 3), true),
    (
      'submits it once where Enter sends',
      const InputField(maxLines: 3, textInputAction: TextInputAction.send),
      false,
    ),
    (
      'submits it once where it holds one paragraph',
      const InputField(maxLines: 3, keyboardType: TextInputType.text),
      false,
    ),
  ]) {
    testWidgets('Enter held down in a field of many lines $what', (
      tester,
    ) async {
      await _pump(tester, field);
      await tester.tap(
        find.byType(EditableText),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      expect(
        await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter),
        isNot(own),
      );
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    }, variant: _desktop);
  }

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

  group('a colour typed', () {
    /// Types one in the picker of a field, and submits it with [submit]. The
    /// field is gone with it if it [goes].
    Future<List<String>> typed(
      WidgetTester tester, {
      required Future<void> Function() submit,
      void Function(BuildContext context)? onPick,
      FocusNode? next,
      bool goes = false,
    }) async {
      final picked = <String>[];
      await _pump(
        tester,
        Column(
          children: [
            StatefulBuilder(
              builder: (context, setState) => goes && picked.isNotEmpty
                  ? Text(picked.last)
                  : ColorBody(
                      value: picked.lastOrNull,
                      onChanged: (v) {
                        setState(() => picked.add(v));
                        onPick?.call(context);
                      },
                    ),
            ),
            InputField(label: 'Next', focusNode: next),
          ],
        ),
      );
      await tester.tap(find.byType(ColorBody), kind: PointerDeviceKind.mouse);
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(PopoverMenuSurface),
          matching: find.byType(EditableText),
        ),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      tester.testTextInput.enterText('00ff00');
      await tester.pump();
      await submit();
      await tester.pumpAndSettle();
      expect(find.byType(PopoverMenuSurface), findsNothing);
      return picked;
    }

    testWidgets('is picked once by Enter held down', (tester) async {
      final picked = await typed(
        tester,
        submit: () async {
          await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
          await tester.testTextInput.receiveAction(TextInputAction.done);
          for (var i = 0; i < 6; i++) {
            await tester.pumpAndSettle();
            await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
          }
          await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
        },
      );
      expect(picked, ['#00FF00']);
    }, variant: _desktop);

    for (final how in ['Enter', 'Set']) {
      Future<void> submit(WidgetTester tester) => how == 'Enter'
          ? _enter(tester)
          : tester.tap(find.text('Set'), kind: PointerDeviceKind.mouse);

      testWidgets('with $how leaves the keyboard to the control the app asks '
          'for', (tester) async {
        final next = FocusNode();
        addTearDown(next.dispose);
        await typed(
          tester,
          next: next,
          submit: () => submit(tester),
          onPick: (_) => next.requestFocus(),
        );
        expect(next.hasPrimaryFocus, isTrue);
      }, variant: _desktop);

      // With Set, a field that goes still leaves the keyboard to the page.
      for (final goes in [false, if (how == 'Enter') true]) {
        testWidgets('with $how leaves the keyboard to the dialog the app opens'
            '${goes ? ' as the field goes' : ''}', (tester) async {
          await typed(
            tester,
            goes: goes,
            submit: () => submit(tester),
            onPick: (context) => showDialog<void>(
              context: context,
              builder: (_) => const Dialog(child: Text('Over')),
            ),
          );
          expect(find.text('Over'), findsOneWidget);
          await _key(tester, LogicalKeyboardKey.escape);
          expect(find.text('Over'), findsNothing);
        }, variant: _desktop);
      }
    }
  });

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
