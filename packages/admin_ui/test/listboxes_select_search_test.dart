import 'dart:async';

import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _fruit = [
  SelectOption(value: 'a', label: 'Apple'),
  SelectOption(value: 'b', label: 'Banana'),
  SelectOption(value: 'c', label: 'Cherry'),
];

final _many = [
  for (var i = 0; i < 30; i++) SelectOption(value: '$i', label: 'Option $i'),
];

Widget _host(Widget child, {double width = 300}) => MaterialApp(
  theme: buildAppTheme(defaultTokens),
  home: Scaffold(
    body: Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.only(top: 40),
        child: SizedBox(width: width, child: child),
      ),
    ),
  ),
);

/// A select with a filter box that keeps its own value, reporting picks to
/// [onPick].
Widget _live({
  String? initial,
  List<SelectOption<String>> options = _fruit,
  Future<List<SelectOption<String>>> Function(String)? onSearch,
  String Function(String)? labelFor,
  ValueChanged<String?>? onPick,
  bool clearable = false,
}) {
  String? value = initial;
  return StatefulBuilder(
    builder: (context, setState) => Select<String?>(
      value: value,
      options: options,
      onSearch: onSearch,
      labelFor: labelFor == null ? null : (v) => labelFor(v!),
      searchable: true,
      clearable: clearable,
      onChanged: (v) {
        setState(() => value = v);
        onPick?.call(v);
      },
    ),
  );
}

final _button = find.byType(FieldTrigger);

final _filter = find.descendant(
  of: find.byType(ListboxMenu),
  matching: find.byType(TextField),
);

/// What the button shows: the selected option's label, or the hint.
String _shown(WidgetTester tester) => tester
    .widget<Text>(
      find.descendant(of: _button, matching: find.byType(Text)).first,
    )
    .data!;

ListboxController _listbox(WidgetTester tester) =>
    tester.widget<ListboxOption>(find.byType(ListboxOption).first).controller;

bool _focusIn<T extends Widget>() =>
    FocusManager.instance.primaryFocus?.context
        ?.findAncestorWidgetOfExactType<T>() !=
    null;

Future<void> _key(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

Future<void> _open(WidgetTester tester) async {
  await tester.tap(_button);
  await tester.pumpAndSettle();
}

void main() {
  group('searching', () {
    testWidgets('keeps the picked label with no options to find it in', (
      tester,
    ) async {
      String? picked;
      await tester.pumpWidget(
        _host(
          _live(
            options: const [],
            onSearch: (q) async => _fruit
                .where((o) => o.label.toLowerCase().contains(q.toLowerCase()))
                .toList(),
            onPick: (v) => picked = v,
          ),
        ),
      );
      await _open(tester);
      await tester.tap(find.text('Banana'));
      await tester.pumpAndSettle();
      expect(picked, 'b');
      expect(_shown(tester), 'Banana');

      // Reopening, then leaving with Escape, keeps it too.
      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(find.byType(ListboxOption), findsWidgets);
      await _key(tester, LogicalKeyboardKey.escape);
      expect(find.byType(ListboxOption), findsNothing);
      expect(_shown(tester), 'Banana');
    });

    testWidgets('labelFor names a value no search has returned', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          _live(
            initial: 'c',
            options: const [],
            onSearch: (q) async => const [],
            labelFor: (v) => 'Label of $v',
          ),
        ),
      );
      expect(_shown(tester), 'Label of c');
    });

    testWidgets('a failed search shows the error; Retry and Enter search '
        'again', (tester) async {
      var calls = 0;
      await tester.pumpWidget(
        _host(
          _live(
            options: const [],
            onSearch: (q) async {
              calls++;
              if (calls.isOdd) throw StateError('offline');
              return _fruit;
            },
          ),
        ),
      );
      await _open(tester);
      expect(tester.takeException(), isNull);
      expect(find.text('Couldn’t load results'), findsOneWidget);
      expect(find.text('Searching…'), findsNothing);

      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Couldn’t load results'), findsNothing);
      expect(find.text('Cherry'), findsOneWidget);
      expect(_focusIn<ListboxMenu>(), isTrue);

      await tester.enterText(_filter, 'e');
      await tester.pumpAndSettle();
      expect(find.text('Couldn’t load results'), findsOneWidget);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(calls, 4);
      expect(find.text('Cherry'), findsOneWidget);
      expect(find.byType(ListboxOption), findsWidgets, reason: 'still open');
    });

    testWidgets('Enter in flight waits for the results and picks the first', (
      tester,
    ) async {
      final pending = <String, Completer<List<SelectOption<String>>>>{};
      String? picked;
      await tester.pumpWidget(
        _host(
          _live(
            options: const [],
            onSearch: (q) => (pending[q] = Completer()).future,
            onPick: (v) => picked = v,
          ),
        ),
      );
      await tester.tap(_button);
      await tester.pump();
      pending['']!.complete(_fruit);
      await tester.pumpAndSettle();
      expect(find.text('Apple'), findsOneWidget);

      // The full list is still showing while "ch" is in flight.
      await tester.enterText(_filter, 'ch');
      await tester.pump();
      expect(find.text('Apple'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(picked, isNull, reason: 'no stale row is picked');

      pending['ch']!.complete(const [
        SelectOption(value: 'c', label: 'Cherry'),
      ]);
      await tester.pumpAndSettle();
      expect(picked, 'c');
      expect(_shown(tester), 'Cherry');
      expect(find.byType(ListboxOption), findsNothing);
    });

    testWidgets('a spinner ends the filter box while a search runs', (
      tester,
    ) async {
      final pending = <String, Completer<List<SelectOption<String>>>>{};
      await tester.pumpWidget(
        _host(
          _live(
            options: const [],
            onSearch: (q) => (pending[q] = Completer()).future,
          ),
        ),
      );
      await tester.tap(_button);
      await tester.pump();
      await tester.pump();
      final inBox = find.descendant(
        of: _filter,
        matching: find.byType(Spinner),
      );
      expect(inBox, findsOneWidget);
      expect(find.text('Searching…'), findsOneWidget, reason: 'no rows yet');
      pending['']!.complete(_fruit);
      await tester.pumpAndSettle();
      expect(inBox, findsNothing);

      await tester.enterText(_filter, 'a');
      await tester.pump();
      expect(inBox, findsOneWidget);
      expect(
        find.text('Searching…'),
        findsNothing,
        reason: 'the last results still show',
      );
      pending['a']!.complete(_fruit);
      await tester.pumpAndSettle();
      expect(inBox, findsNothing);
    });

    testWidgets('the box says Search and the empty list No results', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(_live(options: const [], onSearch: (q) async => const [])),
      );
      await _open(tester);
      expect(find.text('Search…'), findsOneWidget);
      expect(find.text('No results'), findsOneWidget);
    });
  });

  group('opening', () {
    testWidgets('with a value it lists every option, the value highlighted', (
      tester,
    ) async {
      await tester.pumpWidget(_host(_live(initial: 'b')));
      await _open(tester);
      expect(find.byType(ListboxOption), findsNWidgets(3));
      expect(_listbox(tester).highlighted, 1);
      expect(_focusIn<EditableText>(), isTrue, reason: 'in the filter box');

      // Typing filters, onto the first match.
      await tester.enterText(_filter, 'ch');
      await tester.pumpAndSettle();
      expect(find.byType(ListboxOption), findsOneWidget);
      expect(_listbox(tester).highlighted, 0);
      expect(find.text('1 of 3'), findsOneWidget);
    });

    testWidgets('Tab focus does not open; ArrowDown and Alt+ArrowDown do', (
      tester,
    ) async {
      await tester.pumpWidget(_host(_live()));
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_focusIn<FieldTrigger>(), isTrue);
      expect(find.byType(ListboxOption), findsNothing);

      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(find.byType(ListboxOption), findsNWidgets(3));
      await _key(tester, LogicalKeyboardKey.escape);
      expect(find.byType(ListboxOption), findsNothing);
      expect(_focusIn<FieldTrigger>(), isTrue);

      await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      await tester.pumpAndSettle();
      expect(find.byType(ListboxOption), findsNWidgets(3));
    });

    testWidgets('a selected option far down is scrolled into view', (
      tester,
    ) async {
      await tester.pumpWidget(_host(_live(initial: '27', options: _many)));
      await _open(tester);
      final row = find.widgetWithText(ListboxOption, 'Option 27');
      expect(row, findsOneWidget);
      final list = tester.getRect(find.byType(Listbox));
      final rect = tester.getRect(row);
      expect(list.top <= rect.top && rect.bottom <= list.bottom, isTrue);
    });
  });

  group('filtering', () {
    testWidgets('ranks by label, best first, then matches a description', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          _live(
            options: const [
              SelectOption(
                value: 'ar',
                label: 'Archived',
                description: 'Hidden',
              ),
              SelectOption(value: 'ch', label: 'Changes requested'),
              SelectOption(value: 'dr', label: 'Draft', description: 'Each'),
            ],
          ),
        ),
      );
      await _open(tester);
      await tester.enterText(_filter, 'ch');
      await tester.pumpAndSettle();
      final labels = tester
          .widgetList<ListboxOption>(find.byType(ListboxOption))
          .map((o) => o.label)
          .toList();
      expect(labels, [
        'Changes requested',
        'Archived',
        'Draft',
      ], reason: 'a prefix, then letters inside a label, then a description');
    });
  });

  group('keyboard', () {
    testWidgets('arrows and Enter pick; focus goes back to the button', (
      tester,
    ) async {
      String? picked;
      await tester.pumpWidget(
        _host(
          Column(
            children: [
              _live(initial: 'a', onPick: (v) => picked = v),
              const TextField(key: Key('next')),
            ],
          ),
        ),
      );
      await _open(tester);
      await _key(tester, LogicalKeyboardKey.arrowDown);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(picked, 'b');
      expect(find.byType(ListboxOption), findsNothing);
      expect(_focusIn<FieldTrigger>(), isTrue);
    });

    testWidgets('Home, End, PageDown and PageUp move the highlight', (
      tester,
    ) async {
      await tester.pumpWidget(_host(_live(options: _many)));
      await _open(tester);
      expect(_listbox(tester).highlighted, 0);
      await _key(tester, LogicalKeyboardKey.end);
      expect(_listbox(tester).highlighted, 29);
      expect(find.widgetWithText(ListboxOption, 'Option 29'), findsOneWidget);
      await _key(tester, LogicalKeyboardKey.home);
      expect(_listbox(tester).highlighted, 0);
      await _key(tester, LogicalKeyboardKey.pageDown);
      expect(_listbox(tester).highlighted, 10);
      await _key(tester, LogicalKeyboardKey.pageUp);
      expect(_listbox(tester).highlighted, 0);
      await _key(tester, LogicalKeyboardKey.arrowUp);
      expect(_listbox(tester).highlighted, 29, reason: 'arrows wrap');
    });

    testWidgets('Tab away closes the list and keeps the label', (tester) async {
      await tester.pumpWidget(
        _host(
          Column(
            children: [
              _live(initial: 'a', clearable: true),
              const TextField(key: Key('next')),
            ],
          ),
        ),
      );
      await _open(tester);
      await tester.enterText(_filter, 'ba');
      await tester.pumpAndSettle();
      expect(find.byType(ListboxOption), findsWidgets);

      // Onto the clear button, a stop of its own beside the button.
      await _key(tester, LogicalKeyboardKey.tab);
      expect(find.byType(ListboxOption), findsNothing);
      expect(_focusIn<ClearButton>(), isTrue);
      expect(_shown(tester), 'Apple');
      await _key(tester, LogicalKeyboardKey.tab);
      expect(
        FocusManager.instance.primaryFocus?.context
            ?.findAncestorWidgetOfExactType<TextField>()
            ?.key,
        const Key('next'),
      );
    });

    testWidgets('the arrows left and right move the caret in the box', (
      tester,
    ) async {
      await tester.pumpWidget(_host(_live(initial: 'b')));
      await _open(tester);
      await tester.enterText(_filter, 'ban');
      await tester.pumpAndSettle();
      final controller = tester.widget<TextField>(_filter).controller!;
      controller.selection = const TextSelection.collapsed(offset: 3);
      await _key(tester, LogicalKeyboardKey.arrowLeft);
      expect(controller.selection.baseOffset, 2);
      await _key(tester, LogicalKeyboardKey.arrowRight);
      expect(controller.selection.baseOffset, 3);
      expect(find.byType(ListboxOption), findsOneWidget, reason: 'still open');
    });
  });

  group('placement', () {
    testWidgets('the list is the button’s width, at least 200', (tester) async {
      for (final (width, expected) in [(360.0, 360.0), (160.0, 200.0)]) {
        await tester.pumpWidget(_host(_live(), width: width));
        await _open(tester);
        expect(tester.getSize(find.byType(PopoverMenuSurface)).width, expected);
        await _key(tester, LogicalKeyboardKey.escape);
      }
    });

    testWidgets('width sets the button’s, whatever room it has', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const Row(
            children: [Select<String>(options: _fruit, value: 'a', width: 120)],
          ),
        ),
      );
      expect(tester.getSize(_button).width, 120);
    });

    testWidgets('right to left, a wider list lines up with the start', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          Directionality(textDirection: TextDirection.rtl, child: _live()),
          width: 160,
        ),
      );
      await _open(tester);
      final button = tester.getRect(_button);
      final menu = tester.getRect(find.byType(PopoverMenuSurface));
      expect(menu.width, 200);
      expect(menu.right, button.right);
    });

    testWidgets('near the bottom it opens above the button', (tester) async {
      tester.view.physicalSize = const Size(600, 400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(defaultTokens),
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: SizedBox(width: 300, child: _live(options: _many)),
              ),
            ),
          ),
        ),
      );
      await _open(tester);
      final button = tester.getRect(_button);
      final menu = tester.getRect(find.byType(PopoverMenuSurface));
      expect(menu.bottom, lessThanOrEqualTo(button.top));
      expect(menu.top, greaterThanOrEqualTo(0));
    });
  });

  group('semantics', () {
    testWidgets('the button reports expanded; rows their selection', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_host(_live(initial: 'b')));
      final button = find.text('Banana');
      expect(
        tester.getSemantics(button),
        isSemantics(
          label: 'Banana',
          isButton: true,
          hasExpandedState: true,
          isExpanded: false,
        ),
      );
      await _open(tester);
      expect(
        tester.getSemantics(find.descendant(of: _button, matching: button)),
        isSemantics(hasExpandedState: true, isExpanded: true),
      );
      expect(
        tester.getSemantics(find.widgetWithText(ListboxOption, 'Banana')),
        isSemantics(
          label: 'Banana',
          hint: '2 of 3',
          isButton: true,
          hasSelectedState: true,
          isSelected: true,
          isFocused: true,
        ),
      );
      expect(
        tester.getSemantics(find.widgetWithText(ListboxOption, 'Apple')),
        isSemantics(isSelected: false, isFocused: false),
      );
      handle.dispose();
    });

    testWidgets('semanticLabel is read ahead of the value', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          const Select<String>(
            options: _fruit,
            value: 'b',
            semanticLabel: 'Fruit',
          ),
        ),
      );
      final label = tester.getSemantics(find.text('Banana')).label;
      expect(label.indexOf('Fruit'), 0);
      expect(label, contains('Banana'));
      handle.dispose();
    });
  });

  group('state', () {
    testWidgets('with a value, the clear sits just before the chevron', (
      tester,
    ) async {
      await tester.pumpWidget(_host(_live(initial: 'a', clearable: true)));
      final clear = tester.getRect(find.byType(ClearButton));
      final chevron = tester.getRect(find.byType(FieldChevron));
      final button = tester.getRect(_button);
      expect(clear.right, chevron.left, reason: 'adjacent 24px slots');
      expect(clear.center.dy, chevron.center.dy);
      // The chevron's glyph ends fieldPaddingX in, as a FieldTrigger's does.
      final glyph = tester.getRect(
        find.descendant(
          of: find.byType(FieldChevron),
          matching: find.byType(Icon),
        ),
      );
      expect(button.right - glyph.right, defaultTokens.sizes.fieldPaddingX);

      await tester.pumpWidget(_host(_live(clearable: true)));
      expect(find.byType(ClearButton), findsNothing);
      expect(find.byType(FieldChevron), findsOneWidget);
    });

    testWidgets('read-only stays focusable and never opens', (tester) async {
      await tester.pumpWidget(
        _host(
          Select<String>(
            value: 'b',
            onChanged: (_) {},
            readOnly: true,
            options: _fruit,
          ),
        ),
      );
      expect(
        tester.widget<FieldChrome>(find.byType(FieldChrome)).readOnly,
        true,
      );
      expect(find.byType(ClearButton), findsNothing);
      expect(find.byIcon(Icons.keyboard_arrow_down_rounded), findsNothing);

      await _key(tester, LogicalKeyboardKey.tab);
      expect(_focusIn<FieldTrigger>(), isTrue);
      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(find.byType(ListboxOption), findsNothing);
    });

    testWidgets('enabled: false and a disabled scope disable it', (
      tester,
    ) async {
      for (final child in [
        Select<String>(
          value: 'b',
          onChanged: (_) {},
          options: _fruit,
          enabled: false,
        ),
        FieldStateScope(
          enabled: false,
          child: Select<String>(value: 'b', onChanged: (_) {}, options: _fruit),
        ),
      ]) {
        await tester.pumpWidget(_host(child));
        expect(
          tester.widget<FieldChrome>(find.byType(FieldChrome)).enabled,
          isFalse,
        );
        await tester.tap(_button, warnIfMissed: false);
        await tester.pumpAndSettle();
        expect(find.byType(ListboxOption), findsNothing);
      }
    });

    testWidgets('an invalid scope draws the error outline', (tester) async {
      await tester.pumpWidget(
        _host(
          FieldStateScope(
            invalid: true,
            child: Select<String>(
              value: 'b',
              onChanged: (_) {},
              options: _fruit,
            ),
          ),
        ),
      );
      expect(
        tester.widget<FieldChrome>(find.byType(FieldChrome)).invalid,
        isTrue,
      );
    });

    testWidgets('size sets the button’s height', (tester) async {
      await tester.pumpWidget(
        _host(
          Select<String>(
            value: 'b',
            onChanged: (_) {},
            options: _fruit,
            size: ControlSize.small,
          ),
        ),
      );
      expect(tester.getSize(_button).height, defaultTokens.sizes.small);
    });

    testWidgets('focusNode and autofocus reach the button', (tester) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      await tester.pumpWidget(
        _host(
          Select<String>(
            value: 'b',
            onChanged: (_) {},
            options: _fruit,
            focusNode: node,
            autofocus: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(node.hasPrimaryFocus, isTrue);
      expect(_focusIn<FieldTrigger>(), isTrue);
    });
  });
}
