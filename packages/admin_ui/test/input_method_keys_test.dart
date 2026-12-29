import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// Up, down and Enter in a box that searches a list, while an input method
// composes a word in it, as one does for Japanese: they go through its
// suggestions and take one, and are none of the list's.

const _desktop = TargetPlatformVariant({
  TargetPlatform.macOS,
  TargetPlatform.windows,
});

const _names = ['かみなり', 'かみ', 'はな'];

/// Each list, given what to call with the name that is picked.
final _lists = <String, Widget Function(ValueChanged<String> pick)>{
  'a Select': (pick) => Select<String>(
    value: 'はな',
    options: [
      for (final name in _names) SelectOption(value: name, label: name),
    ],
    searchable: true,
    onChanged: pick,
  ),
  'a menu': (pick) => Menu(
    search: const MenuSearch(),
    entries: [
      for (final name in _names) MenuItem(name, onSelect: () => pick(name)),
    ],
    builder: (context, controller) =>
        Button('Open', onPressed: controller.toggle),
  ),
  'the picker of a block': (pick) => SizedBox(
    height: 400,
    child: InsertPicker(
      entries: [
        for (final name in _names)
          InsertPickerEntry(
            id: name,
            label: name,
            icon: Icons.notes,
            category: 'Blocks',
          ),
      ],
      onSelect: (entry) => pick(entry.id),
    ),
  ),
  'the command palette': (pick) => SizedBox(
    height: 400,
    child: CommandPalette(
      items: [
        for (final name in _names)
          PaletteItem(
            id: name,
            title: name,
            icon: Icons.notes,
            group: 'Pages',
            onSelect: () => pick(name),
          ),
      ],
    ),
  ),
  'the names of a mention': (pick) {
    final note = TextEditingController();
    addTearDown(note.dispose);
    note.addListener(() {
      // A name that is taken ends in a space.
      if (note.text.endsWith(' ')) pick(note.text.substring(1).trim());
    });
    return MentionField(
      controller: note,
      candidates: [
        for (final name in _names) MentionCandidate(id: name, name: name),
      ],
    );
  },
};

void main() {
  for (final MapEntry(key: name, value: make) in _lists.entries) {
    testWidgets('the keys that compose a word pick nothing in $name', (
      tester,
    ) async {
      final picked = <String>{};
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(defaultTokens),
          home: Scaffold(body: make(picked.add)),
        ),
      );
      await tester.pump();
      final opener = switch (name) {
        'a Select' => find.byType(FieldTrigger),
        'a menu' => find.text('Open'),
        _ => find.byType(TextField),
      };
      await tester.tap(opener);
      await tester.pumpAndSettle();

      final before = name.endsWith('mention') ? '@' : '';
      Future<void> type(TextRange composing) async {
        final text = '$beforeかみ';
        tester.testTextInput.updateEditingValue(
          TextEditingValue(
            text: text,
            selection: TextSelection.collapsed(offset: text.length),
            composing: composing,
          ),
        );
        await tester.pumpAndSettle();
      }

      await type(TextRange(start: before.length, end: before.length + 2));
      for (final key in [
        LogicalKeyboardKey.arrowDown,
        LogicalKeyboardKey.enter,
      ]) {
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
      }
      expect(picked, isEmpty);

      // The word is in: the keys are the list's, on the row they were on.
      await type(TextRange.empty);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(picked, hasLength(1));
      expect(picked.single, startsWith('かみ'));
    }, variant: _desktop);
  }
}
