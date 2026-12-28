import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:two_dimensional_scrollables/two_dimensional_scrollables.dart';

// A table's rows of their own: an accent edge, a background, and a detail
// opened under a row.

class const _Line(final int id, final String name);

const _lines = [_Line(0, 'Alder'), _Line(1, 'Birch'), _Line(2, 'Cedar')];

const _accent = Color(0xFFD24B3E);
const _fill = Color(0xFFFFF4E5);
const _detailFill = Color(0xFFEAF2FF);

/// The default theme's standard row and header, and its cell padding.
const _row = 52.0;
const _header = 44.0;
const _padX = 12.0;

class const _Harness({
  final Set<int> open = const {},
  final bool accents = false,
  final bool fills = false,
  final bool selectable = false,
  final bool detailAccent = true,
  final Color? detailFill,
  final void Function(_Line row)? onRowTap,
}) extends StatefulWidget {
  @override
  State<_Harness> createState() => _HarnessState();
}

class _HarnessState extends State<_Harness> {
  late final open = {...widget.open};
  Set<_Line> selected = {};
  final pressed = <String>[];
  final geometry = <int, TableColumnGeometry>{};

  void openDetail(int id) => setState(() => open.add(id));

  void closeDetail(int id) => setState(() => open.remove(id));

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextButton(onPressed: () {}, child: const Text('Before')),
        CollectionTable<_Line>(
          rows: _lines,
          rowKey: (l) => l.id,
          shrinkWrap: true,
          onRowTap: widget.onRowTap,
          selected: widget.selectable ? selected : null,
          onSelectionChanged: widget.selectable
              ? (s) => setState(() => selected = s)
              : null,
          rowAccent: widget.accents ? (l) => l.id == 1 ? null : _accent : null,
          rowFill: widget.fills ? (l) => l.id == 0 ? _fill : null : null,
          rowDetail: (l) => !open.contains(l.id)
              ? null
              : TableRowDetail(
                  fill: widget.detailFill,
                  accent: widget.detailAccent,
                  builder: (context, columns) {
                    geometry[l.id] = columns;
                    return Column(
                      key: ValueKey('detail ${l.id}'),
                      children: [
                        columns.span('note', child: Text('Detail ${l.name}')),
                        columns.span(
                          'name',
                          last: 'note',
                          child: Row(
                            children: [
                              TextButton(
                                onPressed: () => pressed.add(l.name),
                                child: Text('Act ${l.name}'),
                              ),
                              _Counter(id: l.id),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
          columns: [
            TableColumn(
              id: 'toggle',
              label: 'Open',
              fixed: 120,
              cell: (l) => TextButton(
                key: ValueKey('toggle ${l.id}'),
                onPressed: () => setState(
                  () =>
                      open.contains(l.id) ? open.remove(l.id) : open.add(l.id),
                ),
                child: const Text('More'),
              ),
            ),
            TableColumn(
              id: 'name',
              label: 'Name',
              fixed: 200,
              cell: (l) => Text(l.name),
            ),
            TableColumn(
              id: 'note',
              label: 'Note',
              minWidth: 300,
              cell: (l) => Text('Note ${l.id}'),
            ),
          ],
        ),
        TextButton(onPressed: () {}, child: const Text('After')),
      ],
    );
  }
}

/// A detail's own state: how often it was pressed.
class const _Counter({required final int id}) extends StatefulWidget {
  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  var count = 0;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () => setState(() => count++),
    child: Text('Count $count'),
  );
}

/// An editor that counts the states made of it.
class const _Probe({required final VoidCallback onInit})
    extends StatefulWidget {
  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  @override
  void initState() {
    super.initState();
    widget.onInit();
  }

  @override
  Widget build(BuildContext context) => const TextField();
}

Future<void> _pump(
  WidgetTester tester,
  Widget harness, {
  double width = 800,
  TextDirection direction = TextDirection.ltr,
}) async {
  tester.view
    ..physicalSize = Size(width, 700)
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

_HarnessState _state(WidgetTester tester) =>
    tester.state<_HarnessState>(find.byType(_Harness));

Rect get _tableRect => _tester!.getRect(find.byType(CollectionTable<_Line>));
WidgetTester? _tester;

Rect _rect(WidgetTester tester, String text) =>
    tester.getRect(find.text(text, skipOffstage: false));

TableCellBuilderDelegate _delegate(WidgetTester tester) =>
    tester
            .widget<TwoDimensionalScrollView>(
              find.byWidgetPredicate((w) => w is TwoDimensionalScrollView),
            )
            .delegate
        as TableCellBuilderDelegate;

TableSpanDecoration _decoration(WidgetTester tester, int row) =>
    _delegate(tester).buildRow(row)!.backgroundDecoration!;

/// The boxes painted in [color].
List<Rect> _boxes(WidgetTester tester, Color color) => [
  for (final element
      in find
          .byWidgetPredicate((w) => w is ColoredBox && w.color == color)
          .evaluate())
    tester.getRect(find.byElementPredicate((e) => e == element)),
];

Finder get _ring => find.byWidgetPredicate((w) => w is FocusRing && w.focused);

/// The text of the control that holds focus.
String? _focused(WidgetTester tester) {
  final context = FocusManager.instance.primaryFocus?.context;
  if (context == null) return null;
  final texts = find
      .descendant(
        of: find.byWidget(context.widget),
        matching: find.byType(Text),
      )
      .evaluate();
  return texts.isEmpty ? null : (texts.first.widget as Text).data;
}

Future<void> _shiftTab(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.pump();
}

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

  group('the accent edge', () {
    testWidgets('a strip 3 pixels wide down the leading edge of each row '
        'that has one, and the columns stay under their header', (
      tester,
    ) async {
      _tester = tester;
      await _pump(tester, const _Harness());
      final plain = {
        for (final text in ['Name', 'Note', 'Alder', 'Note 0', 'Birch'])
          text: _rect(tester, text),
      };

      await _pump(tester, const _Harness(accents: true));
      for (final MapEntry(key: text, value: rect) in plain.entries) {
        expect(_rect(tester, text), rect, reason: '$text has not moved');
      }
      final strips = _boxes(tester, _accent);
      expect(strips, hasLength(2), reason: 'Alder and Cedar, not Birch');
      final top = _tableRect.top + _header;
      expect(strips[0], Rect.fromLTWH(_tableRect.left, top, 3, _row));
      expect(
        strips[1],
        Rect.fromLTWH(_tableRect.left, top + 2 * _row, 3, _row),
      );
    });

    testWidgets('right to left, on the right', (tester) async {
      _tester = tester;
      await _pump(
        tester,
        const _Harness(accents: true),
        direction: TextDirection.rtl,
      );
      final strip = _boxes(tester, _accent).first;
      expect(strip.right, _tableRect.right);
      expect(strip.width, 3);
      expect(_rect(tester, 'Alder').right, _rect(tester, 'Name').right);
    });

    testWidgets('an open editor in the first column keeps its state as the '
        'edge comes and goes', (tester) async {
      final accent = ValueNotifier<Color?>(null);
      addTearDown(accent.dispose);
      var editors = 0;
      await _pump(
        tester,
        ValueListenableBuilder(
          valueListenable: accent,
          builder: (context, color, _) => CollectionTable<_Line>(
            rows: _lines,
            rowKey: (l) => l.id,
            shrinkWrap: true,
            rowAccent: (_) => color,
            columns: [
              TableColumn(
                label: 'Name',
                cell: (l) => Text(l.name),
                editBuilder: (l, session) => _Probe(onInit: () => editors++),
              ),
            ],
          ),
        ),
      );
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.f2);
      expect(find.byType(_Probe), findsOneWidget);
      expect(editors, 1);

      accent.value = _accent;
      await tester.pump();
      expect(_boxes(tester, _accent), isNotEmpty);
      accent.value = null;
      await tester.pump();
      expect(_boxes(tester, _accent), isEmpty);
      expect(find.byType(_Probe), findsOneWidget);
      expect(editors, 1, reason: 'the same editor throughout');
    });

    testWidgets('it lies on the selection column, clear of the checkbox', (
      tester,
    ) async {
      _tester = tester;
      await _pump(tester, const _Harness(accents: true, selectable: true));
      final strip = _boxes(tester, _accent).first;
      expect(strip.left, _tableRect.left);
      final check = tester.getRect(find.byType(Check).at(1));
      expect(check.left, greaterThan(strip.right));
    });
  });

  group('the row fill', () {
    testWidgets('is the row\'s background; selection shows over it, and '
        'hover washes over it', (tester) async {
      await _pump(tester, const _Harness(fills: true, selectable: true));
      final surface = tester
          .element(find.byType(CollectionTable<_Line>))
          .colors;
      expect(_decoration(tester, 1).color, _fill);
      expect(_decoration(tester, 2).color, surface.surface);

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: tester.getCenter(find.text('Alder')));
      addTearDown(mouse.removePointer);
      await tester.pump();
      expect(
        _boxes(tester, surface.tableRowHover),
        isNotEmpty,
        reason: 'hover shows on a filled row',
      );

      await tester.tap(find.byType(Check).at(1));
      await tester.pump();
      expect(_decoration(tester, 1).color, surface.tableRowSelected);
    });
  });

  group('a row\'s detail', () {
    testWidgets('a control in the row opens it under the row, across the '
        'table, as tall as its content', (tester) async {
      _tester = tester;
      final opened = <String>[];
      await _pump(tester, _Harness(onRowTap: (l) => opened.add(l.name)));
      expect(_tableRect.height, _header + 3 * _row);

      await tester.tap(find.byKey(const ValueKey('toggle 0')));
      await tester.pump();
      expect(opened, isEmpty, reason: 'the control, not the row, took it');
      final detail = tester.getRect(find.byKey(const ValueKey('detail 0')));
      expect(detail.top, _tableRect.top + _header + _row);
      expect(detail.left, _tableRect.left);
      expect(detail.width, _tableRect.width);
      expect(_tableRect.height, _header + 3 * _row + detail.height);
      expect(
        _rect(tester, 'Birch').top,
        greaterThan(detail.bottom),
        reason: 'the next row comes after it',
      );

      await tester.tap(find.byKey(const ValueKey('toggle 0')));
      await tester.pump();
      expect(find.byKey(const ValueKey('detail 0')), findsNothing);
      expect(_tableRect.height, _header + 3 * _row);
    });

    testWidgets('its builder gets the columns as laid out, and span sets a '
        'widget under them', (tester) async {
      await _pump(tester, const _Harness(open: {0}));
      final columns = _state(tester).geometry[0]!;
      expect(columns.keys, ['toggle', 'name', 'note']);
      expect(columns.startOf('toggle'), 0);
      expect(columns.startOf('name'), 120);
      expect(columns.widthOf('name'), 200);
      expect(columns.startOf('note'), 320);
      expect(columns.widthOf('note'), 480, reason: 'flex, to the end');
      expect(columns.endOf('note'), 800);
      expect(columns.width, 800);
      expect(columns.cellPadding, _padX);

      // Under its column's header, inset as a cell is.
      final under = _rect(tester, 'Detail Alder');
      expect(under.left, _rect(tester, 'Note').left);
      expect(under.width, 480 - 2 * _padX);
      final act = tester.getRect(find.text('Act Alder'));
      expect(act.left, greaterThanOrEqualTo(_rect(tester, 'Name').left));
    });

    testWidgets('beside a selection column, which keeps a cell of its own '
        'with the edge on it', (tester) async {
      _tester = tester;
      await _pump(
        tester,
        const _Harness(open: {0}, selectable: true, accents: true),
      );
      final columns = _state(tester).geometry[0]!;
      expect(columns.startOf('toggle'), 0, reason: 'the detail starts there');
      expect(columns.startOf('name'), 120);
      final detail = tester.getRect(find.byKey(const ValueKey('detail 0')));
      final checks = tester.getRect(find.byType(Check).first);
      expect(detail.left, greaterThan(checks.right));
      expect(detail.right, _tableRect.right);
      expect(_rect(tester, 'Detail Alder').left, _rect(tester, 'Note').left);
      expect(
        _boxes(tester, _accent),
        contains(Rect.fromLTWH(_tableRect.left, detail.top, 3, detail.height)),
        reason: "the row's edge runs on beside the detail",
      );
    });

    testWidgets('it scrolls sideways with the columns', (tester) async {
      await _pump(tester, const _Harness(open: {0}), width: 500);
      final columns = _state(tester).geometry[0]!;
      expect(columns.widthOf('note'), 300, reason: 'held at its minimum');
      expect(columns.width, 620);
      expect(_rect(tester, 'Detail Alder').left, _rect(tester, 'Note').left);

      final before = _rect(tester, 'Note').left;
      await tester.drag(find.text('Note 1'), const Offset(-100, 0));
      await tester.pumpAndSettle();
      expect(_rect(tester, 'Note').left, lessThan(before));
      expect(_rect(tester, 'Detail Alder').left, _rect(tester, 'Note').left);
      expect(_rect(tester, 'Note 0').left, _rect(tester, 'Note').left);
    });

    testWidgets('right to left, its columns start from the right', (
      tester,
    ) async {
      await _pump(
        tester,
        const _Harness(open: {0}),
        direction: TextDirection.rtl,
      );
      final under = _rect(tester, 'Detail Alder');
      expect(under.right, 800 - 320 - _padX);
      expect(under.right, _rect(tester, 'Note').right);
    });

    testWidgets('taps inside it reach its content, and not the row', (
      tester,
    ) async {
      final opened = <String>[];
      await _pump(
        tester,
        _Harness(open: const {0}, onRowTap: (l) => opened.add(l.name)),
      );
      await tester.tap(find.text('Act Alder'));
      await tester.pump();
      expect(_state(tester).pressed, ['Alder']);
      await tester.tap(find.text('Detail Alder'));
      await tester.pump();
      expect(opened, isEmpty);
      await tester.tap(find.text('Note 1'));
      await tester.pump();
      expect(opened, ['Birch'], reason: 'the rows still open');
    });

    testWidgets('its row and it read as one: no rule parts them, and it '
        'takes the row\'s background and accent edge', (tester) async {
      _tester = tester;
      await _pump(
        tester,
        const _Harness(open: {0}, accents: true, fills: true),
      );
      final colors = tester.element(find.byType(CollectionTable<_Line>)).colors;
      expect(_decoration(tester, 1).border, isNull);
      expect(_decoration(tester, 2).color, _fill, reason: "the row's");
      expect(_decoration(tester, 2).border, isNotNull);
      expect(_decoration(tester, 3).color, colors.surface);

      final detail = tester.getRect(find.byKey(const ValueKey('detail 0')));
      final strips = _boxes(tester, _accent);
      expect(
        strips,
        contains(Rect.fromLTWH(_tableRect.left, detail.top, 3, detail.height)),
      );
    });

    testWidgets('with a fill of its own, and without the edge', (tester) async {
      await _pump(
        tester,
        const _Harness(
          open: {0},
          accents: true,
          detailFill: _detailFill,
          detailAccent: false,
        ),
      );
      expect(_decoration(tester, 2).color, _detailFill);
      final detail = tester.getRect(find.byKey(const ValueKey('detail 0')));
      expect(
        _boxes(tester, _accent).where((r) => r.top >= detail.top - 0.5),
        hasLength(1),
        reason: "Cedar's alone, below it",
      );
    });

    testWidgets('it keeps its state with its record when a detail opens '
        'above it', (tester) async {
      await _pump(tester, const _Harness(open: {1}));
      await tester.tap(find.text('Count 0'));
      await tester.pump();
      expect(find.text('Count 1'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('toggle 0')));
      await tester.pump();
      expect(
        tester.getTopLeft(find.text('Count 1')).dy,
        greaterThan(tester.getTopLeft(find.text('Birch')).dy),
        reason: "Birch's detail kept its count",
      );
      expect(
        tester.getTopLeft(find.text('Count 0')).dy,
        lessThan(tester.getTopLeft(find.text('Birch')).dy),
      );
    });

    testWidgets('the keyboard stops on it, enters it with Enter, and takes up '
        'its column again past it', (tester) async {
      await _pump(tester, const _Harness(open: {0}));
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.arrowRight);
      bool ringOn(String text) => tester
          .getRect(_ring)
          .inflate(8)
          .contains(tester.getCenter(find.text(text)));
      expect(ringOn('Alder'), isTrue);

      await _key(tester, LogicalKeyboardKey.arrowDown);
      final detail = tester.getRect(find.byKey(const ValueKey('detail 0')));
      expect(tester.getRect(_ring).inflate(8).contains(detail.topLeft), isTrue);
      expect(
        tester.getRect(_ring).inflate(8).contains(detail.bottomRight),
        isTrue,
        reason: 'the ring goes round the whole detail',
      );

      await _key(tester, LogicalKeyboardKey.enter);
      final focused = FocusManager.instance.primaryFocus!.context!;
      expect(
        find.descendant(
          of: find.byWidget(focused.widget),
          matching: find.text('Act Alder'),
        ),
        findsOneWidget,
        reason: 'its first control',
      );
      await _key(tester, LogicalKeyboardKey.escape);
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'CollectionTable');

      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(ringOn('Birch'), isTrue, reason: 'the name column again');
      await _key(tester, LogicalKeyboardKey.arrowUp);
      await _key(tester, LogicalKeyboardKey.arrowUp);
      expect(ringOn('Alder'), isTrue);
    });

    testWidgets('moved down a row by a detail opening above it, it keeps the '
        'keyboard, and takes the ring when the keyboard steps back onto it', (
      tester,
    ) async {
      await _pump(tester, const _Harness(open: {1}));
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.arrowDown);
      await _key(tester, LogicalKeyboardKey.arrowDown);
      Rect detail() => tester.getRect(find.byKey(const ValueKey('detail 1')));
      expect(
        tester.getRect(_ring).inflate(8).contains(detail().center),
        isTrue,
      );

      // Alder's detail opens above it: Birch's moves down a grid row, and
      // the focused cell with it.
      _state(tester).openDetail(0);
      await tester.pump();
      await tester.pump();
      expect(
        tester.getRect(_ring).inflate(8).contains(detail().center),
        isTrue,
      );
      await _key(tester, LogicalKeyboardKey.arrowUp);
      await _key(tester, LogicalKeyboardKey.arrowRight);
      expect(
        tester.getRect(_ring).contains(tester.getCenter(find.text('Birch'))),
        isTrue,
      );

      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(_ring, findsOneWidget);
      expect(
        tester.getRect(_ring).inflate(8).contains(detail().center),
        isTrue,
      );
    });

    testWidgets('closed with the keyboard on it, it leaves the keyboard on its '
        'row, in the column it came from', (tester) async {
      await _pump(tester, const _Harness(open: {0, 1}));
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.arrowRight);
      for (var i = 0; i < 3; i++) {
        await _key(tester, LogicalKeyboardKey.arrowDown);
      }
      expect(
        tester
            .getRect(_ring)
            .inflate(8)
            .contains(tester.getCenter(find.byKey(const ValueKey('detail 1')))),
        isTrue,
      );
      _state(tester).closeDetail(1);
      await tester.pump();
      await tester.pump();
      expect(
        tester.getRect(_ring).contains(tester.getCenter(find.text('Birch'))),
        isTrue,
      );
    });

    testWidgets('scrolled out of a table shorter than its rows, it keeps its '
        'height, and the rows under it their place', (tester) async {
      final vertical = find.byWidgetPredicate(
        (w) => w is Scrollable && w.axis == Axis.vertical,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(defaultTokens),
          home: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              height: 400,
              child: CollectionTable<int>(
                rows: [for (var i = 0; i < 60; i++) i],
                rowKey: (i) => i,
                shrinkWrap: true,
                rowDetail: (i) => i != 2
                    ? null
                    : TableRowDetail(
                        builder: (_, _) =>
                            const SizedBox(height: 200, child: Text('Detail')),
                      ),
                columns: [
                  TableColumn(label: 'Row', cell: (i) => Text('Row $i')),
                ],
              ),
            ),
          ),
        ),
      );
      final position = tester.state<ScrollableState>(vertical).position;
      final extent = position.maxScrollExtent;
      double topOf(int row) =>
          tester.getTopLeft(find.text('Row $row')).dy + position.pixels;
      final tenth = topOf(3) + 7 * _row;
      for (var at = 0.0; at <= 800; at += 40) {
        position.jumpTo(at);
        await tester.pump();
      }
      expect(find.text('Detail', skipOffstage: false), findsNothing);
      expect(topOf(14), tenth + 4 * _row);
      expect(position.maxScrollExtent, extent);
      for (var at = 760.0; at >= 200; at -= 40) {
        position.jumpTo(at);
        await tester.pump();
        expect(topOf(10), tenth);
      }
    });

    testWidgets('Tab and Shift+Tab go through its controls, and out of the '
        'table past the last or the first', (tester) async {
      await _pump(tester, const _Harness(open: {0}));
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.arrowDown);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(_focused(tester), 'Act Alder');
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_focused(tester), 'Count 0');
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_focused(tester), 'After', reason: 'past the last');

      await _shiftTab(tester);
      expect(FocusManager.instance.primaryFocus?.debugLabel, 'CollectionTable');
      await _key(tester, LogicalKeyboardKey.enter);
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_focused(tester), 'Count 0');
      await _shiftTab(tester);
      expect(_focused(tester), 'Act Alder');
      await _shiftTab(tester);
      expect(_focused(tester), 'Before', reason: 'past the first');
    });

    testWidgets('the keyboard takes up the column a tap chose before the '
        'detail', (tester) async {
      await _pump(tester, const _Harness(open: {0}));
      await tester.tap(find.text('Alder'));
      await tester.pump();
      await tester.tap(find.text('Detail Alder'));
      await tester.pump();
      await _key(tester, LogicalKeyboardKey.arrowDown);
      expect(
        tester
            .getRect(_ring)
            .inflate(8)
            .contains(tester.getCenter(find.text('Birch'))),
        isTrue,
        reason: 'the name column',
      );
    });

    testWidgets('it takes its content\'s new height, and the rows under it '
        'move', (tester) async {
      _tester = tester;
      final height = ValueNotifier(20.0);
      addTearDown(height.dispose);
      await _pump(
        tester,
        CollectionTable<_Line>(
          rows: _lines,
          rowKey: (l) => l.id,
          shrinkWrap: true,
          rowDetail: (l) => l.id != 0
              ? null
              : TableRowDetail(
                  builder: (context, columns) => ValueListenableBuilder(
                    valueListenable: height,
                    builder: (context, value, _) =>
                        SizedBox(height: value, width: 10),
                  ),
                ),
          columns: [TableColumn(label: 'Name', cell: (l) => Text(l.name))],
        ),
      );
      expect(_tableRect.height, _header + 3 * _row + 20);
      final birch = _rect(tester, 'Birch').top;

      height.value = 80;
      await tester.pump();
      await tester.pump();
      expect(_tableRect.height, _header + 3 * _row + 80);
      expect(_rect(tester, 'Birch').top, birch + 60);
    });

    testWidgets('beside rows that fit their content', (tester) async {
      _tester = tester;
      await _pump(
        tester,
        CollectionTable<_Line>(
          rows: _lines,
          rowKey: (l) => l.id,
          shrinkWrap: true,
          rowsFitContent: true,
          rowDetail: (l) => l.id != 0
              ? null
              : TableRowDetail(
                  builder: (context, columns) =>
                      const SizedBox(key: ValueKey('under'), height: 30),
                ),
          columns: [
            TableColumn(
              label: 'Name',
              cell: (l) => l.id == 0
                  ? const SizedBox(key: ValueKey('tall'), height: 80)
                  : Text(l.name),
            ),
          ],
        ),
      );
      final padY = tester
          .element(find.byType(CollectionTable<_Line>))
          .tableMetrics
          .cellPaddingY;
      final tall = 80 + 2 * padY;
      expect(_tableRect.height, _header + tall + 30 + 2 * _row);
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('under'))).dy,
        _tableRect.top + _header + tall,
      );
      expect(
        _rect(tester, 'Birch').center.dy,
        _tableRect.top + _header + tall + 30 + _row / 2,
      );
    });

    testWidgets('scrolled sideways past its first column, it keeps its '
        'state, and the table builds only the columns in sight', (
      tester,
    ) async {
      var far = 0;
      await _pump(
        tester,
        CollectionTable<_Line>(
          rows: _lines,
          rowKey: (l) => l.id,
          shrinkWrap: true,
          rowDetail: (l) => l.id != 0
              ? null
              : TableRowDetail(
                  builder: (context, columns) =>
                      columns.span('A', child: _Counter(id: l.id)),
                ),
          columns: [
            TableColumn(label: 'A', fixed: 400, cell: (l) => Text(l.name)),
            TableColumn(label: 'B', fixed: 600, cell: (l) => Text('B ${l.id}')),
            TableColumn(
              label: 'C',
              fixed: 400,
              cell: (l) {
                far++;
                return Text('C ${l.id}');
              },
            ),
          ],
        ),
        width: 500,
      );
      // 500 past either edge lies beyond the cache, whether a fixed 250 or,
      // from Flutter 3.52, 0.8 of the table's width.
      expect(far, 0, reason: 'C starts 500 past the edge, beyond the cache');
      await tester.tap(find.text('Count 0'));
      await tester.pump();
      expect(find.text('Count 1'), findsOneWidget);

      await tester.drag(find.text('B 1'), const Offset(-900, 0));
      await tester.pumpAndSettle();
      expect(
        _rect(tester, 'C 1').left,
        1000 - 900 + _padX,
        reason: 'at the end',
      );
      expect(
        find.text('Birch', skipOffstage: false),
        findsNothing,
        reason: 'A ends 500 past the edge, beyond the cache',
      );
      expect(find.text('Count 1', skipOffstage: false), findsOneWidget);
      await tester.drag(find.text('C 1'), const Offset(900, 0));
      await tester.pumpAndSettle();
      expect(find.text('Count 1'), findsOneWidget);
    });

    testWidgets('a table with details needs a rowKey', (tester) async {
      await _pump(
        tester,
        CollectionTable<_Line>(
          rows: _lines,
          shrinkWrap: true,
          rowDetail: (_) => null,
          columns: [TableColumn(label: 'Name', cell: (l) => Text(l.name))],
        ),
      );
      expect(tester.takeException(), isAssertionError);
    });

    testWidgets('a table with details pins no column', (tester) async {
      await _pump(
        tester,
        CollectionTable<_Line>(
          rows: _lines,
          rowKey: (l) => l.id,
          shrinkWrap: true,
          rowDetail: (_) => null,
          columns: [
            TableColumn(label: 'Name', pinned: true, cell: (l) => Text(l.name)),
          ],
        ),
      );
      expect(tester.takeException(), isAssertionError);
    });

    test('only a shrink-wrapped table opens details', () {
      expect(
        () => CollectionTable<_Line>(
          rows: const [],
          columns: const [],
          rowDetail: (_) => null,
        ),
        throwsAssertionError,
      );
    });
  });
}
