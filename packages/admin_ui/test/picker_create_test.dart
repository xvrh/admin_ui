import 'dart:async';

import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// A select, a multi-select and a reference field that make a value of text
// typed into them, as a combobox does (combobox_create_test.dart).

const _clients = [
  SelectOption(value: 'acme', label: 'Acme Labs'),
  SelectOption(value: 'globex', label: 'Globex'),
  SelectOption(value: 'initech', label: 'Initech'),
];

Future<void> _pump(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(defaultTokens),
      home: Scaffold(
        body: Align(
          alignment: AlignmentDirectional.topStart,
          child: SizedBox(
            width: 480,
            child: Padding(padding: const EdgeInsets.all(24), child: child),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _inMenu(Finder matching) =>
    find.descendant(of: find.byType(PopoverMenuSurface), matching: matching);

Finder get _filter => _inMenu(find.byType(TextField));

/// The rows of the open list, top to bottom.
List<String> _rows(WidgetTester tester) {
  final rows = find.byType(ListboxOption);
  final options = [
    for (final (i, e) in rows.evaluate().indexed)
      ((e.widget as ListboxOption).label, tester.getTopLeft(rows.at(i)).dy),
  ]..sort((a, b) => a.$2.compareTo(b.$2));
  return [for (final o in options) o.$1];
}

/// Whether the row labelled [label] is the highlighted one.
bool _highlighted(WidgetTester tester, String label) {
  final row = tester.widget<ListboxOption>(
    find.byWidgetPredicate((w) => w is ListboxOption && w.label == label),
  );
  return row.controller.highlighted == row.index;
}

/// Whether the open list waits on its creating row: a spinner in it, and no
/// row taking a pick.
bool _waiting(WidgetTester tester) {
  final rows = tester.widgetList<ListboxOption>(find.byType(ListboxOption));
  return _inMenu(find.byType(Spinner)).evaluate().isNotEmpty &&
      rows.every((r) => !r.enabled);
}

Future<void> _type(WidgetTester tester, String text) async {
  await tester.enterText(_filter, text);
  await tester.pump();
}

Future<void> _enter(WidgetTester tester) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await tester.pump();
}

class const _Person(final String id, final String name);

const _people = [
  _Person('p-1', 'Ada Lovelace'),
  _Person('p-2', 'Grace Hopper'),
  _Person('p-3', 'Alan Turing'),
];

Future<ReferencePage<_Person>> _search(String query, {String? cursor}) async {
  final q = query.toLowerCase();
  return ReferencePage([
    for (final p in _people)
      if (p.name.toLowerCase().contains(q)) p,
  ]);
}

void main() {
  late LocalScope scope;
  setUp(() => scope = LocalScope());
  tearDown(() => scope.dispose());

  group('SelectField', () {
    late ValueCell<String> cell;
    late List<String> asked;
    setUp(() {
      cell = scope.text('client');
      asked = [];
    });

    Widget field({
      required Future<SelectOption<String>?> Function(String) onCreate,
      bool Function(String)? canCreate,
      String Function(String)? createLabel,
    }) => SelectField(
      cell,
      label: 'Client',
      options: _clients,
      onCreate: (text) {
        asked.add(text);
        return onCreate(text);
      },
      canCreate: canCreate,
      createLabel: createLabel,
    );

    Future<void> open(WidgetTester tester) async {
      await tester.tap(find.text('Select…'));
      await tester.pumpAndSettle();
    }

    testWidgets('its filter box shows, and after the matches the list '
        'offers to create the text', (tester) async {
      await _pump(tester, field(onCreate: (_) async => null));
      await open(tester);
      expect(_filter, findsOne, reason: 'three options, and still a box');
      expect(find.text('Filter or add…'), findsOne);
      await _type(tester, 'Acme');
      expect(_rows(tester), ['Acme Labs', 'Create “Acme”']);
      expect(_highlighted(tester, 'Acme Labs'), isTrue);
    });

    testWidgets('alone and highlighted, Enter creates it: the list waits on '
        'its row, then closes on the new option', (tester) async {
      final made = Completer<SelectOption<String>?>();
      await _pump(tester, field(onCreate: (_) => made.future));
      await open(tester);
      await _type(tester, '  Umbrella ');
      expect(_rows(tester), ['Create “Umbrella”']);
      expect(_highlighted(tester, 'Create “Umbrella”'), isTrue);

      await _enter(tester);
      await tester.pump(const Duration(milliseconds: 300));
      expect(asked, ['Umbrella']);
      expect(_rows(tester), ['Create “Umbrella”'], reason: 'the list stays');
      expect(_waiting(tester), isTrue);

      made.complete(const SelectOption(value: 'umbrella', label: 'Umbrella'));
      await tester.pumpAndSettle();
      expect(cell.value, 'umbrella');
      expect(find.byType(PopoverMenuSurface), findsNothing);
      expect(find.text('Umbrella'), findsOne, reason: 'its label, kept');
      expect(find.byType(Spinner), findsNothing);
    });

    testWidgets('an option labelled so, letter case aside, is no offer', (
      tester,
    ) async {
      await _pump(tester, field(onCreate: (_) async => null));
      await open(tester);
      await _type(tester, 'globex');
      expect(_rows(tester), ['Globex']);
    });

    testWidgets('canCreate keeps text it refuses out, and createLabel names '
        'the offer', (tester) async {
      await _pump(
        tester,
        field(
          onCreate: (_) async => null,
          canCreate: (text) => text.contains('@'),
          createLabel: (text) => 'Invite $text',
        ),
      );
      await open(tester);
      await _type(tester, 'sam');
      expect(_rows(tester), isEmpty);
      await _type(tester, 'sam@example.com');
      expect(_rows(tester), ['Invite sam@example.com']);
    });

    testWidgets('null adds nothing: the list is as it was', (tester) async {
      cell.set('globex');
      await _pump(tester, field(onCreate: (_) async => null));
      await tester.tap(find.text('Globex'));
      await tester.pumpAndSettle();
      await _type(tester, 'Umbrella');
      await _enter(tester);
      await tester.pumpAndSettle();
      expect(cell.value, 'globex');
      expect(_rows(tester), ['Create “Umbrella”']);
      expect(_waiting(tester), isFalse);
    });

    testWidgets('a throw turns the row into the failure, highlighted; Enter '
        'tries again, and typing drops it', (tester) async {
      var fail = true;
      await _pump(
        tester,
        field(
          onCreate: (text) async {
            if (fail) throw StateError('offline');
            return SelectOption(value: 'new', label: text);
          },
        ),
      );
      await open(tester);
      await _type(tester, 'Umbrella');
      await _enter(tester);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(_filter).controller!.text, 'Umbrella');
      expect(_rows(tester), ['Couldn’t create “Umbrella”']);
      expect(_highlighted(tester, 'Couldn’t create “Umbrella”'), isTrue);
      expect(find.text('Retry'), findsOne);

      await _type(tester, 'Umbrell');
      expect(_rows(tester), ['Create “Umbrell”']);
      await _type(tester, 'Umbrella');
      expect(_rows(tester), ['Create “Umbrella”']);
      await _enter(tester);
      await tester.pumpAndSettle();
      expect(_rows(tester), ['Couldn’t create “Umbrella”']);

      fail = false;
      await _enter(tester);
      await tester.pumpAndSettle();
      expect(asked, ['Umbrella', 'Umbrella', 'Umbrella']);
      expect(cell.value, 'new');
    });

    testWidgets('a dialog onCreate opens takes the focus and closes the '
        'list; its answer is selected', (tester) async {
      await _pump(
        tester,
        Builder(
          builder: (context) => SelectField(
            cell,
            label: 'Client',
            options: _clients,
            onCreate: (text) => showDialog<SelectOption<String>>(
              context: context,
              builder: (dialog) => Center(
                child: TextButton(
                  autofocus: true,
                  onPressed: () =>
                      Navigator.of(dialog)
                          .pop(SelectOption(value: 'new', label: 'New: $text')),
                  child: const Text('Add the client'),
                ),
              ),
            ),
          ),
        ),
      );
      await open(tester);
      await _type(tester, 'Umbrella');
      await _enter(tester);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(PopoverMenuSurface), findsNothing);
      expect(find.text('Umbrella'), findsOne, reason: 'the box waits on it');
      await tester.tap(find.text('Add the client'));
      await tester.pumpAndSettle();
      expect(cell.value, 'new');
      expect(find.text('New: Umbrella'), findsOne);
    });

    testWidgets('without onCreate, a short list has no filter box', (
      tester,
    ) async {
      await _pump(
        tester,
        SelectField(cell, label: 'Client', options: _clients),
      );
      await open(tester);
      expect(_filter, findsNothing);
    });
  });

  group('reopened on the text a creation failed on, the next letter follows '
      'it:', () {
    /// Creates 'Umbrell' in a dialog, which closes the list, and lets it
    /// fail.
    Future<void> failUnderDialog(
      WidgetTester tester,
      Widget Function(Future<Never> Function(BuildContext context) create)
      field,
    ) async {
      await _pump(
        tester,
        field((context) async {
          await showConfirmDialog(
            context,
            title: 'New client',
            message: 'It is not sent.',
          );
          throw StateError('offline');
        }),
      );
      await tester.tap(find.text('Select…'));
      await tester.pumpAndSettle();
      await _type(tester, 'Umbrell');
      await _enter(tester);
      // The button's spinner turns under the dialog.
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(PopoverMenuSurface), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      expect(_inMenu(find.text('Couldn’t create “Umbrell”')), findsOne);
      final box = tester.state<EditableTextState>(
        _inMenu(find.byType(EditableText)),
      );
      expect(box.widget.focusNode.hasPrimaryFocus, isTrue);
      expect(
        box.textEditingValue,
        const TextEditingValue(
          text: 'Umbrell',
          selection: TextSelection.collapsed(offset: 7),
        ),
      );
    }

    const desktops = TargetPlatformVariant({
      TargetPlatform.macOS,
      TargetPlatform.windows,
    });

    testWidgets('SelectField', (tester) async {
      await failUnderDialog(
        tester,
        (create) => Builder(
          builder: (context) => SelectField(
            scope.text('client'),
            label: 'Client',
            options: _clients,
            onCreate: (_) => create(context),
          ),
        ),
      );
    }, variant: desktops);

    testWidgets('MultiSelectField', (tester) async {
      await failUnderDialog(
        tester,
        (create) => Builder(
          builder: (context) => MultiSelectField(
            scope.list('clients'),
            label: 'Clients',
            options: _clients,
            onCreate: (_) => create(context),
          ),
        ),
      );
    }, variant: desktops);
  });

  group('MultiSelectField', () {
    late ValueCell<List<String>> cell;
    setUp(() => cell = scope.list('clients'));

    testWidgets('the offer comes after the matches; picked, the list waits '
        'on its row, then adds the new option as a token', (tester) async {
      final made = Completer<SelectOption<String>?>();
      await _pump(
        tester,
        MultiSelectField(
          cell,
          label: 'Clients',
          options: _clients,
          onCreate: (_) => made.future,
        ),
      );
      await tester.tap(find.text('Select…'));
      await tester.pumpAndSettle();
      await _type(tester, 'Acme');
      expect(_rows(tester), ['Acme Labs', 'Create “Acme”']);
      await _type(tester, 'Umbrella');
      expect(_rows(tester), ['Create “Umbrella”']);
      expect(_highlighted(tester, 'Create “Umbrella”'), isTrue);

      await _enter(tester);
      await tester.pump(const Duration(milliseconds: 300));
      expect(_rows(tester), ['Create “Umbrella”']);
      expect(_waiting(tester), isTrue);

      made.complete(
        const SelectOption(value: 'umbrella', label: 'Umbrella Corp'),
      );
      await tester.pumpAndSettle();
      expect(cell.value, ['umbrella']);
      expect(find.text('Umbrella Corp'), findsOne, reason: 'its token');
      expect(tester.widget<TextField>(_filter).controller!.text, isEmpty);
      expect(_rows(tester), ['Acme Labs', 'Globex', 'Initech']);
    });

    testWidgets('a throw turns the row into the failure, highlighted', (
      tester,
    ) async {
      await _pump(
        tester,
        MultiSelectField(
          cell,
          label: 'Clients',
          options: _clients,
          onCreate: (_) async => throw StateError('offline'),
        ),
      );
      await tester.tap(find.text('Select…'));
      await tester.pumpAndSettle();
      await _type(tester, 'Umbrella');
      await _enter(tester);
      await tester.pumpAndSettle();
      expect(_rows(tester), ['Couldn’t create “Umbrella”']);
      expect(_highlighted(tester, 'Couldn’t create “Umbrella”'), isTrue);
      expect(cell.value, isEmpty);
    });

    test('creatable and onCreate are one or the other', () {
      expect(
        () => MultiSelectBody(
          options: _clients,
          creatable: true,
          onCreate: (_) async => null,
        ),
        throwsAssertionError,
      );
    });
  });

  group('a reference field', () {
    late List<List<String>> resolved;
    setUp(() => resolved = []);

    Future<List<_Person>> resolve(Iterable<String> ids) async {
      resolved.add(ids.toList());
      return [
        for (final p in _people)
          if (ids.contains(p.id)) p,
      ];
    }

    Widget single(
      ValueCell<String?> cell, {
      required Future<_Person?> Function(String) onCreate,
      bool Function(String)? canCreate,
    }) => SingleReferenceField<_Person, String>(
      cell,
      label: 'Manager',
      addLabel: 'Choose a manager',
      idOf: (p) => p.id,
      resolve: resolve,
      search: _search,
      tile: (_, p) => Text(p.name),
      onCreate: onCreate,
      canCreate: canCreate,
      createLabel: (text) => 'Invite $text',
    );

    Future<void> search(WidgetTester tester, String text) async {
      await tester.enterText(_filter, text);
      await tester.pump();
      expect(
        find.text('Invite $text'),
        findsNothing,
        reason: 'not before the search answers',
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
    }

    testWidgets('once the search answers, its results end in the offer', (
      tester,
    ) async {
      final cell = scope.textOrNull('manager');
      await _pump(tester, single(cell, onCreate: (_) async => null));
      await tester.tap(find.text('Choose a manager'));
      await tester.pumpAndSettle();
      await search(tester, 'Ada');
      expect(_inMenu(find.text('Ada Lovelace')), findsOne);
      final offer = tester.getTopLeft(_inMenu(find.text('Invite Ada')));
      expect(
        offer.dy,
        greaterThan(tester.getTopLeft(_inMenu(find.text('Ada Lovelace'))).dy),
      );
    });

    testWidgets('with no result it stands alone, Enter creates it, the row '
        'waits, and the record is linked without a resolve', (tester) async {
      final cell = scope.textOrNull('manager');
      final made = Completer<_Person?>();
      final asked = <String>[];
      await _pump(
        tester,
        single(
          cell,
          onCreate: (text) {
            asked.add(text);
            return made.future;
          },
        ),
      );
      await tester.tap(find.text('Choose a manager'));
      await tester.pumpAndSettle();
      await search(tester, 'sam@example.com');
      expect(_inMenu(find.text('Invite sam@example.com')), findsOne);

      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump(const Duration(milliseconds: 300));
      expect(asked, ['sam@example.com']);
      expect(_inMenu(find.text('Invite sam@example.com')), findsOne);
      expect(_inMenu(find.byType(Spinner)), findsOne);

      made.complete(const _Person('p-9', 'Sam (invited)'));
      await tester.pumpAndSettle();
      expect(find.byType(PopoverMenuSurface), findsNothing);
      expect(cell.value, 'p-9');
      expect(find.text('Sam (invited)'), findsOne);
      expect(resolved, isEmpty);
    });

    testWidgets('canCreate keeps text it refuses out', (tester) async {
      final cell = scope.textOrNull('manager');
      await _pump(
        tester,
        single(
          cell,
          onCreate: (_) async => null,
          canCreate: (text) => text.contains('@'),
        ),
      );
      await tester.tap(find.text('Choose a manager'));
      await tester.pumpAndSettle();
      await search(tester, 'sam');
      expect(_inMenu(find.text('Invite sam')), findsNothing);
      expect(_inMenu(find.text('No results')), findsOne);
    });

    testWidgets('a throw turns the row into the failure; a tap tries again, '
        'and a list links the record', (tester) async {
      final list = scope.list('managers');
      var fail = true;
      await _pump(
        tester,
        ReferenceField<_Person, String>(
          list,
          label: 'Managers',
          addLabel: 'Add a manager',
          idOf: (p) => p.id,
          resolve: resolve,
          search: _search,
          tile: (_, p) => Text(p.name),
          seed: _people,
          onCreate: (text) async {
            if (fail) throw StateError('offline');
            return _Person('p-9', text);
          },
        ),
      );
      list.set(['p-1']);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Add a manager'));
      await tester.pumpAndSettle();
      await search(tester, 'Sam');
      await tester.tap(_inMenu(find.text('Create “Sam”')));
      await tester.pumpAndSettle();
      expect(_inMenu(find.text('Couldn’t create “Sam”')), findsOne);
      expect(tester.widget<TextField>(_filter).controller!.text, 'Sam');

      fail = false;
      await tester.tap(_inMenu(find.text('Couldn’t create “Sam”')));
      await tester.pumpAndSettle();
      expect(list.value, ['p-1', 'p-9']);
      expect(find.byType(PopoverMenuSurface), findsNothing);
      expect(find.text('Sam'), findsOne);
    });
  });
}
