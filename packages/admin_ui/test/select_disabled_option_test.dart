import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _plans = [
  SelectOption(value: 'free', label: 'Free', enabled: false),
  SelectOption(value: 'basic', label: 'Basic'),
  SelectOption(
    value: 'plus',
    label: 'Plus',
    description: 'Needs a verified address',
    enabled: false,
  ),
  SelectOption(value: 'pro', label: 'Pro'),
];

Widget _host(Widget child) => MaterialApp(
  theme: buildAppTheme(defaultTokens),
  home: Scaffold(
    body: Align(
      alignment: Alignment.topLeft,
      child: SizedBox(width: 320, child: child),
    ),
  ),
);

/// A select over [_plans] that keeps its own value, logging each pick.
Widget _select(
  List<String> picks, {
  String? initial,
  SelectAppearance appearance = SelectAppearance.dropdown,
  bool? searchable,
  Future<List<SelectOption<String>>> Function(String)? onSearch,
}) {
  var value = initial;
  return StatefulBuilder(
    builder: (context, setState) => Select<String>(
      options: _plans,
      value: value,
      appearance: appearance,
      searchable: searchable,
      onSearch: onSearch,
      onChanged: (v) {
        setState(() => value = v);
        picks.add(v);
      },
    ),
  );
}

/// A multi-select over [_plans] that keeps its own values.
Widget _multi(
  ValueChanged<Set<String>> onChanged, {
  required Set<String> initial,
  required MultiSelectAppearance appearance,
}) {
  var value = initial;
  return StatefulBuilder(
    builder: (context, setState) => MultiSelectBody(
      options: _plans,
      value: value,
      appearance: appearance,
      onChanged: (v) {
        setState(() => value = v);
        onChanged(v);
      },
    ),
  );
}

String? _highlighted(WidgetTester tester) {
  final rows = tester.widgetList<ListboxOption>(find.byType(ListboxOption));
  final at = rows.first.controller.highlighted;
  return rows.where((o) => o.index == at).firstOrNull?.label;
}

Future<void> _key(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder _row(String label) => find.widgetWithText(ListboxOption, label);

void main() {
  group('in the list', () {
    testWidgets('the keys pass over a disabled option', (tester) async {
      await tester.pumpWidget(_host(_select([])));
      await _tap(tester, find.byType(Select<String>));
      expect(_highlighted(tester), 'Basic');
      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(_highlighted(tester), 'Pro');
      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(_highlighted(tester), 'Basic');
      await _key(tester, LogicalKeyboardKey.home);
      expect(_highlighted(tester), 'Basic');
    });

    testWidgets('a tap on one picks nothing, and the list stays open', (
      tester,
    ) async {
      final picks = <String>[];
      await tester.pumpWidget(_host(_select(picks)));
      await _tap(tester, find.byType(Select<String>));
      await _tap(tester, _row('Plus'));
      expect(picks, isEmpty);
      await _tap(tester, _row('Pro'));
      expect(picks, ['pro']);
    });

    testWidgets('Enter in the filter picks the first match that is enabled', (
      tester,
    ) async {
      final picks = <String>[];
      await tester.pumpWidget(_host(_select(picks, searchable: true)));
      await _tap(tester, find.byType(Select<String>));
      await tester.enterText(find.byType(TextField), 'p');
      await tester.pumpAndSettle();
      expect(_row('Plus'), findsOneWidget);
      expect(_highlighted(tester), 'Pro');
      await _key(tester, LogicalKeyboardKey.enter);
      expect(picks, ['pro']);
    });

    testWidgets('so does Enter while a search still runs', (tester) async {
      final picks = <String>[];
      await tester.pumpWidget(
        _host(
          _select(
            picks,
            onSearch: (_) =>
                Future.delayed(const Duration(milliseconds: 100), () => _plans),
          ),
        ),
      );
      await tester.tap(find.byType(Select<String>));
      await tester.pump();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(picks, isEmpty);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(picks, ['basic']);
    });

    testWidgets('a disabled value shows, checked, and changes to another', (
      tester,
    ) async {
      final picks = <String>[];
      await tester.pumpWidget(_host(_select(picks, initial: 'plus')));
      expect(find.text('Plus'), findsOneWidget);
      await _tap(tester, find.byType(Select<String>));
      expect(tester.widget<ListboxOption>(_row('Plus')).selected, isTrue);
      await _tap(tester, _row('Basic'));
      expect(picks, ['basic']);
    });

    testWidgets('an option disabled while the list is open loses the '
        'highlight', (tester) async {
      Widget select({required bool pro}) => _host(
        Select<String>(
          options: [
            const SelectOption(value: 'basic', label: 'Basic'),
            SelectOption(value: 'pro', label: 'Pro', enabled: pro),
          ],
          value: 'pro',
          onChanged: (_) {},
        ),
      );
      await tester.pumpWidget(select(pro: true));
      await _tap(tester, find.byType(Select<String>));
      expect(_highlighted(tester), 'Pro');
      await tester.pumpWidget(select(pro: false));
      await tester.pumpAndSettle();
      expect(_highlighted(tester), 'Basic');
    });

    testWidgets('it is announced as disabled', (tester) async {
      await tester.pumpWidget(_host(_select([])));
      await _tap(tester, find.byType(Select<String>));
      expect(
        tester.getSemantics(_row('Plus')),
        isSemantics(
          label: 'Plus\nNeeds a verified address',
          hint: '3 of 4',
          hasEnabledState: true,
          isEnabled: false,
          hasTapAction: false,
        ),
      );
    });
  });

  for (final appearance in [
    SelectAppearance.segmented,
    SelectAppearance.radio,
  ]) {
    testWidgets(
      '${appearance.name}: a tap on a disabled option picks nothing',
      (tester) async {
        final picks = <String>[];
        await tester.pumpWidget(_host(_select(picks, appearance: appearance)));
        await _tap(tester, find.text('Plus'));
        expect(picks, isEmpty);
        await _tap(tester, find.text('Pro'));
        expect(picks, ['pro']);
      },
    );
  }

  testWidgets('radio: Tab and the arrows pass over a disabled option', (
    tester,
  ) async {
    final picks = <String>[];
    await tester.pumpWidget(
      _host(_select(picks, appearance: SelectAppearance.radio)),
    );
    await _key(tester, LogicalKeyboardKey.tab);
    await _key(tester, LogicalKeyboardKey.arrowDown);
    await _key(tester, LogicalKeyboardKey.arrowDown);
    await _key(tester, LogicalKeyboardKey.arrowUp);
    expect(picks, ['pro', 'basic', 'pro']);
  });

  testWidgets('radio: a disabled value leaves the Tab stop to another', (
    tester,
  ) async {
    final picks = <String>[];
    await tester.pumpWidget(
      _host(
        _select(picks, initial: 'plus', appearance: SelectAppearance.radio),
      ),
    );
    await _key(tester, LogicalKeyboardKey.tab);
    await _key(tester, LogicalKeyboardKey.arrowDown);
    expect(picks, ['pro']);
  });

  group('multi-choice', () {
    for (final appearance in MultiSelectAppearance.values) {
      testWidgets('${appearance.name}: a disabled option is neither added nor '
          'taken away', (tester) async {
        var value = {'plus'};
        await tester.pumpWidget(
          _host(
            _multi((v) => value = v, initial: value, appearance: appearance),
          ),
        );
        if (appearance == MultiSelectAppearance.tokens) {
          await _tap(tester, find.byType(FieldTrigger));
        }
        Finder option(String label) =>
            appearance == MultiSelectAppearance.tokens
            ? _row(label)
            : find.text(label);
        await _tap(tester, option('Plus'));
        await _tap(tester, option('Free'));
        expect(value, {'plus'});
        await _tap(tester, option('Pro'));
        expect(value, {'plus', 'pro'});
      });
    }

    testWidgets('a disabled option’s token has no remove button', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          _multi(
            (_) {},
            initial: {'plus', 'pro'},
            appearance: MultiSelectAppearance.tokens,
          ),
        ),
      );
      FieldToken token(String label) =>
          tester.widget(find.widgetWithText(FieldToken, label));
      expect(token('Plus').onRemove, isNull);
      expect(token('Pro').onRemove, isNotNull);
    });
  });

  testWidgets('read-only, a disabled value keeps its contrast', (tester) async {
    Future<Color?> ink({required bool enabled}) async {
      await tester.pumpWidget(
        _host(
          Select<String>(
            options: [
              SelectOption(value: 'plus', label: 'Plus', enabled: enabled),
            ],
            value: 'plus',
            appearance: SelectAppearance.radio,
          ),
        ),
      );
      return tester.widget<Text>(find.text('Plus')).style?.color;
    }

    expect(await ink(enabled: false), await ink(enabled: true));
  });
}
