import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// What the boxes and the keys of a list do to the rows ticked in it.
///
/// A press on one row turns it on or off. With Shift, it turns every row from
/// the last one turned to the pressed one, the way that one went: on after a
/// row was ticked, off after one was cleared. Shift again on another row moves
/// the end of the run, and the rows it no longer reaches go back to what they
/// were. Once anything else changes the ticks, a bulk action done or a filter
/// set, there is no run to go on with: Shift turns one row, which the next
/// one starts from.
@internal
class RowTicks<T>({
  /// The rows on show, in their order.
  required final List<T> Function() _rows,

  /// The rows ticked, some of them perhaps on another page.
  required final Set<T> Function() _ticked,
  required final Object? Function(T row) _keyOf,
  required final ValueChanged<Set<T>> _onChanged,
}) {
  _Run? _run;

  Set<Object?> get _keys => {for (final row in _ticked()) _keyOf(row)};

  /// To be called as the list is given other rows or other ticks.
  void sync() {
    if (_run case final run? when !setEquals(run.ticked, _keys)) _run = null;
  }

  /// The run, as long as the row it began with is on show: a sort or another
  /// page may have taken it away.
  _Run? get _running {
    final run = _run;
    return run != null && _rows().any((row) => _keyOf(row) == run.from)
        ? run
        : null;
  }

  /// A click on [row]'s box, or Space on it.
  void press(T row) {
    if (HardwareKeyboard.instance.isShiftPressed) {
      if (_running case final run?) return _reach(run, row);
    }
    final key = _keyOf(row);
    final keys = _keys;
    _reach(_run = _Run(from: key, on: !keys.contains(key), before: keys), row);
  }

  /// Shift with an arrow, which goes from [row] to [next]: on with the run
  /// that ends on [row], or a new one that ticks both.
  void step(T row, T next) {
    final key = _keyOf(row);
    var run = _running;
    if (run == null || run.to != key) {
      run = _run = _Run(from: key, on: true, before: _keys);
    }
    _reach(run, next);
  }

  /// Ticks every row on show, or clears them, and leaves the other pages'.
  void setAll(bool on) {
    _run = null;
    final rows = _rows();
    final shown = {for (final row in rows) _keyOf(row)};
    _onChanged({
      for (final row in _ticked())
        if (!shown.contains(_keyOf(row))) row,
      if (on) ...rows,
    });
  }

  /// Clears every tick, those of the other pages too.
  void clear() {
    _run = null;
    _onChanged({});
  }

  void _reach(_Run run, T end) {
    final rows = _rows();
    final to = _keyOf(end);
    final keys = [for (final row in rows) _keyOf(row)];
    final (a, b) = (keys.indexOf(run.from), keys.indexOf(to));
    final reached = a <= b ? keys.sublist(a, b + 1) : keys.sublist(b, a + 1);
    final ticked = {...run.before};
    run.on ? ticked.addAll(reached) : ticked.removeAll(reached);
    run
      ..to = to
      ..ticked = ticked;
    // The rows stay the copies the list was given, and those it ticks anew
    // are the ones on show.
    final kept = {
      for (final row in _ticked())
        if (ticked.contains(_keyOf(row))) _keyOf(row): row,
    };
    _onChanged({
      ...kept.values,
      for (final (i, row) in rows.indexed)
        if (ticked.contains(keys[i]) && !kept.containsKey(keys[i])) row,
    });
  }
}

/// The rows turned together, by their keys, from the one turned by itself.
class _Run({
  required final Object? from,

  /// Whether the run ticks its rows or clears them.
  required final bool on,

  /// What was ticked before the run began.
  required final Set<Object?> before,
}) {
  /// The row it reaches.
  Object? to;

  /// What is ticked with it.
  Set<Object?> ticked = const {};
}
