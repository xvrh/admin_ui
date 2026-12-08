// Times a shrink-wrapped CollectionTable whose rows fit their content,
// grouped by day — 400 rows of 7 text columns — beside the same table filling
// a window-tall box, which builds only the rows in view and keeps them to one
// line, beside the same table as a sliver of the page, which builds only the
// rows in view and fits them to their content, and beside the same rows drawn
// as a Column of Rows. Run it in profile mode, from packages/admin_ui/example:
//
//   fvm flutter run --profile -d macos -t benchmark/table_fit_benchmark.dart
//
// It prints the UI thread's time for each frame (build, layout, paint and
// compositing), median and minimum over the runs, then quits:
//
// - first build: the frame that first shows the rows;
// - rebuild, same rows: a refresh that brings the same rows as new objects;
// - rebuild, rows shifted: a refresh with a row more at the top, so every
//   row moves down one and the groups' rows move with them;
// - scroll a page: a jump down by the height of the window, or of the box;
// - jump to the end: a jump to the end of the page, or of the box;
// - teardown: the frame that takes the rows away.
//
// --dart-define=LOOP=first or LOOP=shifted repeats one of them until killed,
// for a CPU profile in DevTools.
//
// --dart-define=DRAG=true instead drags the page's scrollbar thumb, over the
// sliver table, to the end and back, slowly and then fast, and prints where
// the thumb, the pointer and the rows were on each frame.

import 'dart:async';
import 'dart:io';

import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

const _rows = int.fromEnvironment('ROWS', defaultValue: 400);
const _runs = int.fromEnvironment('RUNS', defaultValue: 25);
const _loop = String.fromEnvironment('LOOP');
const _drag = bool.fromEnvironment('DRAG');

class _Entry {
  final int id;
  final String day;
  final String time;
  final String by;
  final String type;
  final String entry;
  final String value;
  final String note;
  final String status;

  const _Entry({
    required this.id,
    required this.day,
    required this.time,
    required this.by,
    required this.type,
    required this.entry,
    required this.value,
    required this.note,
    required this.status,
  });
}

const _notes = [
  '',
  'Slept badly, woke twice in the night.',
  'Pain eased after the afternoon dose, back again by the evening and kept '
      'them awake until late. Asked for a call tomorrow morning.',
  'Short walk to the shop.',
  '',
];

/// [count] rows, ten a day; [shift] puts that many rows more at the top.
List<_Entry> _entries(int count, {int shift = 0}) => [
  for (var i = 0; i < count; i++)
    _Entry(
      id: i + shift,
      day: 'Day ${(i + shift) ~/ 10}',
      time:
          '${(8 + i % 12).toString().padLeft(2, '0')}:'
          '${(i * 7 % 60).toString().padLeft(2, '0')}',
      by: i.isEven ? 'Alex Morgan' : 'Sam Lee',
      type: const ['Symptom', 'Vital', 'Journal', 'Check-in'][i % 4],
      entry: const ['Pain', 'Heart rate', 'Feeling low', 'Breathless'][i % 4],
      value: '${i % 10} / 10',
      note: _notes[i % _notes.length],
      status: const ['New', 'Reviewed'][i % 2],
    ),
];

const _widths = [80.0, 150.0, 120.0, 180.0, 140.0, null, 110.0];

final _columns = <TableColumn<_Entry>>[
  TableColumn(
    id: 'time',
    label: 'Time',
    fixed: _widths[0],
    cellBuilder: (context, e) => Text(e.time, style: tableMutedStyle(context)),
  ),
  TableColumn(
    id: 'by',
    label: 'Logged by',
    fixed: _widths[1],
    cell: (e) => Text(e.by),
  ),
  TableColumn(
    id: 'type',
    label: 'Type',
    fixed: _widths[2],
    cell: (e) => Text(e.type),
  ),
  TableColumn(
    id: 'entry',
    label: 'Entry',
    fixed: _widths[3],
    cell: (e) => Text(e.entry),
  ),
  TableColumn(
    id: 'value',
    label: 'Severity / value',
    fixed: _widths[4],
    cell: (e) => Text(e.value),
  ),
  TableColumn(
    id: 'note',
    label: 'Note',
    minWidth: 260,
    cell: (e) => Text(e.note),
  ),
  TableColumn(
    id: 'status',
    label: 'Status',
    fixed: _widths[6],
    cell: (e) => Text(e.status),
  ),
];

enum _Show { nothing, table, filling, column, sliver }

/// What the page shows; [tick] rebuilds it with new row objects.
final _state = ValueNotifier((show: _Show.nothing, shift: 0, tick: 0));

final _page = ScrollController();

/// The vertical scroll of the table that fills its box.
ScrollPosition? _fillingScroll;

void _set(_Show show, {int shift = 0}) =>
    _state.value = (show: show, shift: shift, tick: _state.value.tick + 1);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const _App());
  unawaited(_run());
}

class _App extends StatelessWidget {
  const _App();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(defaultTokens),
      home: Scaffold(
        body: ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
          // Always shown, so the drag finds its thumb.
          child: Scrollbar(
            controller: _page,
            thumbVisibility: true,
            child: CustomScrollView(
              controller: _page,
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.all(24),
                  sliver: ValueListenableBuilder(
                    valueListenable: _state,
                    builder: (context, state, _) {
                      final rows = _entries(_rows, shift: state.shift);
                      if (state.show == _Show.sliver) {
                        return SliverCollectionTable<_Entry>(
                          rows: rows,
                          columns: _columns,
                          rowKey: (e) => e.id,
                          rowsFitContent: true,
                          rowHeight: 36,
                          headerHeight: 36,
                          groupOf: (e) => e.day,
                        );
                      }
                      return SliverToBoxAdapter(
                        child: switch (state.show) {
                          _Show.nothing ||
                          _Show.sliver => const SizedBox(height: 10),
                          _Show.table => CollectionTable<_Entry>(
                            rows: rows,
                            columns: _columns,
                            rowKey: (e) => e.id,
                            shrinkWrap: true,
                            rowsFitContent: true,
                            rowHeight: 36,
                            headerHeight: 36,
                            groupOf: (e) => e.day,
                          ),
                          _Show.filling => SizedBox(
                            height: MediaQuery.sizeOf(context).height - 48,
                            child:
                                NotificationListener<ScrollMetricsNotification>(
                                  onNotification: (n) {
                                    if (n.metrics.axis == Axis.vertical) {
                                      _fillingScroll = Scrollable.of(
                                        n.context,
                                        axis: Axis.vertical,
                                      ).position;
                                    }
                                    return false;
                                  },
                                  child: CollectionTable<_Entry>(
                                    rows: rows,
                                    columns: _columns,
                                    rowKey: (e) => e.id,
                                    rowHeight: 36,
                                    headerHeight: 36,
                                    groupOf: (e) => e.day,
                                  ),
                                ),
                          ),
                          _Show.column => _Column(rows),
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The same rows as a Column of Rows: no hover, focus, semantics or
/// columns to resize, so a floor for the table rather than a rival.
class _Column extends StatelessWidget {
  final List<_Entry> rows;

  const _Column(this.rows);

  @override
  Widget build(BuildContext context) {
    final rule = BorderSide(color: context.colors.border);
    Widget line(List<Widget> cells) => DecoratedBox(
      decoration: BoxDecoration(border: Border(bottom: rule)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, cell) in cells.indexed)
              if (_widths[i] case final width?)
                SizedBox(
                  width: width,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: cell,
                  ),
                )
              else
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: cell,
                  ),
                ),
          ],
        ),
      ),
    );
    String? day;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        line([for (final c in _columns) Text(c.label)]),
        for (final e in rows) ...[
          if (e.day != day)
            Padding(padding: const EdgeInsets.all(8), child: Text(day = e.day)),
          line([
            for (final c in _columns)
              c.cellBuilder == null
                  ? c.cell!(e)
                  : Builder(builder: (context) => c.cellBuilder!(context, e)),
          ]),
        ],
      ],
    );
  }
}

/// The UI thread's time for the frame [change] asks for, in milliseconds.
Future<double> _frame(void Function() change) {
  final done = Completer<double>();
  final clock = Stopwatch();
  SchedulerBinding.instance.scheduleFrameCallback((_) => clock.start());
  change();
  SchedulerBinding.instance
    ..addPostFrameCallback((_) {
      clock.stop();
      done.complete(clock.elapsedMicroseconds / 1000);
    })
    ..scheduleFrame();
  return done.future;
}

Future<void> _idle() => Future<void>.delayed(const Duration(milliseconds: 150));

ScrollPosition _scrolling(_Show show) =>
    show == _Show.filling ? _fillingScroll! : _page.position;

void _scrollAPage(_Show show) {
  final position = _scrolling(show);
  position.jumpTo(position.pixels + position.viewportDimension);
}

void _jumpToTheEnd(_Show show) {
  final position = _scrolling(show);
  position.jumpTo(position.maxScrollExtent);
}

Future<void> _run() async {
  await _idle();
  if (_drag) return _dragTheThumb();
  if (_loop.isNotEmpty) {
    for (var i = 0; ; i++) {
      if (_loop == 'first') {
        await _frame(() => _set(_Show.nothing));
        await _frame(() => _set(_Show.table));
      } else {
        await _frame(() => _set(_Show.table, shift: i % 2));
      }
    }
  }
  final results = <String, List<double>>{};
  Future<void> measure(String name, void Function() change) async {
    (results[name] ??= []).add(await _frame(change));
    await _idle();
  }

  // The table and the column take turns, so a busy machine slows both alike.
  for (var run = 0; run < _runs; run++) {
    for (final show in [
      _Show.table,
      _Show.filling,
      _Show.sliver,
      _Show.column,
    ]) {
      final name = show.name;
      await measure('$name first build', () => _set(show));
      await measure('$name rebuild, same rows', () => _set(show));
      await measure('$name rebuild, rows shifted', () => _set(show, shift: 1));
      await measure('$name scroll a page', () => _scrollAPage(show));
      await measure('$name jump to the end', () => _jumpToTheEnd(show));
      await measure('$name teardown', () => _set(_Show.nothing));
    }
  }
  stdout.writeln(
    '$_rows rows, $_runs runs: UI thread ms per frame (median, minimum)',
  );
  for (final MapEntry(:key, :value) in results.entries) {
    final sorted = [...value]..sort();
    stdout.writeln(
      '  $key: ${sorted[sorted.length ~/ 2].toStringAsFixed(1)}, '
      '${sorted.first.toStringAsFixed(1)}',
    );
  }
  exit(0);
}

/// The sliver table's rows on screen, by id, with their top edge in the
/// viewport; read from the keys the sliver gives its rows.
Map<int, double> _rowsOnScreen() {
  final viewport =
      _page.position.context.notificationContext!.findRenderObject()!
          as RenderBox;
  final found = <int, double>{};
  void visit(Element element) {
    if (element.widget.key case ValueKey<Object?>(
      value: ('row', final int id),
    )) {
      final box = element.findRenderObject();
      if (box is RenderBox && box.attached && box.hasSize) {
        final top = box.localToGlobal(Offset.zero, ancestor: viewport).dy;
        if (top + box.size.height > 0 && top < viewport.size.height) {
          found[id] = top;
        }
      }
      return;
    }
    element.visitChildren(visit);
  }

  WidgetsBinding.instance.rootElement!.visitChildren(visit);
  return found;
}

/// Drags the page's scrollbar thumb over the sliver table to the end and
/// back, [step] pixels a frame, and prints a line a frame: the pointer, the
/// thumb's top worked out from the metrics as the scrollbar paints it, the
/// scroll offset and its estimated end, and how far the rows on screen moved
/// against how far the pointer asked them to.
Future<void> _dragTheThumb() async {
  _set(_Show.sliver);
  await _idle();
  await _idle();
  final viewport =
      _page.position.context.notificationContext!.findRenderObject()!
          as RenderBox;
  final origin = viewport.localToGlobal(Offset.zero);
  final track = viewport.size.height;
  final x = origin.dx + viewport.size.width - 6;
  const minThumb = 48.0;
  double thumbExtent() {
    final p = _page.position;
    final fraction =
        p.viewportDimension / (p.maxScrollExtent + p.viewportDimension);
    return (track * fraction).clamp(minThumb, track);
  }

  double thumbTop() {
    final p = _page.position;
    return (track - thumbExtent()) * (p.pixels / p.maxScrollExtent);
  }

  var pointer = 0;
  Future<void> send(PointerEvent event) async {
    GestureBinding.instance.handlePointerEvent(event);
    await _frame(() {});
  }

  Future<void> drag(String name, double step) async {
    final start = _page.position.maxScrollExtent;
    var y = thumbTop() + 20;
    final grip = y - thumbTop();
    pointer++;
    await send(PointerHoverEvent(position: Offset(x, origin.dy + y)));
    await send(
      PointerDownEvent(
        pointer: pointer,
        position: Offset(x, origin.dy + y),
        buttons: kPrimaryMouseButton,
      ),
    );
    await _idle();
    var frames = 0;
    var backwards = 0;
    var worstDrift = 0.0;
    var worstJump = 0.0;
    var minEnd = start;
    var maxEnd = start;
    // The rows' pace against the pointer's, frame by frame, on the way down.
    final paces = <double>[];
    for (final direction in [1, -1]) {
      while (true) {
        final before = _rowsOnScreen();
        final pixels = _page.position.pixels;
        final perPixel =
            _page.position.maxScrollExtent / (track - thumbExtent());
        final next = (y + direction * step).clamp(
          grip,
          track - thumbExtent() + grip,
        );
        final moved = next - y;
        if (moved == 0) break;
        y = next;
        await send(
          PointerMoveEvent(
            pointer: pointer,
            position: Offset(x, origin.dy + y),
            delta: Offset(0, moved),
            buttons: kPrimaryMouseButton,
          ),
        );
        frames++;
        final after = _rowsOnScreen();
        final shared = before.keys.where(after.containsKey);
        final asked = moved * perPixel;
        // How far the rows moved up the screen, when a row stayed on it.
        final seen = shared.isEmpty
            ? null
            : before[shared.first]! - after[shared.first]!;
        if (seen != null) {
          if (direction > 0 && asked.abs() > 1) paces.add(seen / asked);
          if (seen * direction < -0.5) backwards++;
          worstJump = [
            worstJump,
            (seen - asked).abs(),
          ].reduce((a, b) => a > b ? a : b);
        }
        final drift = (y - thumbTop()) - grip;
        if (drift.abs() > worstDrift.abs()) worstDrift = drift;
        final end = _page.position.maxScrollExtent;
        if (end < minEnd) minEnd = end;
        if (end > maxEnd) maxEnd = end;
        stdout.writeln(
          'DRAG $name ${direction > 0 ? 'down' : 'up'} '
          'pointer ${y.toStringAsFixed(1)} '
          'thumb ${thumbTop().toStringAsFixed(1)} '
          'pixels ${pixels.toStringAsFixed(0)}->'
          '${_page.position.pixels.toStringAsFixed(0)} '
          'end ${end.toStringAsFixed(0)} '
          'asked ${asked.toStringAsFixed(0)} '
          'seen ${seen?.toStringAsFixed(0) ?? '-'}',
        );
      }
    }
    final held = thumbTop();
    await send(
      PointerUpEvent(pointer: pointer, position: Offset(x, origin.dy + y)),
    );
    await _idle();
    paces.sort();
    String pace(double at) => paces.isEmpty
        ? '-'
        : paces[((paces.length - 1) * at).round()].toStringAsFixed(2);
    stdout.writeln(
      'DRAG $name pace of the rows against the pointer, down: '
      'min ${pace(0)}, 5% ${pace(0.05)}, median ${pace(0.5)}, '
      '95% ${pace(0.95)}, max ${pace(1)}; '
      'the thumb moved ${(thumbTop() - held).toStringAsFixed(1)} px '
      'as the pointer let go',
    );
    stdout.writeln(
      'DRAG $name summary: $frames frames, end of the page '
      '${start.toStringAsFixed(0)} at the start, '
      '${minEnd.toStringAsFixed(0)}..${maxEnd.toStringAsFixed(0)} on the way, '
      '${_page.position.maxScrollExtent.toStringAsFixed(0)} after; '
      'the thumb drifted from under the pointer by at most '
      '${worstDrift.toStringAsFixed(1)} px; rows moved against the drag on '
      '$backwards frames; the largest miss of where the pointer asked the rows '
      'to be: ${worstJump.toStringAsFixed(0)} px',
    );
  }

  await drag('slow', 2);
  _set(_Show.nothing);
  await _idle();
  _set(_Show.sliver);
  await _idle();
  _page.jumpTo(0);
  await _idle();
  await drag('fast', 30);
  exit(0);
}
