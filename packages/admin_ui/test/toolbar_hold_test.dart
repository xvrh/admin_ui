import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _fields = [
  OptionsFilterField('category', 'Category', [
    FilterOption('body', 'Body and mind'),
    FilterOption('rest', 'Rest'),
  ]),
  OptionsFilterField('language', 'Language', [FilterOption('en', 'English')]),
];

const _more = [BoolFilterField('video', 'Video')];

/// A filter's menu stays under the pointer while what is picked in it makes
/// the filters wider than the toolbar has room for.
void main() {
  var active = const <FilterCondition>[];

  /// A toolbar [spare] px wider than its controls need on one line, the
  /// search box at its widest.
  Future<void> pump(WidgetTester tester, {required double spare}) async {
    active = const [];
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Future<void> at(double width) async {
      tester.view.physicalSize = Size(width, 600);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(defaultTokens),
          home: Scaffold(
            body: Align(
              alignment: Alignment.topLeft,
              child: StatefulBuilder(
                builder: (context, setState) => CollectionToolbar(
                  onSearch: (_) {},
                  filterBar: FilterBar(
                    leading: const [SizedBox(width: 90, child: Text('All'))],
                    fields: _fields,
                    more: _more,
                    active: active,
                    onChanged: (next) => setState(() => active = next),
                  ),
                  trailing: [Button.primary('New', onPressed: () {})],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await at(2000);
    final needed =
        320 +
        AdminSpacing.sm +
        tester.getSize(find.byType(FilterBar)).width +
        AdminSpacing.md +
        tester.getSize(find.byType(Button)).width;
    await at(needed + spare);
  }

  Map<String, Rect> places(WidgetTester tester) => {
    'search': tester.getRect(find.byType(SearchField)),
    'category': tester.getTopLeft(find.text('Category')) & Size.zero,
    'new': tester.getRect(find.widgetWithText(Button, 'New')),
    'menu': tester.getTopLeft(find.byType(PopoverMenuSurface)) & Size.zero,
  };

  for (final spare in [0.0, 60.0]) {
    testWidgets('with $spare px to spare, answering under More moves nothing '
        'until it closes', (tester) async {
      await pump(tester, spare: spare);
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      final before = places(tester);
      final more = tester.getRect(find.text('More'));

      await tester.tap(find.text('Yes'));
      await tester.pumpAndSettle();
      expect(active, hasLength(1));
      expect(places(tester), before);
      expect(tester.getRect(find.text('More')), more);
      expect(
        tester.getRect(find.text('Clear all')).right,
        lessThan(before['new']!.left),
        reason: 'what is new wraps in the room the filters have',
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(PopoverMenuSurface), findsNothing);
      expect(
        tester.getRect(find.byType(FilterBar)).top,
        greaterThan(tester.getRect(find.byType(SearchField)).bottom),
        reason: 'closed, the filters take the line they need',
      );
      expect(
        tester.getRect(find.text('Clear all')).center.dy,
        closeTo(tester.getRect(find.text('Category')).center.dy, 1),
      );
    });
  }

  testWidgets('so it is while ticking options', (tester) async {
    await pump(tester, spare: 0);
    await tester.tap(find.text('Category'));
    await tester.pumpAndSettle();
    final before = places(tester);

    for (final option in ['Body and mind', 'Rest']) {
      await tester.tap(find.widgetWithText(ListboxOption, option));
      await tester.pumpAndSettle();
      expect(places(tester), before);
    }
  });

  testWidgets('a filter cleared from the bar with its menu open lets the '
      'toolbar go', (tester) async {
    await pump(tester, spare: 0);
    final line = tester.getSize(find.byType(CollectionToolbar)).height;
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yes'));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byType(CollectionToolbar)).height,
      greaterThan(line),
    );

    // Its own menu, which leaves with it.
    await tester.tap(find.text('Video'));
    await tester.pumpAndSettle();
    expect(find.byType(ListboxOption), findsNWidgets(2));
    await tester.tap(find.byType(IconAction));
    await tester.pumpAndSettle();
    expect(active, isEmpty);
    expect(find.byType(ListboxOption), findsNothing);
    expect(tester.getSize(find.byType(CollectionToolbar)).height, line);
  });

  testWidgets('a window resized meanwhile lays the toolbar out again', (
    tester,
  ) async {
    await pump(tester, spare: 0);
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Yes'));
    tester.view.physicalSize = const Size(400, 600);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      tester.getRect(find.byType(FilterBar)).top,
      greaterThan(tester.getRect(find.byType(SearchField)).bottom),
    );
  });
}
