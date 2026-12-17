// A history view names a field by its label. The field's key, the app's own
// name for it, is never shown: it is what the view hands back to the host.

import 'package:admin_ui/admin_ui.dart';
import 'package:admin_ui/l10n/ar.dart';
import 'package:admin_ui/l10n/fr.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _kitLanguages = AdminLanguages([adminEn, adminFr, adminAr]);

const _base = VersionRef(
  id: 'v1',
  label: 'Spring update',
  author: 'Ada Park',
  initials: 'AP',
  timestamp: '2 hours ago',
  status: VersionStatus.published,
);
const _draft = VersionRef(
  id: 'draft',
  label: 'Working draft',
  author: 'You',
  initials: 'YO',
  timestamp: 'just now',
  status: VersionStatus.draft,
);

/// A plain field, a translated one, and a list of records whose one record
/// has a field of its own.
final _diff = VersionDiff.of(
  base: _base,
  compare: _draft,
  fields: [
    FieldDiff.text('metaDescription', 'Meta description', 'Old', 'New'),
    FieldDiff.translated('title', 'Title', {'en': 'Build'}, {'en': 'Ship'}),
    FieldDiff(
      label: 'Sections',
      fieldKey: 'sections',
      kind: DiffFieldKind.recordList,
      locales: const [],
      records: [
        RecordChange(
          id: 's1',
          op: DiffOp.changed,
          label: 'Hero',
          fields: [FieldDiff.text('heading', 'Heading', 'Hello', 'Welcome')],
        ),
      ],
    ),
  ],
);

/// Each field's label and key, the record's own field last.
const _fields = [
  ('Meta description', 'metaDescription'),
  ('Title', 'title'),
  ('Sections', 'sections'),
  ('Heading', 'heading'),
];

Future<void> _pump(
  WidgetTester tester,
  Widget view, {
  Locale locale = const Locale('en'),
}) async {
  tester.view.physicalSize = const Size(900, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(irisTheme.tokens),
      locale: locale,
      supportedLocales: _kitLanguages.locales,
      localizationsDelegates: _kitLanguages.delegates,
      home: Scaffold(body: view),
    ),
  );
}

/// The one text that reads exactly [text].
Finder _reads(String text) => find.text(text, findRichText: true);

void main() {
  testWidgets('what changed names each field by its label alone', (
    tester,
  ) async {
    await _pump(tester, VersionChanges(diff: _diff));
    for (final (label, key) in _fields) {
      expect(_reads(label), findsOneWidget, reason: label);
      expect(
        find.textContaining(key, findRichText: true),
        findsNothing,
        reason: 'the key of $label',
      );
    }
  });

  testWidgets('the whole version names each field by its label alone', (
    tester,
  ) async {
    await _pump(tester, VersionSnapshot(diff: _diff, language: 'en'));
    for (final (label, key) in _fields.take(3)) {
      expect(_reads(label), findsOneWidget, reason: label);
      expect(
        find.textContaining(key, findRichText: true),
        findsNothing,
        reason: 'the key of $label',
      );
    }
  });

  testWidgets('a field is announced as a heading, by its label alone', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, VersionChanges(diff: _diff));
    for (final (label, key) in _fields.take(3)) {
      final node = tester.getSemantics(_reads(label));
      expect(node, isSemantics(isHeader: true, label: label), reason: key);
    }
    handle.dispose();
  });

  testWidgets('an action hands back the field the host knows by its key', (
    tester,
  ) async {
    final keys = <String>[];
    await _pump(
      tester,
      VersionSnapshot(
        diff: _diff,
        language: 'en',
        fieldAction: (field) => (
          label: 'Restore',
          tooltip: null,
          onPressed: () => keys.add(field.fieldKey),
        ),
      ),
    );
    final restore = find.widgetWithText(Button, 'Restore');
    for (var i = 0; i < 3; i++) {
      await tester.tap(restore.at(i));
    }
    expect(keys, ['metaDescription', 'title', 'sections']);
  });

  testWidgets('in a right-to-left page a field reads its label alone', (
    tester,
  ) async {
    await _pump(
      tester,
      VersionChanges(
        diff: VersionDiff.of(
          base: _base,
          compare: _draft,
          fields: [FieldDiff.scalar('price', 'السعر', 1200, 1400)],
        ),
      ),
      locale: const Locale('ar'),
    );
    expect(_reads('السعر'), findsOneWidget);
    expect(find.textContaining('price', findRichText: true), findsNothing);
  });
}
