import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A block editor's menu: what a block turns into, nested, and what is done
/// to it.
void main() {
  final chosen = <String>[];

  List<MenuEntry> entries() => [
    MenuSubmenu(
      'Turn into',
      keywords: const ['convert'],
      entries: [
        MenuItem('Text', onSelect: () => chosen.add('Text')),
        MenuItem(
          'Heading 1',
          keywords: const ['h1'],
          onSelect: () => chosen.add('Heading 1'),
        ),
        MenuItem(
          'Heading 2',
          keywords: const ['h2'],
          onSelect: () => chosen.add('Heading 2'),
        ),
        MenuItem('Quote', onSelect: () => chosen.add('Quote')),
      ],
    ),
    MenuItem(
      'Duplicate',
      keywords: const ['copy'],
      onSelect: () => chosen.add('Duplicate'),
    ),
    MenuItem('Delete', danger: true, onSelect: () => chosen.add('Delete')),
  ];

  Future<void> open(WidgetTester tester, {String? hint}) async {
    chosen.clear();
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(defaultTokens),
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: Menu(
              search: MenuSearch(hint: hint),
              entries: entries(),
              builder: (context, c) =>
                  TextButton(onPressed: c.toggle, child: const Text('Block')),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Block'));
    await tester.pumpAndSettle();
  }

  Finder box() => find.descendant(
    of: find.byType(PopoverMenuSurface).first,
    matching: find.byType(EditableText),
  );

  bool boxFocused(WidgetTester tester) =>
      tester.widget<EditableText>(box()).focusNode.hasPrimaryFocus;

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(box(), text);
    await tester.pumpAndSettle();
  }

  Future<void> key(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }

  /// The menu's texts that name entries, top to bottom: a match's path
  /// comes after its label.
  List<String> rows(WidgetTester tester) {
    const labels = {
      'Turn into',
      'Text',
      'Heading 1',
      'Heading 2',
      'Quote',
      'Duplicate',
      'Delete',
    };
    final shown = <(double, String)>[
      for (final element in find.byType(Text).evaluate())
        if ((element.widget as Text).data case final data?
            when labels.contains(data))
          (
            (element.renderObject! as RenderBox).localToGlobal(Offset.zero).dy,
            data,
          ),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    return [for (final (_, label) in shown) label];
  }

  testWidgets('opens with focus in the box, its placeholder the kit\'s', (
    tester,
  ) async {
    await open(tester);
    expect(boxFocused(tester), isTrue);
    expect(find.text('Search…'), findsOneWidget);
    expect(rows(tester), ['Turn into', 'Duplicate', 'Delete']);
  });

  testWidgets('takes its own placeholder', (tester) async {
    await open(tester, hint: 'Search actions…');
    expect(find.text('Search actions…'), findsOneWidget);
  });

  testWidgets('lists the matches of every level, under the submenus they '
      'sit in', (tester) async {
    await open(tester);

    // Each match says which submenu it is in.
    await type(tester, 'head');
    expect(rows(tester), ['Heading 1', 'Turn into', 'Heading 2', 'Turn into']);

    // A submenu's label or keywords find all its items, in its order.
    await type(tester, 'convert');
    expect(rows(tester).where((row) => row != 'Turn into'), [
      'Text',
      'Heading 1',
      'Heading 2',
      'Quote',
    ]);
  });

  testWidgets('a label match ranks above a keyword match', (tester) async {
    await open(tester);
    // "Duplicate" by its keyword "copy", above Turn into's items by the
    // submenu's "convert".
    await type(tester, 'co');
    expect(rows(tester).first, 'Duplicate');

    // "Delete" starts with it; "Duplicate" has its letters further apart.
    await type(tester, 'de');
    expect(rows(tester).take(2), ['Delete', 'Duplicate']);
  });

  testWidgets('the keys move the highlight while focus stays in the box', (
    tester,
  ) async {
    await open(tester);
    await type(tester, 'head');

    await key(tester, LogicalKeyboardKey.arrowDown);
    expect(boxFocused(tester), isTrue);
    await key(tester, LogicalKeyboardKey.enter);
    expect(chosen, ['Heading 2']);
    expect(find.byType(PopoverMenuSurface), findsNothing);
  });

  testWidgets('Home and End move the caret, not the highlight', (tester) async {
    await open(tester);
    await type(tester, 'head');
    await key(tester, LogicalKeyboardKey.arrowDown);

    await key(tester, LogicalKeyboardKey.home);
    expect(
      tester.widget<EditableText>(box()).controller.selection.extentOffset,
      0,
    );
    await key(tester, LogicalKeyboardKey.end);
    expect(
      tester.widget<EditableText>(box()).controller.selection.extentOffset,
      4,
    );
    await key(tester, LogicalKeyboardKey.enter);
    expect(chosen, ['Heading 2']);
  });

  testWidgets('Enter chooses the best match at once', (tester) async {
    await open(tester);
    await type(tester, 'h2');
    await key(tester, LogicalKeyboardKey.enter);
    expect(chosen, ['Heading 2']);
  });

  testWidgets('the pointer moves the highlight, and a click chooses', (
    tester,
  ) async {
    await open(tester);
    await type(tester, 'head');

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.text('Heading 2')));
    await tester.pumpAndSettle();
    await key(tester, LogicalKeyboardKey.enter);
    expect(chosen, ['Heading 2']);

    await open(tester);
    await type(tester, 'head');
    await tester.tap(find.text('Heading 1'));
    await tester.pumpAndSettle();
    expect(chosen, ['Heading 1']);
  });

  testWidgets('from an empty box, ↓ moves into the rows, and a letter typed '
      'on one goes back to the box', (tester) async {
    await open(tester);

    await key(tester, LogicalKeyboardKey.arrowDown);
    expect(boxFocused(tester), isFalse);
    await key(tester, LogicalKeyboardKey.arrowDown);
    await key(tester, LogicalKeyboardKey.enter);
    expect(chosen, ['Duplicate']);

    await open(tester);
    await key(tester, LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyQ, character: 'q');
    await tester.pumpAndSettle();
    expect(boxFocused(tester), isTrue);
    expect(tester.widget<EditableText>(box()).controller.text, 'q');
    expect(rows(tester), ['Quote', 'Turn into']);
  });

  testWidgets('the letters after it follow it, on a desktop too', (
    tester,
  ) async {
    await open(tester);
    await key(tester, LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyD, character: 'd');
    await tester.pumpAndSettle();
    expect(boxFocused(tester), isTrue);
    TextEditingValue shown() =>
        tester.state<EditableTextState>(box()).textEditingValue;
    expect(
      shown(),
      const TextEditingValue(
        text: 'd',
        selection: TextSelection.collapsed(offset: 1),
      ),
      reason: 'selected, the next letter would replace it',
    );

    // As the engine does: the letter goes in place of the selection.
    tester.testTextInput.updateEditingValue(
      shown().replaced(shown().selection, 'e'),
    );
    await tester.pumpAndSettle();
    expect(shown().text, 'de');
    expect(rows(tester).first, 'Delete');
  }, variant: TargetPlatformVariant.all());

  testWidgets('a letter typed in a submenu goes to the box, and closes it', (
    tester,
  ) async {
    await open(tester);
    await key(tester, LogicalKeyboardKey.arrowDown);
    await key(tester, LogicalKeyboardKey.arrowRight);
    expect(find.text('Heading 1'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.keyD, character: 'd');
    await tester.pumpAndSettle();
    expect(boxFocused(tester), isTrue);
    expect(find.byType(PopoverMenuSurface), findsOneWidget);
    // Both start with it, ahead of the headings that only have it: the
    // menu's order.
    expect(rows(tester).take(2), ['Duplicate', 'Delete']);
  });

  testWidgets('says so when nothing matches, and Enter does nothing', (
    tester,
  ) async {
    await open(tester);
    await type(tester, 'xyz');
    expect(find.text('Nothing matches “xyz”'), findsOneWidget);
    await key(tester, LogicalKeyboardKey.enter);
    expect(chosen, isEmpty);
    expect(boxFocused(tester), isTrue);
  });

  testWidgets('keeps the width it opened with as the text changes', (
    tester,
  ) async {
    await open(tester);
    final width = tester.getSize(find.byType(PopoverMenuSurface)).width;
    await type(tester, 'q');
    expect(tester.getSize(find.byType(PopoverMenuSurface)).width, width);
    await type(tester, 'xyzxyzxyzxyzxyzxyzxyzxyzxyzxyzxyzxyzxyz');
    expect(tester.getSize(find.byType(PopoverMenuSurface)).width, width);
  });

  testWidgets('Escape closes it, text or not', (tester) async {
    await open(tester);
    await type(tester, 'head');
    await key(tester, LogicalKeyboardKey.escape);
    expect(find.byType(PopoverMenuSurface), findsNothing);
    expect(chosen, isEmpty);
  });
}
