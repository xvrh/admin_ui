import 'package:admin_ui/src/common/ui/clear_button.dart';
import 'package:admin_ui/src/common/ui/field_chrome.dart';
import 'package:admin_ui/src/common/ui/listbox.dart';
import 'package:admin_ui/src/common/ui/select.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _opts = [
  SelectOption(value: 'a', label: 'Apple'),
  SelectOption(value: 'b', label: 'Banana'),
  SelectOption(value: 'c', label: 'Cherry'),
];

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(
    body: Center(child: SizedBox(width: 300, child: child)),
  ),
);

final _filter = find.descendant(
  of: find.byType(ListboxMenu),
  matching: find.byType(TextField),
);

bool _onButton() =>
    FocusManager.instance.primaryFocus?.context
        ?.findAncestorWidgetOfExactType<FieldTrigger>() !=
    null;

void main() {
  testWidgets('opens on tap and filters as you type', (tester) async {
    String? picked;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (context, setState) => Select<String>(
            value: picked,
            onChanged: (v) => setState(() => picked = v),
            options: _opts,
            searchable: true,
          ),
        ),
      ),
    );

    await tester.tap(find.byType(FieldTrigger));
    await tester.pumpAndSettle();
    expect(find.text('Banana'), findsOneWidget);

    await tester.enterText(_filter, 'ch');
    await tester.pumpAndSettle();
    expect(find.text('Cherry'), findsOneWidget);
    expect(find.text('Apple'), findsNothing);

    await tester.tap(find.text('Cherry'));
    await tester.pumpAndSettle();
    expect(picked, 'c');
    expect(_onButton(), isTrue);
  });

  testWidgets('keyboard arrows + enter select a value', (tester) async {
    String? picked;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (context, setState) => Select<String>(
            value: picked,
            onChanged: (v) => setState(() => picked = v),
            options: _opts,
          ),
        ),
      ),
    );

    await tester.tap(find.byType(FieldTrigger));
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown); // -> Banana
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(picked, 'b');
  });

  group('typing on the closed button', () {
    Future<String? Function()> pump(
      WidgetTester tester, {
      bool? searchable,
    }) async {
      String? picked = 'a';
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (context, setState) => Select<String>(
              value: picked,
              onChanged: (v) => setState(() => picked = v),
              options: _opts,
              searchable: searchable,
            ),
          ),
        ),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(_onButton(), isTrue);
      return () => picked;
    }

    testWidgets('starts the filter, and Enter picks the first match', (
      tester,
    ) async {
      final picked = await pump(tester, searchable: true);
      // The second letter comes before the list has taken the focus.
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC, character: 'c');
      await tester.sendKeyEvent(LogicalKeyboardKey.keyH, character: 'h');
      await tester.pumpAndSettle();
      final box = tester.widget<TextField>(_filter);
      expect(box.controller!.text, 'ch', reason: 'no letter is lost');
      expect(
        box.controller!.selection,
        const TextSelection.collapsed(offset: 2),
      );
      expect(box.focusNode!.hasPrimaryFocus, isTrue);
      expect(find.byType(ListboxOption), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(picked(), 'c');
      expect(find.byType(ListboxOption), findsNothing);
      expect(_onButton(), isTrue);
    }, variant: TargetPlatformVariant.all());

    testWidgets('each letter follows the one before, on a desktop too', (
      tester,
    ) async {
      final picked = await pump(tester, searchable: true);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC, character: 'c');
      await tester.pumpAndSettle();
      final box = tester.state<EditableTextState>(
        find.descendant(of: _filter, matching: find.byType(EditableText)),
      );
      expect(box.widget.focusNode.hasPrimaryFocus, isTrue);
      expect(
        box.textEditingValue,
        const TextEditingValue(
          text: 'c',
          selection: TextSelection.collapsed(offset: 1),
        ),
        reason: 'selected, the next letter would replace it',
      );

      // As the engine does: the letter goes in place of the selection.
      final before = box.textEditingValue;
      tester.testTextInput.updateEditingValue(
        before.replaced(before.selection, 'h'),
      );
      await tester.pumpAndSettle();
      expect(box.textEditingValue.text, 'ch');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(picked(), 'c');
    }, variant: TargetPlatformVariant.all());

    testWidgets('without a filter box, jumps to the option it starts', (
      tester,
    ) async {
      final picked = await pump(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC, character: 'c');
      await tester.pumpAndSettle();
      expect(_filter, findsNothing);
      final controller = tester
          .widget<ListboxOption>(find.byType(ListboxOption).first)
          .controller;
      expect(controller.highlighted, 2);
      expect(picked(), 'a', reason: 'highlighted, not yet picked');

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(picked(), 'c');
    });

    testWidgets('a read-only button opens on no letter', (tester) async {
      await tester.pumpWidget(
        _host(const Select<String>(value: 'a', options: _opts)),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.keyC, character: 'c');
      await tester.pumpAndSettle();
      expect(find.byType(ListboxOption), findsNothing);
    });
  });

  testWidgets('clearable resets to null', (tester) async {
    String? picked = 'a';
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (context, setState) => Select<String?>(
            value: picked,
            onChanged: (v) => setState(() => picked = v),
            options: _opts,
            clearable: true,
          ),
        ),
      ),
    );

    final clear = find.byType(ClearButton);
    expect(tester.widget<ClearButton>(clear).label, 'Clear selection');
    await tester.tap(clear);
    await tester.pumpAndSettle();
    expect(picked, isNull);
    expect(find.byType(ClearButton), findsNothing);
    expect(find.byType(ListboxOption), findsNothing, reason: 'none opened');
    expect(_onButton(), isTrue);
  });

  testWidgets('a clearable select over a non-null type says what to write', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        Select<String>(
          value: 'a',
          onChanged: (_) {},
          options: _opts,
          clearable: true,
        ),
      ),
    );
    expect(
      tester.takeException(),
      isAssertionError.having(
        (e) => e.message,
        'message',
        contains('Select<String?>'),
      ),
    );
  });

  group('under a SelectionArea around the app', () {
    // As an app mounts it: above the navigator, so the list, in the
    // navigator's overlay, is inside it too. The area needs an overlay of
    // its own.
    Widget host(Widget child) => MaterialApp(
      builder: (context, navigator) => Overlay(
        initialEntries: [
          OverlayEntry(builder: (_) => SelectionArea(child: navigator!)),
        ],
      ),
      home: Scaffold(
        body: Column(
          children: [
            const Text('Some text'),
            SizedBox(width: 300, child: child),
          ],
        ),
      ),
    );

    /// A mouse click held past the tap timeout, as a hand clicks: the area
    /// takes focus on its tap down.
    Future<void> click(WidgetTester tester, Finder finder) async {
      final gesture = await tester.startGesture(
        tester.getCenter(finder),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump(kPressTimeout * 2);
      await gesture.up();
      await tester.pumpAndSettle();
      await gesture.removePointer();
    }

    Future<String? Function()> pump(
      WidgetTester tester, {
      bool searchable = false,
    }) async {
      String? picked = 'a';
      await tester.pumpWidget(
        host(
          StatefulBuilder(
            builder: (context, setState) => Select<String>(
              value: picked,
              onChanged: (v) => setState(() => picked = v),
              options: _opts,
              searchable: searchable,
            ),
          ),
        ),
      );
      return () => picked;
    }

    for (final searchable in [false, true]) {
      final list = searchable ? 'a list with a filter box' : 'a list';
      testWidgets('a click in $list picks an option', (tester) async {
        final picked = await pump(tester, searchable: searchable);
        await click(tester, find.byType(FieldTrigger));
        expect(find.text('Banana'), findsOneWidget);

        await click(tester, find.text('Banana'));
        expect(picked(), 'b');
        expect(find.text('Cherry'), findsNothing);
      });
    }

    testWidgets('a click on text outside still closes the list', (
      tester,
    ) async {
      final picked = await pump(tester, searchable: true);
      await click(tester, find.byType(FieldTrigger));
      expect(find.text('Banana'), findsOneWidget);

      await click(tester, find.text('Some text'));
      expect(find.text('Banana'), findsNothing);
      expect(picked(), 'a');
    });
  });
}
