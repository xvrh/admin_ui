import 'package:admin_ui/admin_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _host(Widget child) => MaterialApp(
  theme: buildAppTheme(defaultTokens),
  home: Scaffold(
    body: Padding(
      padding: const EdgeInsets.all(40),
      child: SizedBox(width: 400, child: child),
    ),
  ),
);

final _index = FieldChangeIndex([
  FieldDiff.text('title', 'Title', 'The team', 'Our team'),
]);

Widget _field(ChangeMark mark, {bool modified = true}) => ChangeScope(
  index: _index,
  mark: mark,
  onRevertField: (_) {},
  child: FieldShell(
    label: 'Title',
    fieldId: 'title',
    modified: modified,
    child: const TextField(),
  ),
);

void main() {
  test('a summary for one language counts that language and what every '
      'language shares', () {
    const lanes = FieldChangeSummary(modified: true, lanes: {'en', 'fr'});
    expect(lanes.only('fr').modified, isTrue);
    expect(lanes.only('fr').lanes, {'fr'});
    expect(lanes.only('nl').modified, isFalse);

    const shared = FieldChangeSummary(modified: true, shared: true);
    expect(shared.only('nl').modified, isTrue);

    const blocks = FieldChangeSummary(
      modified: true,
      blocks: {
        'fr': {'b1': DiffOp.changed},
      },
    );
    expect(blocks.only('en').modified, isFalse);
    expect(blocks.only('fr').blocks, {
      'fr': {'b1': DiffOp.changed},
    });
  });

  testWidgets('a bar beside the field, not a word; a click shows what '
      'changed', (tester) async {
    await tester.pumpWidget(_host(_field(ChangeMark.word)));
    expect(find.text('Edited'), findsOneWidget);

    await tester.pumpWidget(_host(_field(ChangeMark.bar)));
    expect(find.text('Edited'), findsNothing);
    final bar = find.bySemanticsLabel('Changed');
    expect(bar, findsOneWidget);
    expect(
      tester.getRect(bar).right,
      lessThanOrEqualTo(tester.getRect(find.byType(TextField)).left),
      reason: 'beside the field',
    );

    await tester.tap(bar);
    await tester.pumpAndSettle();
    expect(find.byType(FieldQuickDiff), findsOneWidget);
    expect(find.text('Restore'), findsOneWidget);
  });

  testWidgets('a bar in a scrolling form takes its field\'s height', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(ListView(children: [_field(ChangeMark.bar)])),
    );
    expect(tester.takeException(), isNull);
    final bar = tester.getRect(find.bySemanticsLabel('Changed'));
    final field = tester.getRect(find.byType(FieldShell));
    expect(bar.height, field.height);
  });

  testWidgets('a field unchanged keeps the bar\'s room, so none moves as it '
      'changes', (tester) async {
    await tester.pumpWidget(_host(_field(ChangeMark.bar, modified: false)));
    final unchanged = tester.getRect(find.byType(TextField)).left;
    expect(find.bySemanticsLabel('Changed'), findsNothing);
    await tester.pumpWidget(_host(_field(ChangeMark.bar)));
    expect(tester.getRect(find.byType(TextField)).left, unchanged);
  });

  testWidgets('a scope with a language shows that language\'s diff alone', (
    tester,
  ) async {
    final index = FieldChangeIndex([
      const FieldDiff(
        label: 'Title',
        fieldKey: 'title',
        kind: DiffFieldKind.text,
        translatable: true,
        locales: [
          LocaleDiff(
            locale: 'en',
            op: DiffOp.changed,
            before: 'The team',
            after: 'Our team',
          ),
          LocaleDiff(
            locale: 'fr',
            op: DiffOp.changed,
            before: 'L’équipe',
            after: 'Notre équipe',
          ),
        ],
      ),
    ]);
    late ChangeScope scope;
    await tester.pumpWidget(
      _host(
        ChangeScope(
          index: index,
          language: 'fr',
          child: Builder(
            builder: (context) {
              scope = ChangeScope.readOf(context)!;
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    expect(scope.diffOf('title')!.locales.map((l) => l.locale), ['fr']);

    await tester.pumpWidget(
      _host(FieldQuickDiff(scope.diffOf('title')!, laneLabel: (_) => '')),
    );
    expect(find.text('fr'), findsNothing);
    expect(find.text('FR'), findsNothing);
  });
}
