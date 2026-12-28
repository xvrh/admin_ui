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

Future<void> _pump(WidgetTester tester, Widget body) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(defaultTokens),
      home: AdminScope(
        child: Scaffold(
          body: Column(
            children: [
              Button('Top', onPressed: () {}),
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
  await tester.pumpAndSettle();
}

FocusNode _node(WidgetTester tester, Finder editable) =>
    tester.widget<EditableText>(editable).focusNode;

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
      'lib/src/fields/ui/tags_body.dart',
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
