import 'package:admin_ui/admin_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _pump(
  WidgetTester tester,
  Widget child, {
  double width = 900,
  double height = 900,
}) async {
  tester.view.physicalSize = const Size(1000, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(defaultTokens),
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(width: width, height: height, child: child),
        ),
      ),
    ),
  );
}

VersionRef _version(
  String id, {
  String author = 'Ada Park',
  VersionStatus status = VersionStatus.archived,
  String? group,
  String? scope,
  String? summary,
}) => VersionRef(
  id: id,
  label: 'Version $id',
  author: author,
  initials: author.isEmpty ? '' : 'AP',
  timestamp: 'time of $id',
  status: status,
  group: group,
  scope: scope,
  summary: summary,
);

final _draft = _version('draft', author: 'You', status: VersionStatus.draft);
final _v1 = _version('1');
final _v2 = _version('2');

/// The vertical position of the text [text] reads.
double _top(WidgetTester tester, String text) =>
    tester.getTopLeft(find.text(text)).dy;

void main() {
  group('VersionList', () {
    final versions = [
      _version(
        '4',
        status: VersionStatus.current,
        group: 'Today',
        scope: 'All languages',
        summary: 'Title, Body',
      ),
      _version('3', group: 'Today', scope: 'Dutch'),
      _version('2', group: 'Last week', author: '', scope: 'English'),
      _version('1'),
    ];

    testWidgets('files versions in a row under their group, once each', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, VersionList(versions: versions), width: 360);

      expect(find.text('Today'), findsOneWidget);
      expect(find.text('Last week'), findsOneWidget);
      expect(_top(tester, 'Today'), lessThan(_top(tester, 'Version 4')));
      expect(_top(tester, 'Version 3'), lessThan(_top(tester, 'Last week')));
      expect(_top(tester, 'Last week'), lessThan(_top(tester, 'Version 2')));
      expect(
        tester.getSemantics(find.text('Today')),
        isSemantics(isHeader: true),
      );
      handle.dispose();
    });

    testWidgets('a group that comes back after another is headed again', (
      tester,
    ) async {
      await _pump(
        tester,
        VersionList(
          versions: [
            _version('3', group: 'March'),
            _version('2', group: 'February'),
            _version('1', group: 'March'),
          ],
        ),
        width: 360,
      );
      expect(find.text('March'), findsNWidgets(2));
    });

    testWidgets('tags the current version Live, and it alone', (tester) async {
      await _pump(tester, VersionList(versions: versions), width: 360);
      expect(find.text('Live'), findsOneWidget);
      expect(
        find.descendant(
          of: find.ancestor(
            of: find.text('Version 4'),
            matching: find.byType(Row),
          ),
          matching: find.text('Live'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('a row reads its time, who made it and what it covers, then '
        'what it changed', (tester) async {
      await _pump(tester, VersionList(versions: versions), width: 360);
      expect(find.text('time of 4'), findsOneWidget);
      expect(find.text('Ada Park · All languages'), findsOneWidget);
      expect(find.text('Title, Body'), findsOneWidget);
      expect(find.text('Ada Park · Dutch'), findsOneWidget);
      expect(find.text('Ada Park'), findsOneWidget, reason: 'no scope');
      // Nobody named: the scope alone, and no avatar for it.
      expect(find.text('English'), findsOneWidget);
      expect(find.textContaining(' · English'), findsNothing);
      expect(find.byType(Avatar), findsNWidgets(3));
    });

    testWidgets('a tap hands back the version; the picked one is selected', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      final tapped = <String>[];
      await _pump(
        tester,
        VersionList(
          versions: versions,
          selectedId: '3',
          onTap: (v) => tapped.add(v.id),
        ),
        width: 360,
      );

      await tester.tap(find.text('Version 2'));
      await tester.tap(find.text('Version 4'));
      expect(tapped, ['2', '4']);
      expect(
        tester.getSemantics(find.text('Version 3')),
        isSemantics(isButton: true, hasSelectedState: true, isSelected: true),
      );
      expect(
        tester.getSemantics(find.text('Version 4')),
        isSemantics(isButton: true, hasSelectedState: true, isSelected: false),
      );
      handle.dispose();
    });

    testWidgets('its header comes first', (tester) async {
      await _pump(
        tester,
        VersionList(versions: versions, header: const Text('Not published')),
        width: 360,
      );
      expect(_top(tester, 'Not published'), lessThan(_top(tester, 'Today')));
    });
  });

  group('VersionChanges', () {
    /// English and Dutch changed the title, every language the code, and a
    /// body whose English lane changed and whose structure lane did too.
    VersionDiff changes({bool englishBody = true}) => VersionDiff(
      base: _v1,
      compare: _v2,
      locales: const ['en', 'fr', 'nl'],
      fields: [
        FieldDiff.translated(
          'title',
          'Title',
          {'en': 'Build', 'fr': 'Construire', 'nl': 'Bouw'},
          {'en': 'Ship', 'fr': 'Construire', 'nl': 'Verzend'},
        ),
        FieldDiff.text('code', 'Internal code', 'HOME-1', 'HOME-2'),
        FieldDiff(
          label: 'Body',
          fieldKey: 'body',
          kind: DiffFieldKind.richText,
          translatable: true,
          locales: [
            const LocaleDiff(
              locale: '',
              op: DiffOp.changed,
              blocks: [
                BlockChange(
                  id: 'img',
                  type: 'image',
                  op: DiffOp.added,
                  summary: 'hero.png',
                ),
              ],
            ),
            LocaleDiff(
              locale: 'en',
              op: englishBody ? DiffOp.changed : DiffOp.unchanged,
              blocks: [
                if (englishBody)
                  const BlockChange(
                    id: 'p1',
                    type: 'paragraph',
                    op: DiffOp.changed,
                    before: 'Plans for teams.',
                    after: 'Plans for every team.',
                  ),
                const BlockChange(
                  id: 'p2',
                  type: 'paragraph',
                  op: DiffOp.unchanged,
                  before: 'Trusted worldwide.',
                  after: 'Trusted worldwide.',
                ),
              ],
            ),
          ],
        ),
      ],
    );

    String languageName(String code) =>
        const {'en': 'English', 'fr': 'French', 'nl': 'Dutch'}[code]!;

    testWidgets('groups the fields by language, in the diff\'s order, then '
        'what every language shares', (tester) async {
      await _pump(
        tester,
        VersionChanges(diff: changes(), languageName: languageName),
      );

      expect(find.text('English'), findsOneWidget);
      expect(find.text('Dutch'), findsOneWidget);
      expect(find.text('French'), findsNothing, reason: 'nothing changed');
      expect(find.text('All languages'), findsOneWidget);
      expect(_top(tester, 'English'), lessThan(_top(tester, 'Dutch')));
      expect(_top(tester, 'Dutch'), lessThan(_top(tester, 'All languages')));

      // The title under each language that changed it, each its own lane.
      expect(find.text('Title'), findsNWidgets(2));
      expect(find.textContaining('Verzend', findRichText: true), findsWidgets);
      expect(
        _top(tester, 'All languages'),
        lessThan(_top(tester, 'Internal code')),
      );
      expect(_top(tester, 'Body'), lessThan(_top(tester, 'Dutch')));
      expect(find.text('1 block unchanged'), findsOneWidget);
    });

    testWidgets('what every language shares is headed once, even when the '
        'diff lists no language as one of its locales', (tester) async {
      await _pump(
        tester,
        VersionChanges(
          diff: VersionDiff(
            base: _v1,
            compare: _v2,
            locales: const [''],
            fields: [FieldDiff.text('code', 'Internal code', 'A', 'B')],
          ),
        ),
      );
      expect(find.text('All languages'), findsOneWidget);
      expect(find.text('Internal code'), findsOneWidget);
    });

    testWidgets('a code is its heading, in capitals, without languageName', (
      tester,
    ) async {
      await _pump(tester, VersionChanges(diff: changes()));
      expect(find.text('EN'), findsOneWidget);
      expect(find.text('NL'), findsOneWidget);
    });

    testWidgets('a body\'s structure lane shows only when no language lane '
        'changed', (tester) async {
      await _pump(
        tester,
        VersionChanges(diff: changes(), languageName: languageName),
      );
      expect(find.text('hero.png'), findsNothing);
      expect(find.text('Body'), findsOneWidget);

      await _pump(
        tester,
        VersionChanges(
          diff: changes(englishBody: false),
          languageName: languageName,
        ),
      );
      expect(find.text('hero.png'), findsOneWidget);
      expect(find.text('Body'), findsOneWidget);
      expect(
        _top(tester, 'All languages'),
        lessThan(_top(tester, 'Body')),
        reason: 'filed under what every language shares',
      );
    });

    testWidgets('a heading carries the host\'s action, where it gives one', (
      tester,
    ) async {
      final pressed = <String>[];
      await _pump(
        tester,
        VersionChanges(
          diff: changes(),
          languageName: languageName,
          headingAction: (code) => code == 'nl'
              ? null
              : (
                  label: code.isEmpty
                      ? 'Whole version'
                      : 'Whole version in $code',
                  onPressed: () => pressed.add(code),
                ),
        ),
      );

      expect(find.byType(TextLink), findsNWidgets(2));
      expect(find.text('Whole version in nl'), findsNothing);
      await tester.tap(find.text('Whole version in en'));
      await tester.tap(find.text('Whole version'));
      expect(pressed, ['en', '']);
    });

    testWidgets('no heading action without headingAction', (tester) async {
      await _pump(tester, VersionChanges(diff: changes()));
      expect(find.byType(TextLink), findsNothing);
    });

    testWidgets('a version that changed nothing says so, under its header', (
      tester,
    ) async {
      await _pump(
        tester,
        VersionChanges(
          diff: VersionDiff.of(
            base: _v1,
            compare: _v2,
            fields: [FieldDiff.text('code', 'Internal code', 'A', 'A')],
          ),
          header: const Text('Version 2'),
          footer: const Text('Footnote'),
        ),
      );
      expect(find.text('No changes'), findsOneWidget);
      expect(find.text('These two versions are identical.'), findsOneWidget);
      expect(find.text('Internal code'), findsNothing);
      expect(_top(tester, 'Version 2'), lessThan(_top(tester, 'No changes')));
      expect(_top(tester, 'No changes'), lessThan(_top(tester, 'Footnote')));
    });

    testWidgets('a text reads before over after', (tester) async {
      await _pump(
        tester,
        VersionChanges(
          diff: VersionDiff.of(
            base: _v1,
            compare: _v2,
            fields: [FieldDiff.text('code', 'Internal code', 'OLD', 'NEW')],
          ),
        ),
      );
      final before = find.text('Before');
      final after = find.text('After');
      expect(before, findsOneWidget);
      expect(after, findsOneWidget);
      expect(tester.getTopLeft(after).dy, greaterThan(_top(tester, 'Before')));
      expect(tester.getTopLeft(after).dx, tester.getTopLeft(before).dx);
    });

    testWidgets('a list shows the items that changed, and their fields', (
      tester,
    ) async {
      await _pump(
        tester,
        VersionChanges(
          diff: VersionDiff.of(
            base: _v1,
            compare: _v2,
            fields: [
              FieldDiff(
                label: 'Sections',
                fieldKey: 'sections',
                kind: DiffFieldKind.recordList,
                locales: const [],
                records: [
                  RecordChange(
                    id: 'a',
                    op: DiffOp.changed,
                    label: 'Pricing',
                    fields: [
                      FieldDiff.translated(
                        'heading',
                        'Heading',
                        {'en': 'Plans'},
                        {'en': 'Pricing plans'},
                      ),
                    ],
                  ),
                  const RecordChange(
                    id: 'b',
                    op: DiffOp.unchanged,
                    label: 'Logos',
                    fields: [],
                  ),
                  const RecordChange(
                    id: 'c',
                    op: DiffOp.added,
                    label: 'FAQ',
                    fields: [],
                  ),
                ],
              ),
            ],
          ),
        ),
      );
      expect(find.text('All languages'), findsOneWidget);
      expect(find.text('Pricing'), findsOneWidget);
      expect(find.text('FAQ'), findsOneWidget);
      expect(find.text('Logos'), findsNothing);
      expect(find.text('Heading · EN'), findsOneWidget);
      expect(find.text('Changed'), findsOneWidget);
      expect(find.text('Added'), findsOneWidget);
    });

    testWidgets('lays out at a phone\'s width', (tester) async {
      await _pump(
        tester,
        VersionChanges(diff: changes(), languageName: languageName),
        width: 360,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('VersionSnapshot', () {
    /// Version 2 beside the draft: the diff runs from the draft to it.
    final snapshot = VersionDiff.of(
      base: _draft,
      compare: _v2,
      fields: [
        FieldDiff.translated(
          'title',
          'Title',
          {'en': 'Ship faster', 'fr': 'Livrez plus vite'},
          {'en': 'Build faster', 'fr': 'Livrez plus vite'},
        ),
        FieldDiff.text('code', 'Internal code', 'HOME', 'HOME'),
        FieldDiff.text('note', 'Note', 'Draft note', null),
        const FieldDiff(
          label: 'Body',
          fieldKey: 'body',
          kind: DiffFieldKind.richText,
          translatable: true,
          locales: [
            LocaleDiff(
              locale: 'en',
              op: DiffOp.changed,
              blocks: [
                BlockChange(
                  id: 'b0',
                  type: 'paragraph',
                  op: DiffOp.added,
                  after: 'An opening the draft dropped.',
                ),
                BlockChange(
                  id: 'b1',
                  type: 'heading_1',
                  op: DiffOp.unchanged,
                  before: 'Why teams choose us',
                  after: 'Why teams choose us',
                ),
                BlockChange(
                  id: 'b2',
                  type: 'paragraph',
                  op: DiffOp.added,
                  after: 'A paragraph the draft dropped.',
                ),
                BlockChange(
                  id: 'b3',
                  type: 'paragraph',
                  op: DiffOp.removed,
                  before: 'Only in the draft.',
                ),
                BlockChange(
                  id: 'b4',
                  type: 'paragraph',
                  op: DiffOp.changed,
                  before: 'Draft words.',
                  after: 'Version words.',
                ),
              ],
            ),
            LocaleDiff(
              locale: 'fr',
              op: DiffOp.unchanged,
              blocks: [
                BlockChange(
                  id: 'b1',
                  type: 'heading_1',
                  op: DiffOp.unchanged,
                  before: 'Pourquoi nous choisir',
                  after: 'Pourquoi nous choisir',
                ),
              ],
            ),
          ],
        ),
      ],
    );

    testWidgets('shows each value the version had in the language picked', (
      tester,
    ) async {
      await _pump(tester, VersionSnapshot(diff: snapshot, language: 'en'));
      expect(find.text('Build faster'), findsOneWidget);
      expect(find.text('Ship faster'), findsNothing, reason: 'the draft');
      expect(find.text('HOME'), findsOneWidget, reason: 'its only lane');
      expect(find.text('Empty'), findsOneWidget, reason: 'no note then');
      expect(find.text('Version words.'), findsOneWidget);
      expect(find.text('Draft words.'), findsNothing);

      await _pump(tester, VersionSnapshot(diff: snapshot, language: 'fr'));
      expect(find.text('Livrez plus vite'), findsOneWidget);
      expect(find.text('Build faster'), findsNothing);
      expect(find.text('HOME'), findsOneWidget);
      expect(find.text('Pourquoi nous choisir'), findsOneWidget);
      expect(find.text('Version words.'), findsNothing);
    });

    testWidgets('a block only the version has says where it goes back; the '
        'draft\'s own is not shown', (tester) async {
      await _pump(tester, VersionSnapshot(diff: snapshot, language: 'en'));
      expect(find.text('An opening the draft dropped.'), findsOneWidget);
      expect(
        find.text('Not in your draft any more · goes back at the top'),
        findsOneWidget,
      );
      expect(
        find.text(
          'Not in your draft any more · goes back after '
          '“Why teams choose us”',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('Not in your draft'), findsNWidgets(2));
      expect(find.text('Only in the draft.'), findsNothing);
      expect(
        _top(tester, 'An opening the draft dropped.'),
        lessThan(_top(tester, 'Why teams choose us')),
      );
      expect(
        _top(tester, 'A paragraph the draft dropped.'),
        lessThan(_top(tester, 'Version words.')),
      );
    });

    testWidgets('marks the fields the version changed itself', (tester) async {
      await _pump(tester, VersionSnapshot(diff: snapshot, language: 'en'));
      expect(find.text('● Changed in this version'), findsNothing);

      await _pump(
        tester,
        VersionSnapshot(
          diff: snapshot,
          language: 'en',
          changedHere: const {'title', 'body'},
        ),
      );
      final marks = find.text('● Changed in this version');
      expect(marks, findsNWidgets(2));
      expect(
        tester.getCenter(marks.first).dy,
        moreOrLessEquals(tester.getCenter(find.text('Build faster')).dy),
        reason: 'beside the title',
      );
      expect(
        tester.getCenter(marks.last).dy,
        moreOrLessEquals(tester.getCenter(find.text('Body')).dy),
        reason: 'beside the body',
      );
    });

    testWidgets('an action on a field only where the host gives one, handing '
        'back the field', (tester) async {
      await _pump(tester, VersionSnapshot(diff: snapshot, language: 'en'));
      expect(find.byType(Button), findsNothing);

      final restored = <String>[];
      await _pump(
        tester,
        VersionSnapshot(
          diff: snapshot,
          language: 'en',
          fieldAction: (field) => field.changed
              ? (
                  label: 'Restore',
                  tooltip: null,
                  onPressed: () => restored.add(field.fieldKey),
                )
              : null,
        ),
      );
      expect(find.widgetWithText(Button, 'Restore'), findsNWidgets(2));
      await tester.tap(find.widgetWithText(Button, 'Restore').first);
      await tester.tap(find.widgetWithText(Button, 'Restore').last);
      expect(restored, ['title', 'note']);
    });

    testWidgets('an action on a block hands back the field and the block', (
      tester,
    ) async {
      final put = <String>[];
      await _pump(
        tester,
        VersionSnapshot(
          diff: snapshot,
          language: 'en',
          blockAction: (field, block) => block.op == DiffOp.unchanged
              ? null
              : (
                  label: 'Put back',
                  tooltip: 'Put this block back in the draft',
                  onPressed: () => put.add('${field.fieldKey}/${block.id}'),
                ),
        ),
      );
      final buttons = find.widgetWithText(Button, 'Put back');
      expect(buttons, findsNWidgets(3));
      await tester.tap(buttons.at(1));
      expect(put, ['body/b2']);
    });

    testWidgets('a body\'s menu opens on its heading', (tester) async {
      var restored = 0;
      await _pump(
        tester,
        VersionSnapshot(
          diff: snapshot,
          language: 'en',
          bodyMenu: (field) => (
            label: 'Restore body',
            entries: [
              MenuItem('Restore the whole body', onSelect: () => restored++),
            ],
          ),
        ),
      );
      expect(
        tester.getCenter(find.text('Restore body')).dy,
        moreOrLessEquals(tester.getCenter(find.text('Body')).dy, epsilon: 2),
      );
      await tester.tap(find.text('Restore body'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Restore the whole body'));
      await tester.pumpAndSettle();
      expect(restored, 1);
    });

    testWidgets('a body\'s heading wraps where its mark and its menu leave '
        'its label no room', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _pump(
        tester,
        VersionSnapshot(
          diff: snapshot,
          language: 'en',
          changedHere: const {'body'},
          bodyMenu: (field) => (label: 'Restore body', entries: const []),
        ),
        width: 420,
      );
      expect(tester.takeException(), isNull);
      final mark = find.text('● Changed in this version').last;
      final menu = find.text('Restore body');
      expect(
        tester.getTopLeft(mark).dy,
        greaterThan(tester.getBottomLeft(find.text('Body')).dy),
      );
      expect(
        tester.getTopLeft(menu).dy,
        greaterThan(tester.getBottomLeft(mark).dy),
      );
      expect(tester.getTopRight(menu).dx, lessThan(420));
    });

    testWidgets('wide, a label sits beside its value; at a phone\'s width, '
        'above it', (tester) async {
      await _pump(tester, VersionSnapshot(diff: snapshot, language: 'en'));
      expect(
        tester.getCenter(find.text('Internal code')).dy,
        moreOrLessEquals(tester.getCenter(find.text('HOME')).dy, epsilon: 2),
      );

      await _pump(
        tester,
        VersionSnapshot(diff: snapshot, language: 'en'),
        width: 360,
      );
      expect(tester.takeException(), isNull);
      expect(
        _top(tester, 'HOME'),
        greaterThan(tester.getBottomLeft(find.text('Internal code')).dy),
      );
    });
  });

  testWidgets('with no Material above, each view paints the page and a body '
      'text style', (tester) async {
    tester.view.physicalSize = const Size(1600, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Row(
          children: [
            SizedBox(width: 300, child: VersionList(versions: [_v2, _v1])),
            Expanded(
              child: VersionChanges(
                diff: VersionDiff.of(
                  base: _v1,
                  compare: _v2,
                  fields: [FieldDiff.text('code', 'Code', 'A', 'B')],
                ),
              ),
            ),
            Expanded(
              child: VersionSnapshot(
                language: 'en',
                diff: VersionDiff.of(
                  base: _draft,
                  compare: _v2,
                  fields: [FieldDiff.text('note', 'Note', 'X', 'Y')],
                ),
              ),
            ),
          ],
        ),
      ),
    );

    for (final text in ['Version 2', 'Code', 'Note']) {
      final element = tester.element(find.text(text).first);
      expect(
        Material.maybeOf(element)?.color,
        isNotNull,
        reason: '$text sits on a painted surface',
      );
      expect(
        DefaultTextStyle.of(element).style.decoration,
        anyOf(isNull, TextDecoration.none),
        reason: 'no fallback underline under $text',
      );
    }
  });
}
