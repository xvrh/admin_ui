import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// A table with groupOf heads each run of rows of one group with a row of
// its own, which is no data row.

class _Entry {
  final int id;
  final String name;
  final String? day;
  const _Entry(this.id, this.name, [this.day]);
}

const _entries = [
  _Entry(0, 'Alder', 'Monday'),
  _Entry(1, 'Birch', 'Monday'),
  _Entry(2, 'Cedar', 'Tuesday'),
];

/// The default theme's standard row, header and cell padding.
const _row = 52.0;
const _header = 44.0;
const _padX = 12.0;

class _Harness extends StatefulWidget {
  final List<_Entry> rows;
  final TableGroupStyle style;
  final bool shrinkWrap;
  final bool fits;
  final bool pinned;
  final double noteWidth;
  final void Function(_Entry row)? onRowTap;

  const _Harness({
    this.rows = _entries,
    this.style = TableGroupStyle.band,
    this.shrinkWrap = true,
    this.fits = false,
    this.pinned = false,
    this.noteWidth = 500,
    this.onRowTap,
  });

  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  Set<_Entry> selected = {};

  @override
  Widget build(BuildContext context) {
    final table = CollectionTable<_Entry>(
      rows: widget.rows,
      rowKey: (e) => e.id,
      shrinkWrap: widget.shrinkWrap,
      rowsFitContent: widget.fits,
      groupOf: (e) => e.day,
      groupStyle: widget.style,
      selected: selected,
      onSelectionChanged: (s) => setState(() => selected = s),
      onRowTap: widget.onRowTap,
      rowMenu: (e) => [MenuItem('Open ${e.name}', onSelect: () {})],
      columns: [
        TableColumn(
          id: 'name',
          label: 'Name',
          fixed: 200,
          pinned: widget.pinned,
          cell: (e) => Text(e.name),
        ),
        TableColumn(
          id: 'note',
          label: 'Note',
          minWidth: widget.noteWidth,
          cell: (e) => Text('Note ${e.id}'),
        ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextButton(onPressed: () {}, child: const Text('Before')),
        if (widget.shrinkWrap) table else SizedBox(height: 400, child: table),
      ],
    );
  }
}

Future<void> _pump(
  WidgetTester tester,
  Widget harness, {
  TextDirection direction = TextDirection.ltr,
}) async {
  tester.view
    ..physicalSize = const Size(800, 600)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: buildAppTheme(defaultTokens),
      home: Directionality(
        textDirection: direction,
        child: Scaffold(body: SingleChildScrollView(child: harness)),
      ),
    ),
  );
}

Rect _rect(WidgetTester tester, String text) =>
    tester.getRect(find.text(text, skipOffstage: false));

Rect get _table => _tester!.getRect(find.byType(CollectionTable<_Entry>));
WidgetTester? _tester;

/// A group's row: the caption's line with cellPaddingY above and below.
double _groupHeight(WidgetTester tester) {
  final context = tester.element(find.byType(CollectionTable<_Entry>));
  return (lineHeightOf(context, context.type.caption) +
          2 * context.tableMetrics.cellPaddingY)
      .ceilToDouble();
}

Finder get _ring => find.byWidgetPredicate((w) => w is FocusRing && w.focused);

/// Whether the focused cell is on the row of [text].
bool _ringOn(WidgetTester tester, String text) =>
    (tester.getRect(_ring).center.dy - tester.getCenter(find.text(text)).dy)
        .abs() <
    2;

Future<void> _key(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  await tester.pump();
}

void main() {
  setUp(() {
    FocusManager.instance.highlightStrategy =
        FocusHighlightStrategy.alwaysTraditional;
  });
  tearDown(() {
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.automatic;
    _tester = null;
  });

  testWidgets('a group row heads each run of rows of one group, and none '
      'heads the rows of no group', (tester) async {
    _tester = tester;
    await _pump(
      tester,
      const _Harness(rows: [_Entry(9, 'Loose'), ..._entries]),
    );
    final group = _groupHeight(tester);
    expect(group, lessThan(_row));
    expect(find.text('Monday'), findsOneWidget);
    expect(find.text('Tuesday'), findsOneWidget);

    final top = _table.top + _header;
    double rowTop(String name) => top + _rect(tester, name).center.dy - top;
    expect(rowTop('Loose'), top + _row / 2);
    expect(_rect(tester, 'Monday').center.dy, top + _row + group / 2);
    expect(rowTop('Alder'), top + _row + group + _row / 2);
    expect(rowTop('Birch'), top + 2 * _row + group + _row / 2);
    expect(_rect(tester, 'Tuesday').center.dy, top + 3 * _row + 1.5 * group);
    expect(rowTop('Cedar'), top + 3 * _row + 2 * group + _row / 2);
    expect(_table.height, _header + 4 * _row + 2 * group);
  });

  testWidgets('a group row takes no tap, selection, menu or hover', (
    tester,
  ) async {
    final opened = <String>[];
    await _pump(tester, _Harness(onRowTap: (e) => opened.add(e.name)));

    expect(
      find.byType(Check),
      findsNWidgets(1 + 3),
      reason: 'the header and the data rows only',
    );
    await tester.tap(find.text('Monday'));
    await tester.pumpAndSettle();
    // At the row's far end, where its selection column would be.
    await tester.tapAt(Offset(_padX, tester.getCenter(find.text('Monday')).dy));
    await tester.pumpAndSettle();
    expect(opened, isEmpty);
    expect(
      tester.state<_HarnessState>(find.byType(_Harness)).selected,
      isEmpty,
    );

    final mouse = await tester.startGesture(
      tester.getCenter(find.text('Monday')),
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    addTearDown(mouse.removePointer);
    await mouse.up();
    await tester.pumpAndSettle();
    expect(find.textContaining('Open '), findsNothing);

    final wash = tester
        .element(find.byType(CollectionTable<_Entry>))
        .colors
        .tableRowHover;
    Iterable<ColoredBox> washes() => tester
        .widgetList<ColoredBox>(find.byType(ColoredBox))
        .where((b) => b.color == wash);
    await mouse.moveTo(tester.getCenter(find.text('Alder')));
    await tester.pump();
    expect(washes(), isNotEmpty, reason: 'a data row shows its hover');
    await mouse.moveTo(tester.getCenter(find.text('Tuesday')));
    await tester.pump();
    expect(washes(), isEmpty);

    // A data row still opens.
    await tester.tap(find.text('Cedar'));
    await tester.pumpAndSettle();
    expect(opened, ['Cedar']);
  });

  testWidgets('the keyboard steps over group rows', (tester) async {
    await _pump(tester, const _Harness());
    await _key(tester, LogicalKeyboardKey.tab);
    await _key(tester, LogicalKeyboardKey.tab);
    expect(_ringOn(tester, 'Alder'), isTrue, reason: 'past the first group');
    await _key(tester, LogicalKeyboardKey.arrowDown);
    expect(_ringOn(tester, 'Birch'), isTrue);
    await _key(tester, LogicalKeyboardKey.arrowDown);
    expect(_ringOn(tester, 'Cedar'), isTrue);
    await _key(tester, LogicalKeyboardKey.arrowDown);
    expect(_ringOn(tester, 'Cedar'), isTrue, reason: 'the last row');
    await _key(tester, LogicalKeyboardKey.arrowUp);
    expect(_ringOn(tester, 'Birch'), isTrue);
    await _key(tester, LogicalKeyboardKey.arrowUp);
    expect(_ringOn(tester, 'Alder'), isTrue);
    await _key(tester, LogicalKeyboardKey.arrowUp);
    expect(
      _ringOn(tester, 'Name'),
      isTrue,
      reason: 'over the first group, to the header',
    );
    await _key(tester, LogicalKeyboardKey.pageDown);
    expect(_ringOn(tester, 'Alder'), isTrue);
    await _key(tester, LogicalKeyboardKey.pageDown);
    expect(_ringOn(tester, 'Cedar'), isTrue);
    await _key(tester, LogicalKeyboardKey.pageUp);
    expect(_ringOn(tester, 'Alder'), isTrue);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    expect(_ringOn(tester, 'Note 2'), isTrue);

    // Space selects the row the ring is on, and numbers rows as data.
    await _key(tester, LogicalKeyboardKey.home);
    await _key(tester, LogicalKeyboardKey.space);
    expect(
      tester.state<_HarnessState>(find.byType(_Harness)).selected.single.name,
      'Cedar',
    );
  });

  testWidgets('in a table that scrolls itself, the keyboard shows a row with '
      'the group row heading it, and a page counts group rows', (tester) async {
    _tester = tester;
    await _pump(
      tester,
      _Harness(
        shrinkWrap: false,
        rows: [
          for (var i = 0; i < 12; i++) _Entry(i, 'Row $i', 'Week ${i ~/ 4}'),
        ],
      ),
    );
    bool shown(String text) {
      final rect = _rect(tester, text);
      return rect.top >= _table.top + _header - 0.5 &&
          rect.bottom <= _table.bottom + 0.5;
    }

    await _key(tester, LogicalKeyboardKey.tab);
    await _key(tester, LogicalKeyboardKey.tab);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    expect(_ringOn(tester, 'Row 11'), isTrue);
    for (var i = 0; i < 7; i++) {
      await _key(tester, LogicalKeyboardKey.arrowUp);
    }
    expect(_ringOn(tester, 'Row 4'), isTrue);
    expect(shown('Week 1'), isTrue, reason: 'the group row over it');

    // A body of 356: six rows and a group row fit, the seventh row not.
    await _key(tester, LogicalKeyboardKey.pageDown);
    expect(_ringOn(tester, 'Row 10'), isTrue);
    expect(shown('Row 10'), isTrue);
    await _key(tester, LogicalKeyboardKey.pageUp);
    expect(_ringOn(tester, 'Row 4'), isTrue);
    expect(shown('Week 1'), isTrue);
    await _key(tester, LogicalKeyboardKey.pageUp);
    expect(_ringOn(tester, 'Row 0'), isTrue, reason: 'over the first group');
    expect(shown('Week 0'), isTrue);
  });

  testWidgets('a focused cell that new groups put on a group row moves to '
      'the row it heads', (tester) async {
    await _pump(tester, const _Harness());
    await _key(tester, LogicalKeyboardKey.tab);
    await _key(tester, LogicalKeyboardKey.tab);
    await _key(tester, LogicalKeyboardKey.arrowDown);
    await _key(tester, LogicalKeyboardKey.arrowDown);
    expect(_ringOn(tester, 'Cedar'), isTrue);

    // Grid row 5, Cedar's, becomes the Wednesday group's.
    await _pump(
      tester,
      const _Harness(
        rows: [
          _Entry(0, 'Alder', 'Monday'),
          _Entry(1, 'Birch', 'Tuesday'),
          _Entry(2, 'Cedar', 'Wednesday'),
        ],
      ),
    );
    expect(_ring, findsOneWidget, reason: 'in the same frame');
    expect(_ringOn(tester, 'Cedar'), isTrue);
  });

  testWidgets('assistive technology hears a group label as a heading, and '
      'numbers the data rows alone', (tester) async {
    final handle = tester.ensureSemantics();
    await _pump(tester, const _Harness());
    expect(
      tester.getSemantics(find.text('Tuesday')),
      isSemantics(label: 'Tuesday', isHeader: true, isButton: false),
    );
    final checks = tester.widgetList<Check>(find.byType(Check)).toList();
    expect(
      [for (final c in checks.skip(1)) c.semanticLabel],
      ['Select row 1', 'Select row 2', 'Select row 3'],
    );
    handle.dispose();
  });

  testWidgets('the label lines up with the first column after the '
      'checkboxes', (tester) async {
    await _pump(tester, const _Harness());
    expect(_rect(tester, 'Monday').left, _rect(tester, 'Alder').left);

    await _pump(tester, const _Harness(), direction: TextDirection.rtl);
    expect(_rect(tester, 'Monday').right, _rect(tester, 'Alder').right);
  });

  testWidgets('where pinned columns part the row, the label stays with its '
      'column, and the rest of the row scrolls on', (tester) async {
    await _pump(
      tester,
      const _Harness(pinned: true, noteWidth: 800, style: TableGroupStyle.rule),
    );
    final alder = _rect(tester, 'Alder');
    expect(_rect(tester, 'Monday').left, alder.left);
    final note = _rect(tester, 'Note 0');

    await tester.drag(find.text('Note 0'), const Offset(-200, 0));
    await tester.pumpAndSettle();
    expect(
      _rect(tester, 'Note 0').left,
      lessThan(note.left - 100),
      reason: 'scrolled',
    );
    expect(_rect(tester, 'Alder'), alder, reason: 'pinned');
    expect(_rect(tester, 'Monday').left, alder.left, reason: 'with its column');
    final rules = _rules(tester, 'Monday');
    expect(rules, hasLength(2), reason: 'one on each side of the edge');
    expect(
      rules.map((r) => r.right).reduce(_max),
      greaterThanOrEqualTo(800),
      reason: 'to the end of the row',
    );
  });

  testWidgets('a rule group draws its label in muted text, then a rule to '
      'the end of the row', (tester) async {
    await _pump(tester, const _Harness(style: TableGroupStyle.rule));
    final label = _rect(tester, 'Monday');
    final rules = _rules(tester, 'Monday');
    expect(rules, hasLength(1));
    final rule = rules.single;
    expect(rule.left, greaterThan(label.right));
    expect(rule.right, 800, reason: 'the end of the row');
    expect(rule.height, 1);
    expect(rule.center.dy, closeTo(label.center.dy, 1));

    final context = tester.element(find.text('Monday'));
    expect(
      tester.widget<Text>(find.text('Monday')).style?.color,
      tableMutedStyle(context, context.type.caption).color,
    );
  });

  testWidgets('a band group draws its label in semibold on the muted band', (
    tester,
  ) async {
    await _pump(tester, const _Harness());
    final text = tester.widget<Text>(find.text('Monday'));
    expect(text.style?.fontWeight, FontWeight.w600);
    expect(_rules(tester, 'Monday'), isEmpty);
  });

  testWidgets('group rows keep their height in a table with a height of its '
      'own, and in one whose rows fit their content', (tester) async {
    _tester = tester;
    await _pump(tester, const _Harness(shrinkWrap: false));
    final group = _groupHeight(tester);
    final top = _table.top + _header;
    expect(_rect(tester, 'Alder').center.dy, top + group + _row / 2);
    expect(
      _rect(tester, 'Cedar').center.dy,
      top + 2 * group + 2 * _row + _row / 2,
    );

    await _pump(tester, const _Harness(fits: true));
    expect(_table.height, _header + 2 * group + 3 * _row);
    expect(
      _rect(tester, 'Tuesday').center.dy,
      _table.top + _header + 2 * _row + 1.5 * group,
    );
  });
}

double _max(double a, double b) => a > b ? a : b;

/// The rules drawn on the row of the group [label].
List<Rect> _rules(WidgetTester tester, String label) {
  final y = tester.getCenter(find.text(label)).dy;
  final color = tester.element(find.text(label)).colors.border;
  return [
    for (final element
        in find
            .byWidgetPredicate((w) => w is ColoredBox && w.color == color)
            .evaluate())
      if (tester.getRect(find.byElementPredicate((e) => e == element))
          case final rect when (rect.center.dy - y).abs() < 4)
        rect,
  ];
}
