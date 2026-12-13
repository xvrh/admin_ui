import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _options = [
  SwatchOption('red', Colors.red, 'Red'),
  SwatchOption('green', Colors.green, 'Green'),
  SwatchOption('blue', Colors.blue, 'Blue'),
];

Widget _host(Widget child, {TextDirection direction = TextDirection.ltr}) =>
    MaterialApp(
      theme: buildAppTheme(defaultTokens),
      home: Directionality(
        textDirection: direction,
        child: Scaffold(body: Center(child: child)),
      ),
    );

/// A row between two buttons that takes each pick it hands out, recorded in
/// [picks]; one that takes none keeps showing [value].
class const _Live({
  required final String value,
  required final List<String> picks,
  final bool takes = true,
  final List<SwatchOption<String>> options = _options,
}) extends StatefulWidget {
  @override
  State<_Live> createState() => _LiveState();
}

class _LiveState extends State<_Live> {
  late String _value = widget.value;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Button('Before', onPressed: () {}),
      SwatchRow<String>(
        options: widget.options,
        value: _value,
        onChanged: (value) => setState(() {
          widget.picks.add(value);
          if (widget.takes) _value = value;
        }),
      ),
      Button('After', onPressed: () {}),
    ],
  );
}

BuildContext? get _focus => FocusManager.instance.primaryFocus?.context;

/// The label of the swatch that holds the keyboard focus.
String? _focusedSwatch() =>
    _focus?.findAncestorWidgetOfExactType<Tip>()?.message;

/// The label of the button that holds the keyboard focus.
String? _focusedButton() =>
    _focus?.findAncestorWidgetOfExactType<Button>()?.label;

Future<void> _key(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pump();
}

/// The swatch named [label].
Finder _swatch(String label) =>
    find.byWidgetPredicate((w) => w is Tip && w.message == label);

void main() {
  group('with a pointer', () {
    testWidgets('a tap picks a swatch', (tester) async {
      final picks = <String>[];
      await tester.pumpWidget(_host(_Live(value: 'red', picks: picks)));
      await tester.tap(_swatch('Blue'));
      expect(picks, ['blue']);
    });

    testWidgets('a tap on the picked swatch says nothing', (tester) async {
      final picks = <String>[];
      await tester.pumpWidget(_host(_Live(value: 'red', picks: picks)));
      await tester.tap(_swatch('Red'));
      expect(picks, isEmpty);
    });
  });

  group('with the keyboard', () {
    testWidgets('the row is one Tab stop, on the picked swatch', (
      tester,
    ) async {
      await tester.pumpWidget(_host(const _Live(value: 'green', picks: [])));
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_focusedButton(), 'Before');
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_focusedSwatch(), 'Green');
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_focusedButton(), 'After');
    });

    testWidgets('with nothing picked, Tab lands on the first swatch', (
      tester,
    ) async {
      await tester.pumpWidget(_host(const _Live(value: 'none', picks: [])));
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_focusedSwatch(), 'Red');
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_focusedButton(), 'After');
    });

    testWidgets('the Tab stop follows the pick', (tester) async {
      final picks = <String>[];
      await tester.pumpWidget(_host(_Live(value: 'red', picks: picks)));
      await tester.tap(_swatch('Blue'));
      await tester.pump();
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_focusedSwatch(), 'Blue');
    });

    for (final (key, lands) in [
      (LogicalKeyboardKey.arrowRight, 'Blue'),
      (LogicalKeyboardKey.arrowDown, 'Blue'),
      (LogicalKeyboardKey.arrowLeft, 'Red'),
      (LogicalKeyboardKey.arrowUp, 'Red'),
      (LogicalKeyboardKey.home, 'Red'),
      (LogicalKeyboardKey.end, 'Blue'),
    ]) {
      testWidgets('${key.keyLabel} moves to $lands and picks it', (
        tester,
      ) async {
        final picks = <String>[];
        await tester.pumpWidget(_host(_Live(value: 'green', picks: picks)));
        await _key(tester, LogicalKeyboardKey.tab);
        await _key(tester, LogicalKeyboardKey.tab);
        await _key(tester, key);
        expect(_focusedSwatch(), lands);
        expect(picks, [lands.toLowerCase()]);
      });
    }

    testWidgets('the arrows wrap around the ends', (tester) async {
      final picks = <String>[];
      await tester.pumpWidget(_host(_Live(value: 'blue', picks: picks)));
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.arrowRight);
      expect(_focusedSwatch(), 'Red');
      await _key(tester, LogicalKeyboardKey.arrowLeft);
      expect(_focusedSwatch(), 'Blue');
      expect(picks, ['red', 'blue']);
    });

    testWidgets('right to left, the left arrow moves to the next', (
      tester,
    ) async {
      final picks = <String>[];
      await tester.pumpWidget(
        _host(
          _Live(value: 'green', picks: picks),
          direction: TextDirection.rtl,
        ),
      );
      // The next swatch is drawn to the left of the one before it.
      expect(
        tester.getCenter(_swatch('Blue')).dx,
        lessThan(tester.getCenter(_swatch('Green')).dx),
      );
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.arrowLeft);
      expect(_focusedSwatch(), 'Blue');
      await _key(tester, LogicalKeyboardKey.arrowRight);
      await _key(tester, LogicalKeyboardKey.arrowRight);
      expect(_focusedSwatch(), 'Red');
      // Down and up are the order's, whatever the direction.
      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(_focusedSwatch(), 'Green');
      expect(picks, ['blue', 'green', 'red', 'green']);
    });

    testWidgets('Space and Enter pick the swatch under the focus', (
      tester,
    ) async {
      final picks = <String>[];
      // An owner that takes no pick: the focus moves, the value stays.
      await tester.pumpWidget(
        _host(_Live(value: 'red', picks: picks, takes: false)),
      );
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.arrowRight);
      expect(_focusedSwatch(), 'Green');
      await _key(tester, LogicalKeyboardKey.space);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(picks, ['green', 'green', 'green']);
    });

    testWidgets('a key the row has no use for is left to the page', (
      tester,
    ) async {
      final picks = <String>[];
      final heard = <LogicalKeyboardKey>[];
      await tester.pumpWidget(
        _host(
          Focus(
            canRequestFocus: false,
            skipTraversal: true,
            onKeyEvent: (_, event) {
              if (event is KeyDownEvent) heard.add(event.logicalKey);
              return KeyEventResult.ignored;
            },
            child: _Live(value: 'red', picks: picks),
          ),
        ),
      );
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_focusedSwatch(), 'Red');
      heard.clear();
      await _key(tester, LogicalKeyboardKey.keyA);
      await _key(tester, LogicalKeyboardKey.arrowRight);
      expect(heard, [LogicalKeyboardKey.keyA]);
      expect(picks, ['green']);
    });

    testWidgets('a row with fewer swatches keeps its Tab stop', (tester) async {
      final picks = <String>[];
      await tester.pumpWidget(_host(_Live(value: 'blue', picks: picks)));
      await tester.pumpWidget(
        _host(
          _Live(value: 'blue', picks: picks, options: _options.sublist(0, 2)),
        ),
      );
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.tab);
      // Blue is picked and gone: the first swatch takes the stop.
      expect(_focusedSwatch(), 'Red');
      await _key(tester, LogicalKeyboardKey.end);
      expect(_focusedSwatch(), 'Green');
      expect(picks, ['green']);
    });

    testWidgets('disabled, the row is no Tab stop and picks nothing', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SwatchRow<String>(options: _options, value: 'red'),
              Button('After', onPressed: () {}),
            ],
          ),
        ),
      );
      await tester.tap(_swatch('Blue'));
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_focusedButton(), 'After');
    });
  });

  group('read out', () {
    /// Whether [node] sits in a radio group, and the group's name.
    String? groupOf(SemanticsNode node) {
      for (var n = node.parent; n != null; n = n.parent) {
        if (n.getSemanticsData().role == SemanticsRole.radioGroup) {
          return n.label;
        }
      }
      return null;
    }

    testWidgets('the swatches are radios in a group with a name', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          SwatchRow<String>(
            options: _options,
            value: 'green',
            onChanged: (_) {},
            semanticLabel: 'Accent colour',
          ),
        ),
      );
      for (final option in _options) {
        expect(
          groupOf(tester.getSemantics(find.bySemanticsLabel(option.label))),
          'Accent colour',
          reason: option.label,
        );
      }
      expect(
        tester.getSemantics(find.bySemanticsLabel('Green')),
        isSemantics(
          label: 'Green',
          isInMutuallyExclusiveGroup: true,
          hasCheckedState: true,
          isChecked: true,
          isFocusable: true,
          hasEnabledState: true,
          isEnabled: true,
          hasTapAction: true,
          hasFocusAction: true,
        ),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Red')),
        isSemantics(
          label: 'Red',
          isInMutuallyExclusiveGroup: true,
          hasCheckedState: true,
          isChecked: false,
          isFocusable: true,
          hasEnabledState: true,
          isEnabled: true,
          hasTapAction: true,
          hasFocusAction: true,
        ),
      );
      // A swatch's tip is its name, and is not read a second time.
      expect(find.bySemanticsLabel('Green'), findsOneWidget);
      expect(
        find.semantics.byPredicate((node) => node.tooltip.isNotEmpty),
        findsNothing,
      );
      handle.dispose();
    });

    testWidgets('the group is a node of its own, with a name and no state', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          Semantics(
            container: true,
            child: const _Live(value: 'green', picks: []),
          ),
        ),
      );
      // What stands beside the row is outside its group, in a node that
      // holds them both too.
      expect(groupOf(tester.getSemantics(find.text('Before'))), isNull);
      expect(groupOf(tester.getSemantics(find.text('After'))), isNull);

      await tester.pumpWidget(
        _host(
          SwatchRow<String>(
            options: _options,
            value: 'green',
            onChanged: (_) {},
            semanticLabel: 'Accent colour',
          ),
        ),
      );
      var group = tester.getSemantics(find.bySemanticsLabel('Green')).parent;
      while (group != null &&
          group.getSemanticsData().role != SemanticsRole.radioGroup) {
        group = group.parent;
      }
      // The swatches take the focus, and the group none.
      expect(
        group,
        matchesSemantics(
          label: 'Accent colour',
          role: SemanticsRole.radioGroup,
          children: [anything],
        ),
      );
      handle.dispose();
    });

    testWidgets('a group with no name is a group all the same', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(
          SwatchRow<String>(
            options: _options,
            value: 'green',
            onChanged: (_) {},
          ),
        ),
      );
      expect(groupOf(tester.getSemantics(find.bySemanticsLabel('Red'))), '');
      handle.dispose();
    });

    testWidgets('disabled, each swatch still says what is picked', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _host(const SwatchRow<String>(options: _options, value: 'green')),
      );
      expect(
        tester.getSemantics(find.bySemanticsLabel('Green')),
        isSemantics(
          label: 'Green',
          isInMutuallyExclusiveGroup: true,
          hasCheckedState: true,
          isChecked: true,
          hasEnabledState: true,
          isEnabled: false,
        ),
      );
      handle.dispose();
    });
  });
}
