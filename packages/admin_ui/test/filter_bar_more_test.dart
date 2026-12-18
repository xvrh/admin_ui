import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _fields = [
  OptionsFilterField('status', 'Status', [FilterOption('draft', 'Draft')]),
];

const _more = [
  BoolFilterField('video', 'Video', description: 'Has at least one'),
  BoolFilterField('gift', 'Gift wrap', yes: 'Wrapped', no: 'Plain'),
];

void main() {
  var active = const <FilterCondition>[];

  Future<void> pump(
    WidgetTester tester, {
    List<FilterCondition> initial = const [],
    List<BoolFilterField> more = _more,
    Size size = const Size(900, 600),
    double textScale = 1,
  }) async {
    active = initial;
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(defaultTokens),
        builder: (context, child) => MediaQuery.withClampedTextScaling(
          minScaleFactor: textScale,
          maxScaleFactor: textScale,
          child: child!,
        ),
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: StatefulBuilder(
              builder: (context, setState) => FilterBar(
                fields: _fields,
                more: more,
                active: active,
                onChanged: (next) => setState(() => active = next),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> open(WidgetTester tester) async {
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
  }

  Map<String, bool> answers() => {
    for (final c in active.cast<BoolFilter>()) c.field: c.value,
  };

  Finder segment(String field, String label) => find.descendant(
    of: find.ancestor(of: find.text(field), matching: find.byType(OverflowBar)),
    matching: find.text(label),
  );

  testWidgets('there is no More without a filter for it', (tester) async {
    await pump(tester, more: const []);
    expect(find.text('More'), findsNothing);
  });

  testWidgets('a filter is answered in the panel, which stays open and still', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text('Video'), findsNothing);

    await open(tester);
    expect(find.text('Has at least one'), findsOneWidget);
    final button = tester.getRect(find.text('More'));
    final panel = tester.getRect(find.byType(PopoverMenuSurface));

    await tester.tap(segment('Video', 'No'));
    await tester.pumpAndSettle();
    expect(answers(), {'video': false});
    expect(tester.getRect(find.text('More')), button);
    expect(tester.getRect(find.byType(PopoverMenuSurface)), panel);

    await tester.tap(segment('Gift wrap', 'Wrapped'));
    await tester.pumpAndSettle();
    expect(answers(), {'video': false, 'gift': true});

    await tester.tap(segment('Gift wrap', 'Any'));
    await tester.pumpAndSettle();
    expect(answers(), {'video': false});
  });

  testWidgets('one that is set shows in the bar, and clears there', (
    tester,
  ) async {
    await pump(
      tester,
      initial: const [BoolFilter('gift', true, label: 'Gift wrap')],
    );
    expect(find.text('Gift wrap'), findsOneWidget);
    expect(find.text('Wrapped'), findsOneWidget);
    expect(find.text('Video'), findsNothing);

    await tester.tap(find.byType(IconAction));
    await tester.pumpAndSettle();
    expect(active, isEmpty);
    expect(find.text('Gift wrap'), findsNothing);
  });

  testWidgets('Clear all clears them too, and the panel shows it', (
    tester,
  ) async {
    await pump(
      tester,
      initial: const [
        OptionsFilter('status', {'draft'}, label: 'Status'),
        BoolFilter('video', true, label: 'Video'),
      ],
    );
    await tester.tap(find.text('Clear all'));
    await tester.pumpAndSettle();
    expect(active, isEmpty);

    await open(tester);
    final video = tester.widget<Segmented<bool?>>(
      find.byType(Segmented<bool?>).first,
    );
    expect(video.value, isNull);
  });

  testWidgets('the keyboard opens it, answers and closes it', (tester) async {
    await pump(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.byType(PopoverMenuSurface), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(answers(), {'video': true});

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(PopoverMenuSurface), findsNothing);
  });

  testWidgets('it is announced by its full name, each row by its own', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pump(tester);
    expect(find.bySemanticsLabel('More filters'), findsOneWidget);
    await open(tester);
    expect(find.bySemanticsLabel('Video, Has at least one'), findsOneWidget);
    expect(find.bySemanticsLabel('Gift wrap'), findsWidgets);
    handle.dispose();
  });

  testWidgets('it fits a phone, at a large text size too', (tester) async {
    await pump(tester, size: const Size(320, 568), textScale: 2);
    await open(tester);
    expect(tester.takeException(), isNull);
    final panel = tester.getRect(find.byType(PopoverMenuSurface));
    expect(panel.left, greaterThanOrEqualTo(0));
    expect(panel.right, lessThanOrEqualTo(320));
  });
}
