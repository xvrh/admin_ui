import 'package:admin_ui/src/forms/insert_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _entries = [
  InsertPickerEntry(
    id: 'hero',
    label: 'Hero',
    description: 'Big banner',
    icon: Icons.image,
    category: 'Marketing',
    keywords: ['banner'],
  ),
  InsertPickerEntry(
    id: 'cta',
    label: 'CTA band',
    description: 'Strip with a button',
    icon: Icons.campaign,
    category: 'Marketing',
  ),
  InsertPickerEntry(
    id: 'prose',
    label: 'Prose',
    description: 'Rich text',
    icon: Icons.notes,
    category: 'Content',
  ),
];

Widget _host({
  required ValueChanged<InsertPickerEntry> onSelect,
  VoidCallback? onDismiss,
  void Function(String, InsertPickerDismissReason)? onDismissed,
  ValueChanged<String>? onQueryChanged,
  String initialQuery = '',
  List<InsertPickerEntry> entries = _entries,
}) => MaterialApp(
  home: Scaffold(
    body: Center(
      child: InsertPicker(
        entries: entries,
        onSelect: onSelect,
        onDismiss: onDismiss,
        onDismissed: onDismissed,
        onQueryChanged: onQueryChanged,
        initialQuery: initialQuery,
      ),
    ),
  ),
);

String _searchText(WidgetTester tester) =>
    tester.widget<TextField>(find.byType(TextField)).controller!.text;

final _withPreview = [
  InsertPickerEntry(
    id: 'hero',
    label: 'Hero',
    icon: Icons.image,
    category: 'Marketing',
    preview: (_) => const Text('LIVE-HERO'),
  ),
  const InsertPickerEntry(
    id: 'prose',
    label: 'Prose',
    icon: Icons.notes,
    category: 'Content',
  ),
];

void main() {
  testWidgets('groups entries under uppercased category headers', (
    tester,
  ) async {
    await tester.pumpWidget(_host(onSelect: (_) {}));
    await tester.pump();

    expect(find.text('MARKETING'), findsOneWidget);
    expect(find.text('CONTENT'), findsOneWidget);
    expect(find.text('Hero'), findsOneWidget);
    expect(find.text('CTA band'), findsOneWidget);
    expect(find.text('Prose'), findsOneWidget);
  });

  testWidgets('typing fuzzy-filters and drops the section headers', (
    tester,
  ) async {
    await tester.pumpWidget(_host(onSelect: (_) {}));
    await tester.enterText(find.byType(TextField), 'prose');
    await tester.pump();

    expect(find.text('Prose'), findsOneWidget);
    expect(find.text('Hero'), findsNothing);
    expect(find.text('CTA band'), findsNothing);
    expect(find.text('MARKETING'), findsNothing);
    expect(find.text('CONTENT'), findsNothing);
  });

  testWidgets('a keyword match surfaces its entry', (tester) async {
    await tester.pumpWidget(_host(onSelect: (_) {}));
    await tester.enterText(find.byType(TextField), 'banner');
    await tester.pump();

    // "banner" is only a keyword of Hero.
    expect(find.text('Hero'), findsOneWidget);
    expect(find.text('Prose'), findsNothing);
  });

  testWidgets('tapping an entry fires onSelect with it', (tester) async {
    InsertPickerEntry? picked;
    await tester.pumpWidget(_host(onSelect: (e) => picked = e));
    await tester.pump();

    await tester.tap(find.text('CTA band'));
    expect(picked?.id, 'cta');
  });

  testWidgets('arrow-down then enter commits the second visible entry', (
    tester,
  ) async {
    InsertPickerEntry? picked;
    await tester.pumpWidget(_host(onSelect: (e) => picked = e));
    await tester.pump(); // let autofocus land on the search field

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.done);

    // Visible order (empty query) is [hero, cta, prose]; down → index 1.
    expect(picked?.id, 'cta');
  });

  testWidgets(
    'an entry with a preview renders the pane and shows it selected',
    (tester) async {
      await tester.pumpWidget(_host(onSelect: (_) {}, entries: _withPreview));
      await tester.pump();

      // Hero is first → selected → its live preview + PREVIEW header show.
      expect(find.text('LIVE-HERO'), findsOneWidget);
      expect(find.text('PREVIEW'), findsOneWidget);
      // Its row carries the eye affordance somewhere in the tree.
      expect(find.byIcon(Icons.visibility_outlined), findsWidgets);
    },
  );

  testWidgets('selecting a no-preview entry shows the inline-insert hint', (
    tester,
  ) async {
    await tester.pumpWidget(_host(onSelect: (_) {}, entries: _withPreview));
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown); // → Prose
    await tester.pump();

    expect(find.text('NO PREVIEW'), findsOneWidget);
    expect(find.textContaining('Inserts inline'), findsOneWidget);
    expect(find.text('LIVE-HERO'), findsNothing);
  });

  testWidgets('escape invokes onDismiss', (tester) async {
    var dismissed = false;
    await tester.pumpWidget(
      _host(onSelect: (_) {}, onDismiss: () => dismissed = true),
    );
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    expect(dismissed, isTrue);
  });

  testWidgets('escape reports what the search held', (tester) async {
    final dismissals = <(String, InsertPickerDismissReason)>[];
    var bare = 0;
    await tester.pumpWidget(
      _host(
        onSelect: (_) {},
        onDismiss: () => bare++,
        onDismissed: (query, reason) => dismissals.add((query, reason)),
      ),
    );
    await tester.enterText(find.byType(TextField), 'quo');
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    expect(dismissals, [('quo', InsertPickerDismissReason.escape)]);
    // onDismissed takes escape in onDismiss's place: a host closes once.
    expect(bare, 0);
  });

  testWidgets(
    'backspace in an empty search dismisses, told apart from escape',
    (tester) async {
      final dismissals = <(String, InsertPickerDismissReason)>[];
      await tester.pumpWidget(
        _host(
          onSelect: (_) {},
          onDismissed: (query, reason) => dismissals.add((query, reason)),
        ),
      );
      await tester.enterText(find.byType(TextField), 'pr');
      await tester.pump();

      // A backspace with text to delete deletes it, down to an empty search.
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pump();
      expect(_searchText(tester), 'p');
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pump();
      expect(_searchText(tester), '');
      expect(dismissals, isEmpty);

      // The next one, with nothing left to delete, dismisses.
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      expect(dismissals, [('', InsertPickerDismissReason.backspace)]);
    },
  );

  testWidgets('backspace in an empty search is nothing without onDismissed', (
    tester,
  ) async {
    var dismissed = false;
    await tester.pumpWidget(
      _host(onSelect: (_) {}, onDismiss: () => dismissed = true),
    );
    await tester.pump();

    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    expect(dismissed, isFalse);
    expect(find.text('Hero'), findsOneWidget);
  });

  testWidgets('onQueryChanged follows the search as it is edited', (
    tester,
  ) async {
    final queries = <String>[];
    await tester.pumpWidget(
      _host(onSelect: (_) {}, onQueryChanged: queries.add),
    );
    await tester.enterText(find.byType(TextField), 'he');
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();

    expect(queries, ['he', 'h']);
  });

  testWidgets('a host whose barrier closes the picker knows what was typed', (
    tester,
  ) async {
    var query = '';
    String? result = 'open';
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              result = await showDialog<String>(
                context: context,
                builder: (context) => Dialog(
                  child: InsertPicker(
                    entries: _entries,
                    onSelect: (e) => Navigator.of(context).pop(e.id),
                    onQueryChanged: (q) => query = q,
                  ),
                ),
              );
            },
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'quo');
    await tester.pump();

    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
    expect(find.byType(InsertPicker), findsNothing);
    expect(result, isNull);
    expect(query, 'quo');
  });

  testWidgets('initialQuery fills the search, filters, and puts the caret '
      'after it', (tester) async {
    InsertPickerEntry? picked;
    await tester.pumpWidget(
      _host(onSelect: (e) => picked = e, initialQuery: 'pro'),
    );
    await tester.pump();

    final search = tester.widget<TextField>(find.byType(TextField));
    expect(search.controller!.value.text, 'pro');
    expect(
      search.controller!.selection,
      const TextSelection.collapsed(offset: 3),
    );
    expect(find.text('Prose'), findsOneWidget);
    expect(find.text('Hero'), findsNothing);
    expect(find.text('MARKETING'), findsNothing);

    await tester.testTextInput.receiveAction(TextInputAction.done);
    expect(picked?.id, 'prose');
  }, variant: TargetPlatformVariant.all());
}
