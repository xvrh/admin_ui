import 'dart:async';

import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// A select that makes a value of text typed in its filter box that no
// option is labelled.

const _clients = [
  SelectOption(value: 'acme', label: 'Acme Labs'),
  SelectOption(value: 'globex', label: 'Globex'),
  SelectOption(value: 'initech', label: 'Initech'),
];

Widget _host(Widget child) => MaterialApp(
  theme: buildAppTheme(defaultTokens),
  home: Scaffold(
    body: Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.only(top: 40),
        child: SizedBox(width: 300, child: child),
      ),
    ),
  ),
);

/// A select over [_clients] that keeps what it is told.
class _Live extends StatefulWidget {
  final String? initial;
  final Future<SelectOption<String>?> Function(
    BuildContext context,
    String text,
  )
  onCreate;
  final Future<List<SelectOption<String>>> Function(String)? onSearch;
  final bool Function(String)? canCreate;
  final String Function(String)? createLabel;
  final List<String?> picked;

  const _Live({
    this.initial,
    required this.onCreate,
    this.onSearch,
    this.canCreate,
    this.createLabel,
    required this.picked,
  });

  @override
  State<_Live> createState() => _LiveState();
}

class _LiveState extends State<_Live> {
  late String? _value = widget.initial;

  @override
  Widget build(BuildContext context) => Select<String>(
    value: _value,
    options: widget.onSearch == null ? _clients : const [],
    onSearch: widget.onSearch,
    labelFor: (v) => _clients.firstWhere((o) => o.value == v).label,
    onChanged: (v) {
      setState(() => _value = v);
      widget.picked.add(v);
    },
    onCreate: (text) => widget.onCreate(context, text),
    canCreate: widget.canCreate,
    createLabel: widget.createLabel,
  );
}

Finder get _box => find.descendant(
  of: find.byType(ListboxMenu),
  matching: find.byType(TextField),
);

Finder get _button => find.byType(FieldTrigger);

Finder get _spinner => find.byType(Spinner);

/// What the button shows.
String _text(WidgetTester tester) => tester
    .widget<Text>(
      find.descendant(of: _button, matching: find.byType(Text)).first,
    )
    .data!;

String _typed(WidgetTester tester) =>
    tester.widget<TextField>(_box).controller!.text;

/// The options drawn, top to bottom.
List<String> _rows(WidgetTester tester) {
  final rows = find.byType(ListboxOption);
  final options = [
    for (final (i, e) in rows.evaluate().indexed)
      ((e.widget as ListboxOption).label, tester.getTopLeft(rows.at(i)).dy),
  ]..sort((a, b) => a.$2.compareTo(b.$2));
  return [for (final o in options) o.$1];
}

bool _highlighted(WidgetTester tester, String label) =>
    tester
        .widget<ListboxOption>(
          find.byWidgetPredicate((w) => w is ListboxOption && w.label == label),
        )
        .controller
        .highlighted ==
    tester
        .widget<ListboxOption>(
          find.byWidgetPredicate((w) => w is ListboxOption && w.label == label),
        )
        .index;

/// Opens the list, if it is closed, and types [text] in its filter box.
Future<void> _type(WidgetTester tester, String text) async {
  if (find.byType(ListboxMenu).evaluate().isEmpty) {
    await tester.tap(_button);
    await tester.pumpAndSettle();
  }
  await tester.enterText(_box, text);
  await tester.pump();
}

Future<void> _enter(WidgetTester tester) async {
  await tester.sendKeyEvent(LogicalKeyboardKey.enter);
  await tester.pump();
}

void main() {
  late List<String?> picked;
  late List<String> asked;

  setUp(() {
    picked = [];
    asked = [];
  });

  testWidgets('after the matches, the list offers to add the text', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(_Live(onCreate: (_, _) async => null, picked: picked)),
    );
    await _type(tester, 'Acme');
    expect(_rows(tester), ['Acme Labs', 'Create “Acme”']);
    expect(_highlighted(tester, 'Acme Labs'), isTrue, reason: 'the match');
  });

  testWidgets('with no match it is the whole list, highlighted, and Enter '
      'creates: the option and the button wait, then pick what comes', (
    tester,
  ) async {
    final made = Completer<SelectOption<String>?>();
    await tester.pumpWidget(
      _host(
        _Live(
          onCreate: (_, text) {
            asked.add(text);
            return made.future;
          },
          picked: picked,
        ),
      ),
    );
    await _type(tester, 'Umbrella');
    expect(_rows(tester), ['Create “Umbrella”']);
    expect(_highlighted(tester, 'Create “Umbrella”'), isTrue);

    await _enter(tester);
    expect(asked, ['Umbrella']);
    expect(_rows(tester), ['Create “Umbrella”'], reason: 'the list stays');
    final row = tester.widget<ListboxOption>(find.byType(ListboxOption));
    expect(row.enabled, isFalse, reason: 'no pick while it waits');
    expect(
      find.descendant(of: find.byType(ListboxOption), matching: _spinner),
      findsOne,
    );
    expect(_text(tester), 'Umbrella', reason: 'the button shows the text');
    expect(find.descendant(of: _button, matching: _spinner), findsOne);
    expect(find.byType(FieldChevron), findsNothing);
    await tester.enterText(_box, 'Other');
    await tester.pump();
    expect(
      tester.widget<ListboxOption>(find.byType(ListboxOption).last).enabled,
      isFalse,
      reason: 'typing meanwhile lets no row take a pick',
    );

    made.complete(
      const SelectOption(value: 'umbrella', label: 'Umbrella Corp'),
    );
    await tester.pumpAndSettle();
    expect(picked, ['umbrella']);
    expect(_text(tester), 'Umbrella Corp', reason: 'its label, kept');
    expect(find.byType(ListboxOption), findsNothing, reason: 'closed');
    expect(_spinner, findsNothing);
    expect(find.byType(FieldChevron), findsOne);
  });

  testWidgets('a click on the offer creates', (tester) async {
    await tester.pumpWidget(
      _host(
        _Live(
          onCreate: (_, text) async {
            asked.add(text);
            return SelectOption(value: 'new', label: text);
          },
          picked: picked,
        ),
      ),
    );
    await _type(tester, 'Acme');
    await tester.tap(find.text('Create “Acme”'));
    await tester.pumpAndSettle();
    expect(asked, ['Acme']);
    expect(picked, ['new']);
    expect(_text(tester), 'Acme');
  });

  testWidgets('text an option is labelled, letter case aside, is no offer, '
      'and the text is trimmed', (tester) async {
    await tester.pumpWidget(
      _host(
        _Live(
          onCreate: (_, text) async {
            asked.add(text);
            return null;
          },
          picked: picked,
        ),
      ),
    );
    await _type(tester, 'globex');
    expect(_rows(tester), ['Globex']);
    await tester.enterText(_box, '  Umbrella  ');
    await tester.pump();
    expect(_rows(tester), ['Create “Umbrella”']);
    await _enter(tester);
    expect(asked, ['Umbrella']);
  });

  testWidgets('canCreate keeps text it refuses from the list, and '
      'createLabel names the offer', (tester) async {
    await tester.pumpWidget(
      _host(
        _Live(
          onCreate: (_, _) async => null,
          canCreate: (text) => text.contains('@'),
          createLabel: (text) => 'Invite $text',
          picked: picked,
        ),
      ),
    );
    await _type(tester, 'sam');
    expect(_rows(tester), isEmpty);
    expect(find.text('No matches'), findsOne);
    await tester.enterText(_box, 'sam@example.com');
    await tester.pump();
    expect(_rows(tester), ['Invite sam@example.com']);
  });

  testWidgets('null adds nothing: the list is as it was, and the button '
      'shows the selected label again', (tester) async {
    await tester.pumpWidget(
      _host(
        _Live(
          initial: 'globex',
          onCreate: (_, _) async => null,
          picked: picked,
        ),
      ),
    );
    await _type(tester, 'Umbrella');
    await _enter(tester);
    await tester.pumpAndSettle();
    expect(picked, isEmpty);
    expect(_rows(tester), ['Create “Umbrella”']);
    expect(_typed(tester), 'Umbrella');
    expect(_text(tester), 'Globex');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(ListboxOption), findsNothing);
    expect(_text(tester), 'Globex');
  });

  testWidgets('a throw turns the offer into the failure, highlighted; a '
      'click or Enter tries again, and typing drops it', (tester) async {
    var fail = true;
    await tester.pumpWidget(
      _host(
        _Live(
          onCreate: (_, text) async {
            asked.add(text);
            if (fail) throw StateError('offline');
            return SelectOption(value: 'umbrella', label: text);
          },
          picked: picked,
        ),
      ),
    );
    await _type(tester, 'Umbrella');
    await _enter(tester);
    await tester.pumpAndSettle();
    expect(_rows(tester), ['Couldn’t create “Umbrella”']);
    expect(_highlighted(tester, 'Couldn’t create “Umbrella”'), isTrue);
    expect(find.text('Retry'), findsOne);
    expect(_typed(tester), 'Umbrella');
    expect(_text(tester), 'Select…');
    expect(picked, isEmpty);

    fail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(asked, ['Umbrella', 'Umbrella']);
    expect(picked, ['umbrella']);

    // Enter retries too, and typing drops the failure.
    fail = true;
    await _type(tester, 'Hooli');
    await _enter(tester);
    await tester.pumpAndSettle();
    expect(find.text('Couldn’t create “Hooli”'), findsOne);
    fail = false;
    await _enter(tester);
    await tester.pumpAndSettle();
    expect(picked.last, 'umbrella');
    expect(_text(tester), 'Hooli');

    fail = true;
    await _type(tester, 'Pied');
    await _enter(tester);
    await tester.pumpAndSettle();
    await tester.enterText(_box, 'Piper');
    await tester.pump();
    expect(find.text('Couldn’t create “Pied”'), findsNothing);
    expect(_rows(tester), ['Create “Piper”']);
  });

  testWidgets('a dialog it opens takes the focus, and its answer is picked', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        _Live(
          onCreate: (context, text) => showDialog<SelectOption<String>>(
            context: context,
            builder: (dialog) => Center(
              child: TextButton(
                autofocus: true,
                onPressed: () => Navigator.of(
                  dialog,
                ).pop(SelectOption(value: 'invited', label: 'Invited: $text')),
                child: const Text('Invite'),
              ),
            ),
          ),
          picked: picked,
        ),
      ),
    );
    await _type(tester, 'sam@example.com');
    await _enter(tester);
    // The button's spinner turns until the dialog answers.
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Invite'), findsOne);
    expect(find.byType(ListboxMenu), findsNothing, reason: 'the list closed');
    expect(_text(tester), 'sam@example.com');
    expect(find.descendant(of: _button, matching: _spinner), findsOne);
    await tester.tap(find.text('Invite'));
    await tester.pumpAndSettle();
    expect(picked, ['invited']);
    expect(_text(tester), 'Invited: sam@example.com');
    expect(
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<FieldTrigger>(),
      isNotNull,
      reason: 'back on the button',
    );
  });

  testWidgets('with onSearch, the offer follows the results, none while a '
      'search runs, and Enter then adds', (tester) async {
    final searches = <Completer<List<SelectOption<String>>>>[];
    await tester.pumpWidget(
      _host(
        _Live(
          onSearch: (query) {
            final c = Completer<List<SelectOption<String>>>();
            searches.add(c);
            return c.future;
          },
          onCreate: (_, text) async {
            asked.add(text);
            return SelectOption(value: 'new', label: text);
          },
          picked: picked,
        ),
      ),
    );
    await tester.tap(_button);
    await tester.pump();
    searches.last.complete(_clients);
    await tester.pumpAndSettle();
    await tester.enterText(_box, 'Umbrella');
    await tester.pump();
    expect(_rows(tester).where((r) => r.startsWith('Create')), isEmpty);
    await _enter(tester);
    expect(asked, isEmpty, reason: 'waits for the results');
    searches.last.complete(const []);
    await tester.pumpAndSettle();
    expect(asked, ['Umbrella']);
    expect(picked, ['new']);
  });

  testWidgets('without onCreate nothing is offered', (tester) async {
    await tester.pumpWidget(
      _host(
        Select<String>(options: _clients, searchable: true, onChanged: (_) {}),
      ),
    );
    await _type(tester, 'Umbrella');
    expect(find.byType(ListboxOption), findsNothing);
    expect(find.text('No matches'), findsOne);
  });
}
