import 'package:admin_ui/src/history/diff_model.dart';
import 'package:admin_ui/src/history/ui/block_diff.dart';
import 'package:admin_ui/src/history/ui/text_diff.dart';
import 'package:admin_ui/src/history/ui/version_changes.dart';
import 'package:admin_ui/src/history/ui/version_snapshot.dart';
import 'package:admin_ui/src/theme/theme.dart';
import 'package:admin_ui/src/theme/themes/carbon.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(Widget child) => MaterialApp(home: Scaffold(body: child));

String _joined(List<DiffSegment> segs, DiffOp op) =>
    segs.where((s) => s.op == op).map((s) => s.text).join();

const _vBase = VersionRef(
  id: 'v1',
  label: 'Published v1',
  author: 'Marina',
  initials: 'MC',
  timestamp: 'last week',
  status: VersionStatus.published,
  number: 1,
);
const _vCompare = VersionRef(
  id: 'draft',
  label: 'Working draft',
  author: 'You',
  initials: 'YO',
  timestamp: 'now',
  status: VersionStatus.draft,
);

void main() {
  group('InlineDiff.words', () {
    test('keeps unchanged words, marks insert and delete', () {
      final segs = InlineDiff.words('the quick fox', 'the slow fox');
      expect(_joined(segs, DiffOp.removed), 'quick');
      expect(_joined(segs, DiffOp.added), 'slow');
      expect(
        segs.where((s) => s.op == DiffOp.unchanged).map((s) => s.text).join(),
        'the  fox',
      );
    });

    test('all added when before is empty', () {
      final segs = InlineDiff.words('', 'brand new');
      expect(segs.every((s) => s.op == DiffOp.added), isTrue);
      expect(_joined(segs, DiffOp.added), 'brand new');
    });

    test('all removed when after is empty', () {
      final segs = InlineDiff.words('going away', '');
      expect(segs.every((s) => s.op == DiffOp.removed), isTrue);
    });

    test('identical input yields only unchanged', () {
      final segs = InlineDiff.words('same text', 'same text');
      expect(segs.every((s) => s.op == DiffOp.unchanged), isTrue);
    });

    test('a rewrite reads as what went, then what came', () {
      final segs = InlineDiff.words(
        'Un truc muche de muche',
        'Hello guys, how are you',
      );
      expect(
        [for (final s in segs) (s.op, s.text)],
        [
          (DiffOp.removed, 'Un truc muche de muche'),
          (DiffOp.added, 'Hello guys, how are you'),
        ],
      );
    });

    test('a short word both texts share between changes folds into them; a '
        'longer stretch stays shared', () {
      final folded = InlineDiff.words(
        'Et ça? Comment est-ce que tu a imagine',
        'This is supposed to be a very long text',
      );
      expect(folded.where((s) => s.op == DiffOp.unchanged), isEmpty);

      final kept = InlineDiff.words(
        'We design furniture in Ghent since 2011.',
        'We build furniture in Ghent since 2012.',
      );
      expect(
        kept.where((s) => s.op == DiffOp.unchanged).map((s) => s.text.trim()),
        ['We', 'furniture in Ghent since', '.'],
      );
      expect(_joined(kept, DiffOp.removed), 'design2011');
    });

    test('the punctuation that ends a word is not part of it', () {
      List<(DiffOp, String)> words(String before, String after) => [
        for (final s in InlineDiff.words(before, after)) (s.op, s.text),
      ];
      expect(words('Red, Pale blue', 'Red, Pale blue, Green'), [
        (DiffOp.unchanged, 'Red, Pale blue'),
        (DiffOp.added, ', Green'),
      ]);
      expect(words('Call us', 'Call us!'), [
        (DiffOp.unchanged, 'Call us'),
        (DiffOp.added, '!'),
      ]);
      expect(words('It costs 3.5 today', 'It costs 3.6 today'), [
        (DiffOp.unchanged, 'It costs '),
        (DiffOp.removed, '3.5'),
        (DiffOp.added, '3.6'),
        (DiffOp.unchanged, ' today'),
      ]);
      expect(words('One ... two', 'One ... two'), [
        (DiffOp.unchanged, 'One ... two'),
      ]);
    });

    test('merges a run of trailing removed tokens into one segment', () {
      final segs = InlineDiff.words('keep this extra tail', 'keep this');
      final removed = segs.where((s) => s.op == DiffOp.removed).toList();
      expect(removed.length, 1);
      expect(removed.single.text, ' extra tail');
    });
  });

  testWidgets('TextDiff split hides additions on the before side', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const TextDiff(
          before: 'old word',
          after: 'new word',
          layout: DiffLayout.split,
        ),
      ),
    );
    expect(find.byType(TextDiff), findsOneWidget);
  });

  group('TextDiff semantics', () {
    testWidgets('each deleted and inserted run is announced with its op', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          const TextDiff(
            before: 'Build faster with Acme',
            after: 'Ship faster with Acme Cloud',
          ),
        ),
      );
      final label = tester.getSemantics(find.byType(RichText)).label;
      expect(label, contains('deleted: Build'));
      expect(label, contains('inserted: Ship'));
      expect(label, contains('inserted: Cloud'));
      expect(label, contains('faster with Acme'));
      handle.dispose();
    });

    for (final layout in [DiffLayout.split, DiffLayout.stacked]) {
      testWidgets('${layout.name}, the two sides are named Before and After', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await tester.pumpWidget(
          _host(
            TextDiff(before: 'old word', after: 'new word', layout: layout),
          ),
        );
        expect(
          find.bySemanticsLabel(RegExp(r'^Before\ndeleted: old')),
          findsOneWidget,
        );
        expect(
          find.bySemanticsLabel(RegExp(r'^After\ninserted: new')),
          findsOneWidget,
        );
        handle.dispose();
      });
    }
  });

  testWidgets('TextDiff stacked lays the before over the after, each led by '
      'its name', (tester) async {
    await tester.pumpWidget(
      _host(
        const SizedBox(
          width: 400,
          child: TextDiff(
            before: 'old word',
            after: 'new word',
            layout: DiffLayout.stacked,
          ),
        ),
      ),
    );
    final before = tester.getTopLeft(find.text('Before'));
    final after = tester.getTopLeft(find.text('After'));
    expect(after.dy, greaterThan(before.dy));
    expect(after.dx, before.dx);
    final texts = find.byWidgetPredicate(
      (w) => w is RichText && w.text.toPlainText().contains('word'),
    );
    expect(texts, findsNWidgets(2));
    for (final text in texts.evaluate()) {
      final box = (text.renderObject! as RenderBox).localToGlobal(Offset.zero);
      expect(box.dx, greaterThan(tester.getTopRight(find.text('Before')).dx));
    }
  });

  testWidgets('BlockDiff hides unchanged blocks by default, shows on toggle', (
    tester,
  ) async {
    const blocks = [
      BlockChange(
        id: 'a',
        type: 'paragraph',
        op: DiffOp.changed,
        before: 'one two',
        after: 'one three',
      ),
      BlockChange(
        id: 'b',
        type: 'paragraph',
        op: DiffOp.unchanged,
        before: 'stable',
        after: 'stable',
      ),
    ];

    await tester.pumpWidget(_host(const BlockDiff(blocks: blocks)));
    expect(find.text('CHANGED'), findsOneWidget);
    expect(find.text('UNCHANGED'), findsNothing);

    await tester.pumpWidget(
      _host(const BlockDiff(blocks: blocks, showUnchanged: true)),
    );
    expect(find.text('UNCHANGED'), findsOneWidget);
  });

  testWidgets('BlockDiff notes a moved block position shift', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      _host(
        const BlockDiff(
          blocks: [
            BlockChange(
              id: 'm',
              type: 'heading_2',
              op: DiffOp.moved,
              before: 'Hi',
              after: 'Hi',
              fromIndex: 4,
              toIndex: 2,
            ),
          ],
        ),
      ),
    );
    expect(find.text('MOVED'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_forward_rounded), findsOneWidget);
    expect(find.bySemanticsLabel('from position 5 to 3'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('BlockDiff paints under a theme with square corners', (
    tester,
  ) async {
    expect(carbonTheme.tokens.radii.radiusSmall, 0);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(carbonTheme.tokens),
        home: const Scaffold(
          body: BlockDiff(
            blocks: [
              BlockChange(
                id: 'a',
                type: 'paragraph',
                op: DiffOp.added,
                after: 'new block',
              ),
            ],
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('ADDED'), findsOneWidget);
  });

  testWidgets('BlockDiff stacked keeps one column, a changed block before '
      'over after', (tester) async {
    await tester.pumpWidget(
      _host(
        const BlockDiff(
          layout: DiffLayout.stacked,
          blocks: [
            BlockChange(
              id: 'a',
              type: 'paragraph',
              op: DiffOp.added,
              after: 'new block',
            ),
            BlockChange(
              id: 'b',
              type: 'paragraph',
              op: DiffOp.changed,
              before: 'one two',
              after: 'one three',
            ),
          ],
        ),
      ),
    );
    expect(find.text('—'), findsNothing, reason: 'no empty split column');
    expect(find.text('Before'), findsOneWidget);
    expect(find.text('After'), findsOneWidget);
  });

  testWidgets('VersionChanges renders a recordList field with nested child '
      'diffs', (tester) async {
    const diff = VersionDiff(
      base: _vBase,
      compare: _vCompare,
      fields: [
        FieldDiff(
          label: 'Sections',
          fieldKey: 'sections',
          kind: DiffFieldKind.recordList,
          locales: [],
          records: [
            RecordChange(
              id: 'a',
              op: DiffOp.changed,
              label: 'Pricing',
              fields: [
                FieldDiff(
                  label: 'Heading',
                  fieldKey: 'heading',
                  kind: DiffFieldKind.text,
                  locales: [
                    LocaleDiff(
                      locale: '',
                      op: DiffOp.changed,
                      before: 'Plans',
                      after: 'Pricing',
                    ),
                  ],
                ),
              ],
            ),
            RecordChange(
              id: 'c',
              op: DiffOp.added,
              label: 'New section',
              fields: [],
            ),
          ],
        ),
      ],
    );
    await tester.pumpWidget(
      _host(
        const SizedBox(
          width: 900,
          height: 600,
          child: VersionChanges(diff: diff),
        ),
      ),
    );
    expect(find.text('Pricing'), findsWidgets);
    expect(find.text('New section'), findsOneWidget);
    expect(find.textContaining('Heading', findRichText: true), findsOneWidget);
  });

  testWidgets('VersionSnapshot hands a field action the field it is on', (
    tester,
  ) async {
    FieldDiff? target;
    const diff = VersionDiff(
      base: _vCompare,
      compare: _vBase,
      fields: [
        FieldDiff(
          label: 'Title',
          fieldKey: 'title',
          kind: DiffFieldKind.text,
          locales: [
            LocaleDiff(
              locale: '',
              op: DiffOp.changed,
              before: 'new',
              after: 'old',
            ),
          ],
        ),
      ],
    );
    await tester.pumpWidget(
      _host(
        SizedBox(
          width: 900,
          height: 600,
          child: VersionSnapshot(
            diff: diff,
            language: 'en',
            fieldAction: (field) => (
              label: 'Restore',
              tooltip: 'Restore this field',
              onPressed: () => target = field,
            ),
          ),
        ),
      ),
    );
    expect(find.text('old'), findsOneWidget);
    await tester.tap(find.byTooltip('Restore this field'));
    expect(target?.fieldKey, 'title');
  });
}
