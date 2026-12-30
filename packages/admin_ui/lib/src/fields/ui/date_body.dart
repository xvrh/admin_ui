import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:material_ui/material_ui.dart';

import '../../common/pointer.dart';
import '../../common/ui/calendar.dart';
import '../../common/ui/clear_button.dart';
import '../../common/ui/enter_keeps_focus.dart';
import '../../common/ui/field_chrome.dart';
import '../../common/ui/input_decoration.dart';
import '../../common/ui/labeled_field.dart';
import '../../common/ui/popover.dart';
import '../../common/ui/popover_menu.dart';
import '../../common/ui/tip.dart';
import '../../l10n/admin_ui_localizations.dart';
import '../../l10n/bidi.dart';
import '../../l10n/date_locale.dart';
import '../../l10n/formats.dart';
import '../../theme/field_style.dart';
import '../../theme/spacing.dart';
import '../../theme/theme.dart';
import '../../theme/tokens.dart';
import 'date_reader.dart';
import 'field_primitives.dart';
import 'masked_body.dart';

/// What the control captures.
enum DateGranularity {
  /// A calendar day.
  date,

  /// A day and a time of day.
  dateTime,

  /// A time of day only — no calendar.
  time,
}

/// How the field is edited.
/// - [segmented]: the classic read-only trigger → popover with per-part cells.
/// - [masked]: the same trigger → popover, but a single masked field inside.
/// - [inline]: no trigger — an always-editable masked field with a calendar
///   button beside it (faster for keyboard/paste; no compact read-only display).
enum DateEditorStyle { segmented, masked, inline }

/// The bare date/time control — no label or capability chrome — so the same
/// body sits inside a [FieldShell] (a real `DateTime`) or one lane of a
/// translatable field.
///
/// A clean display of the value, written as its locale writes a date and a
/// time of day: "Jun 18, 2026 2:30 PM" in en_US, "18 Jun 2026 14:30" in en_GB.
/// Pressing it opens a popover holding a strict segmented editor — numeric
/// `DD / MM / YYYY` (and `HH : MM`, on a 24-hour clock in every locale), each
/// cell bounded to its range so only valid parts can be entered, and blank
/// until a value is set — above the calendar. Opened from the keyboard, focus
/// lands on the calendar's day; a time-only editor takes it on its first cell.
///
/// **Typing.** A date is typed straight through, `6/18/2026` or `06182026`:
/// a cell that is full, or that no further digit fits, hands the keyboard to
/// the next, and so does a separator. A year of two digits is the near one,
/// 2026 for 26.
///
/// **Pasting.** A paste into any cell, or into the field of another [editor],
/// is read whole: in the locale's order with or without leading zeros, in
/// ISO's, or with the month spelled out in the locale's language or English.
/// A [DateGranularity.date] field takes the day of a date and time; a
/// [DateGranularity.dateTime] one keeps its time when a day alone is pasted,
/// and takes a time written with a zone (`2026-06-18T14:30:00Z`) to the
/// user's clock, or to UTC's when [value] is in UTC. Text that says no date
/// for certain (30 February, a day without its year, `06/08/2026` in a
/// locale that writes the year first) changes nothing, and the editor says
/// what it takes.
///
/// **Bounds.** A date outside [min] and [max] is not reported, nor moved to
/// the nearest day: it stays as typed, with a message that says which days
/// the field takes, until it is corrected, a day is picked or the popover
/// closes. A day picked then keeps the time typed with it. The day [value] was
/// on as the keyboard came to the editor is taken all the same, also once
/// another was typed or the field was emptied: the time of an old record can be
/// corrected.
///
/// The segmented editor reports a date as each of its parts goes in, so one
/// that ends outside can pass by others that do not: 07/2 on the way to 07/25.
/// It then reports the value there was before that date, null for none. One
/// typed before stays once the keyboard has been to its last part or left the
/// cells, once it got Enter, or as one of its parts is typed again. The message
/// waits while parts still to come can bring the date inside: with [min] in
/// June, 01/05 has none until its year is in, or until Enter or the keyboard
/// leaving the cells.
///
/// The other editors report a date once it is whole, and null as soon as their
/// text is emptied: a date outside typed after that leaves the field empty.
///
/// **UTC.** What it reports is on [value]'s clock, a [DateTime.utc] for a
/// value in UTC. Emptied, it keeps the clock of the value it had; one that
/// never had a value reports local dates.
///
/// A null [onChanged] makes it read-only: the value stays at full contrast
/// and focusable, but nothing opens and no chevron or clear shows. A disabled
/// look, and a red outline, come from the enclosing [FieldStateScope].
class const DateBody({
  super.key,
  final DateTime? value,
  final ValueChanged<DateTime?>? onChanged,

  /// Reports a short message while the text of a [DateEditorStyle.inline]
  /// field is no date, or one outside [min] and [max], and null once it is a
  /// date the field takes, for a shell to show under the field; see
  /// [MaskedDateField.onInvalid]. The other editors say it in their popover.
  final ValueChanged<String?>? onInvalid,
  final DateGranularity granularity = DateGranularity.date,

  /// The first and the last day the field takes, both included, whatever
  /// their time of day. Days outside are shown disabled in the calendar and
  /// are not taken when typed or pasted. A time-only field has no use for
  /// them.
  final DateTime? min,
  final DateTime? max,

  /// Offer a clear (×) affordance when a value is set.
  final bool clearable = true,
  final String? hint,

  /// Overrides the locale for the displayed value and the calendar's
  /// month/weekday labels (e.g. `'fr'`, `'ja'`). Null follows the ambient
  /// [Localizations.localeOf]. The displayed time is on the locale's own
  /// clock, 12-hour with its day period where the locale writes one, so an
  /// English app that wants "14:30" passes one that writes it, `'en_GB'`.
  /// The editor cells stay numeric regardless, their hour from 00 to 23, so
  /// strict entry is locale-independent.
  final String? locale,

  /// Which keyboard editor the popover shows above the calendar.
  final DateEditorStyle editor = DateEditorStyle.segmented,

  /// The day the calendar marks as today, and the date an empty value takes
  /// its missing parts from once one is entered; defaults to the current
  /// date. Pass a fixed day where the render must not depend on the clock.
  final DateTime? today,

  /// The time of day an empty value takes once a date is entered or picked
  /// ([DateGranularity.dateTime]), or once only one of hour and minute is
  /// ([DateGranularity.time]).
  final TimeOfDay defaultTime = const TimeOfDay(hour: 0, minute: 0),
}) extends StatefulWidget {
  @override
  State<DateBody> createState() => _DateBodyState();
}

class _DateBodyState extends State<DateBody> {
  /// The value, or the one the field had before it was emptied: a date
  /// entered next is on its clock, and may be on its day.
  DateTime? _last;

  /// How many times the editor was told to show the value in place of what is
  /// typed in it: for each day picked in the calendar, the value's own too, as
  /// the field is cleared, and as its popover opens, which may be before it has
  /// left the screen.
  int _resets = 0;

  /// The editor, for the time of a date it holds and the bounds refuse.
  final _editor = GlobalKey();

  bool get _readOnly => widget.onChanged == null;

  @override
  void initState() {
    super.initState();
    _last = widget.value;
  }

  @override
  void didUpdateWidget(covariant DateBody old) {
    super.didUpdateWidget(old);
    _last = widget.value ?? _last;
  }

  String _placeholder(BuildContext context) {
    if (widget.hint case final hint?) return hint;
    if (_readOnly) return '—';
    final messages = context.adminL10n.fields;
    return switch (widget.granularity) {
      DateGranularity.date => messages.selectDate,
      DateGranularity.dateTime => messages.selectDateTime,
      DateGranularity.time => messages.selectTime,
    };
  }

  IconData _iconOf(BuildContext context) =>
      widget.granularity == DateGranularity.time
      ? context.icons.time
      : context.icons.calendar;

  DateTime get _today => DateUtils.dateOnly(widget.today ?? DateTime.now());

  @override
  Widget build(BuildContext context) {
    var loc = dateLocaleOf(_localeOf(context, widget.locale));
    if (widget.editor == DateEditorStyle.inline) {
      return _scope(_inline(context, loc));
    }
    return _PopoverFocus(
      builder: (context, content, focusFirst) => Popover(
        side: PopoverSide.bottom,
        align: PopoverAlign.start,
        // Don't grab focus into a segment — that would block external updates
        // (a calendar pick) from reseeding the focused cell. Only a keyboard
        // open moves focus in: to the calendar's day, or the first cell of a
        // time-only editor.
        autofocus: false,
        closeOnFocusOut: true,
        onOpenChanged: (open) {
          if (open) setState(() => _resets++);
        },
        anchor: (context, controller) => _trigger(
          context,
          controller,
          widget.granularity == DateGranularity.time ? focusFirst : null,
        ),
        content: (context, controller) =>
            _scope(content(_picker(context, loc))),
      ),
    );
  }

  Widget _scope(Widget editor) =>
      _DateBodyScope(last: _last, resets: _resets, child: editor);

  // Inline: the masked field is the control, with a calendar button alongside
  // (none for time-only). No read-only trigger.
  Widget _inline(BuildContext context, String? loc) {
    final state = FieldStateScope.of(context).merge(readOnly: _readOnly);
    final hasCalendar =
        widget.granularity != DateGranularity.time && !state.readOnly;
    final field = MaskedDateField(
      key: hasCalendar ? _editor : null,
      value: widget.value,
      onChanged: widget.onChanged,
      onInvalid: widget.onInvalid,
      granularity: widget.granularity,
      min: widget.min,
      max: widget.max,
      locale: loc,
    );
    if (!hasCalendar) return field;
    return Row(
      children: [
        Expanded(child: field),
        const SizedBox(width: AdminSpacing.md),
        _CalendarButton(
          value: widget.value,
          min: widget.min,
          max: widget.max,
          locale: widget.locale,
          today: widget.today,
          onChanged: _pick,
        ),
      ],
    );
  }

  Widget _trigger(
    BuildContext context,
    PopoverController controller,
    VoidCallback? onKeyboardOpen,
  ) {
    var v = widget.value;
    return FieldTrigger(
      controller: controller,
      readOnly: _readOnly,
      chevron: true,
      onKeyboardOpen: onKeyboardOpen,
      trailing: widget.clearable && v != null
          ? ClearButton(
              onPressed: () {
                setState(() => _resets++);
                widget.onChanged?.call(null);
              },
              label: context.adminL10n.fields.clearDate,
            )
          : null,
      // Built under the trigger's field state, for its colours.
      child: Builder(
        builder: (context) {
          final sizes = context.sizes;
          final style = fieldTextStyle(context);
          return Row(
            children: [
              Icon(
                _iconOf(context),
                size: sizes.fieldIcon,
                color: FieldStateScope.of(context).iconColor(context.colors),
              ),
              SizedBox(width: sizes.fieldIconGap),
              Expanded(
                child: Text(
                  v == null
                      ? _placeholder(context)
                      : _formatOf(
                          context,
                          widget.locale,
                          widget.granularity,
                        ).format(v),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: v == null
                      ? style.copyWith(color: context.colors.placeholder)
                      : style,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _picker(BuildContext context, String? loc) {
    // The dateTime editor lays five number cells plus a time pair on one row,
    // which needs more than the default 296; the calendar adds enough height
    // that a picker carrying one needs headroom past the default 360, and its
    // six touch-size week rows 48px more on a touch-first platform.
    final hasTime = widget.granularity != DateGranularity.date;
    final hasCalendar = widget.granularity != DateGranularity.time;
    return pickerSurface(
      width: hasTime && hasCalendar ? 340 : 296,
      maxHeight: hasCalendar ? (coarsePointerByDefault ? 456 : 408) : 360,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.editor == DateEditorStyle.masked)
            _MaskedEditor(
              field: _editor,
              value: widget.value,
              granularity: widget.granularity,
              min: widget.min,
              max: widget.max,
              locale: loc,
              onChanged: (dt) => widget.onChanged?.call(dt),
            )
          else
            _DateEditor(
              key: _editor,
              value: widget.value,
              last: _last,
              resets: _resets,
              granularity: widget.granularity,
              bounds: _DayBounds(
                granularity: widget.granularity,
                min: widget.min,
                max: widget.max,
                locale: widget.locale,
              ),
              locale: loc,
              today: _today,
              defaultTime: widget.defaultTime,
              onChanged: (dt) => widget.onChanged?.call(dt),
              onRestored: (dt, last) {
                _last = last;
                widget.onChanged?.call(dt);
              },
            ),
          if (hasCalendar) ...[
            const SizedBox(height: AdminSpacing.lg),
            Calendar(
              value: widget.value,
              min: widget.min,
              max: widget.max,
              locale: widget.locale,
              today: widget.today,
              autofocus: Popover.openedByKeyboard(context),
              onChanged: _pick,
            ),
          ],
        ],
      ),
    );
  }

  /// Reports [day] at the time of day in the editor, which is the value's
  /// unless the bounds refuse the date typed with it.
  void _pick(DateTime day) {
    final refused = switch (_editor.currentState) {
      _DateEditorState(:final _draft) => _draft,
      // A field without a time writes its dates at midnight.
      _MaskedDateFieldState(:final _outside)
          when widget.granularity == DateGranularity.dateTime =>
        _outside,
      _ => null,
    };
    setState(() => _resets++);
    final t = refused ?? widget.value;
    widget.onChanged?.call(
      _dateOn(
        day.year,
        day.month,
        day.day,
        t?.hour ?? widget.defaultTime.hour,
        t?.minute ?? widget.defaultTime.minute,
        utc: (t ?? _last)?.isUtc ?? false,
      ),
    );
  }
}

/// What a [DateBody] tells the [MaskedDateField] it is edited with.
class const _DateBodyScope({
  /// See [_DateBodyState._last]: the field of a popover is a new one each time
  /// it opens.
  required final DateTime? last,

  /// See [_DateBodyState._resets].
  required final int resets,
  required super.child,
}) extends InheritedWidget {
  @override
  bool updateShouldNotify(_DateBodyScope old) => resets != old.resets;
}

/// The [DateEditorStyle.masked] editor of a popover: the field, and under it
/// why its text is not taken.
class const _MaskedEditor({
  /// The key of the field.
  required final GlobalKey field,
  required final DateTime? value,
  required final DateGranularity granularity,
  required final DateTime? min,
  required final DateTime? max,
  required final String? locale,
  required final ValueChanged<DateTime?> onChanged,
}) extends StatefulWidget {
  @override
  State<_MaskedEditor> createState() => _MaskedEditorState();
}

class _MaskedEditorState extends State<_MaskedEditor> {
  String? _error;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      MaskedDateField(
        key: widget.field,
        value: widget.value,
        granularity: widget.granularity,
        min: widget.min,
        max: widget.max,
        locale: widget.locale,
        onChanged: widget.onChanged,
        onInvalid: (error) => setState(() => _error = error),
      ),
      if (_error case final error?) FieldErrorText(error),
    ],
  );
}

/// A strict, segmented editor whose date cells follow the locale's part order
/// (en_US `MM / DD / YYYY`, fr `DD / MM / YYYY`, ja `YYYY / MM / DD`) and
/// separator. Each cell is bounded; editing one never disturbs the others.
/// A whole date pasted into *any* cell is read by a [DateReader] and fills
/// them all; text it reads no date in changes none, and the legend gives way
/// to a message.
///
/// With no [value] the cells are blank, each showing its part's token; the
/// first entry fills the parts not typed from [today] and [defaultTime].
///
/// What the cells hold is reported as each part goes in. A date outside
/// [bounds] stays in them unreported, so that one typed a part at a time can go
/// through it, and gives back the value there was before this entry. A message
/// says so once the parts still to be typed cannot bring it inside.
///
/// An entry ends once the last part of the date is in or was left as it is, as
/// a part of it is typed again, at Enter, with a paste, and as the keyboard
/// leaves the cells.
class const _DateEditor({
  super.key,
  required final DateTime? value,

  /// See [_DateBodyState._last].
  required final DateTime? last,

  /// See [_DateBodyState._resets].
  required final int resets,
  required final DateGranularity granularity,
  required final _DayBounds bounds,
  required final String? locale,
  required final DateTime today,
  required final TimeOfDay defaultTime,
  required final ValueChanged<DateTime> onChanged,

  /// Called with the value the entry started from, once what is typed is
  /// outside [bounds] and a part of it was reported; and with what [last] was
  /// then.
  required final void Function(DateTime? value, DateTime? last) onRestored,
}) extends StatefulWidget {
  @override
  State<_DateEditor> createState() => _DateEditorState();
}

class _DateEditorState extends State<_DateEditor> {
  /// The value the cells showed before the entry being typed: as they opened,
  /// as they last took one that was not typed in them, or as an entry before
  /// this one left it.
  DateTime? _start;

  /// Whether the last entry is over: the next key starts another.
  bool _over = false;

  /// The parts typed in this entry.
  final _typed = <DatePart>{};

  /// The date the field held, or had before it was emptied, as the keyboard came
  /// to the cells or since as another value did: its day is taken whatever the
  /// bounds.
  DateTime? _given;

  /// What the host was last told, or [_start].
  DateTime? _told;

  /// Whether the host has yet to have a frame to answer what it was told. Two
  /// keys may come within a frame, and the second must not undo the first.
  bool _asked = false;

  /// The date the cells hold while it is outside the bounds, which the next
  /// edit starts from.
  DateTime? _draft;

  /// Whether the field says that [_draft] is outside: not while what is still
  /// to be typed of it can bring it inside.
  bool _said = false;

  /// How many times the cells were told to show the date again in place of
  /// what is typed in them.
  int _resets = 0;

  /// The day typed, which the month it was typed under may not have:
  /// `31/07/2026` typed over a day in June passes by 30 June.
  int? _day;

  /// The date last made of the parts, and the time it was made with, which it
  /// does not have on a day whose clock skips it.
  (DateTime, TimeOfDay)? _made;

  /// Has the keyboard while one of the cells does.
  final _cells = FocusNode(
    debugLabel: 'Date cells',
    canRequestFocus: false,
    skipTraversal: true,
  );

  /// Why the last entry was not read.
  String? _error;

  /// The value the next edit starts from. A host that kept another one than it
  /// was told, or none, is what that edit is of.
  DateTime? get _value => _asked ? _told : widget.value;

  /// Whether the cells are on UTC's clock.
  bool get _utc => (_draft ?? _value ?? widget.last)?.isUtc ?? false;

  bool get _hasDate => widget.granularity != DateGranularity.time;
  bool get _hasTime => widget.granularity != DateGranularity.date;

  @override
  void initState() {
    super.initState();
    _begin();
  }

  @override
  void dispose() {
    _cells.dispose();
    super.dispose();
  }

  /// Takes the value as the one the next entry starts from.
  void _begin() {
    _typed.clear();
    _start = _told = widget.value;
    _given = widget.last;
  }

  @override
  void didUpdateWidget(covariant _DateEditor old) {
    super.didUpdateWidget(old);
    final reset = widget.resets != old.resets;
    final another = widget.value != old.value && widget.value != _told;
    // The host may keep another value than the one it was just told. That is no
    // start of another entry, and a date outside stays in the cells.
    final answer = _asked && !reset;
    if (reset || another && !(answer && _draft != null)) {
      _day = null;
      _error = null;
      if (reset || _draft != null) _resets++;
      _draft = null;
      _said = false;
      if (!answer) _begin();
    }
    // Bounds that moved may take in what is typed.
    final draft = _draft;
    if (draft != null && !_excludes(draft)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _draft == draft) _report(draft);
      });
    }
  }

  bool _excludes(DateTime date) => widget.bounds.excludes(date, last: _given);

  void _emit({int? year, int? month, int? day, int? hour, int? minute}) {
    // A date outside is still to be corrected, and gives back the same value.
    if (_over && _draft == null) {
      _typed.clear();
      _start = _told = _value;
    }
    _over = false;
    _typed.addAll([
      if (year != null) DatePart.year,
      if (month != null) DatePart.month,
      if (day != null) DatePart.day,
    ]);
    final v = _draft ?? _value;
    final today = widget.today;
    if (day != null) _day = day;
    var y = (year ?? v?.year ?? today.year).clamp(1, 9999);
    var mo = (month ?? v?.month ?? today.month).clamp(1, 12);
    var d = (_day ?? v?.day ?? today.day).clamp(
      1,
      DateUtils.getDaysInMonth(y, mo),
    );
    final time = switch (_made) {
      (final date, final time) when date == v => time,
      _ => v == null ? widget.defaultTime : TimeOfDay.fromDateTime(v),
    };
    var h = (hour ?? time.hour).clamp(0, 23);
    var mi = (minute ?? time.minute).clamp(0, 59);
    final next = _dateOn(y, mo, d, h, mi, utc: _utc);
    _made = (next, TimeOfDay(hour: h, minute: mi));
    if (!_excludes(next)) {
      _report(next);
      return;
    }
    setState(() {
      _draft = next;
      _error = null;
    });
    if (_told != _start) {
      _tell(_start);
      widget.onRestored(_start, _start ?? _given);
    }
  }

  void _report(DateTime next) {
    setState(() {
      _draft = null;
      _said = false;
      _error = null;
    });
    _tell(next);
    widget.onChanged(next);
  }

  void _tell(DateTime? value) {
    _told = value;
    _asked = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _asked = false);
  }

  /// Ends the entry, unless its [rest] is still to be typed: the parts after a
  /// cell that is full or was left. Says that the date is outside, if no rest
  /// can bring it inside.
  void _onWhole([List<DatePart> rest = const []]) {
    if (rest.isEmpty) _over = true;
    final draft = _draft;
    if (draft == null ||
        _said ||
        widget.bounds.mayTake(draft, rest: rest, day: _day, last: _given)) {
      return;
    }
    setState(() => _said = true);
  }

  void _onPaste(String text) {
    final reading = _readFor(
      widget.granularity,
      text,
      locale: widget.locale,
      now: widget.today,
      utc: _utc,
    );
    if (reading == null) {
      _refuse();
      return;
    }
    final (:day, :time) = reading;
    _emit(
      year: day?.year,
      month: day?.month,
      day: day?.day,
      hour: time?.hour,
      minute: time?.minute,
    );
    _onWhole();
  }

  void _refuse() => setState(
    () => _error = _entryError(
      context,
      _DateShape.of(
        widget.locale,
        widget.granularity,
        context.adminL10n.fields.dateTokens,
      ),
    ),
  );

  void _onTyped(DatePart? part, {required bool anew, required bool past}) {
    if (anew && _draft == null && _typed.contains(part)) {
      // The date it was typed in was taken: what comes is another entry.
      _over = true;
    } else if (past) {
      // 2026 typed on the 2025 of a cell passes by 2520, which ends no entry.
      _over = false;
    }
    if (_error != null) setState(() => _error = null);
  }

  /// The cells' [tokens], in the order the cells are laid out. In
  /// right-to-left text a right-to-left mark after each date token keeps
  /// Latin ones in the mirrored order of the date cells, and the time is a
  /// left-to-right isolate, in the order of its cells.
  String _legend(
    List<DatePart> order,
    String sep,
    TextDirection direction,
    ({String year, String month, String day, String hour, String minute})
    tokens,
  ) {
    final rtl = direction == TextDirection.rtl;
    final mark = rtl ? '\u200F' : '';
    var date = [for (var p in order) _partToken(p, tokens)].join('$mark $sep ');
    // A left-to-right mark after the hour keeps even right-to-left tokens
    // in the order of the cells.
    final time = rtl
        ? '\u2066${tokens.hour}\u200E : ${tokens.minute}\u2069'
        : '${tokens.hour} : ${tokens.minute}';
    return switch (widget.granularity) {
      DateGranularity.date => date,
      DateGranularity.dateTime => '$date$mark · $time',
      DateGranularity.time => time,
    };
  }

  @override
  Widget build(BuildContext context) {
    var (order, sep) = dateLayoutOf(widget.locale);
    final draft = _draft;
    var v = draft ?? widget.value;
    final error =
        _error ??
        (draft != null && _said && _excludes(draft)
            ? widget.bounds.errorOf(context)
            : null);
    final messages = context.adminL10n.fields;
    final tokens = messages.dateTokens;

    Widget seg(
      int? value,
      int min,
      int max,
      double width,
      String semantic,
      String token,
      ValueChanged<int> onCh, {
      DateTime? today,
      bool last = false,
      DatePart? part,
      List<DatePart> rest = const [],
    }) => _Seg(
      value: value,
      min: min,
      max: max,
      width: width,
      semantic: semantic,
      token: token,
      today: today,
      last: last,
      resets: _resets,
      onChanged: onCh,
      onTyped: ({required anew, required past}) =>
          _onTyped(part, anew: anew, past: past),
      // The keyboard out of the cells ends an entry wherever it is.
      onWhole: () => _onWhole(_cells.hasFocus ? rest : const []),
      onEntered: _onWhole,
      onPaste: _onPaste,
      onRefused: _refuse,
    );

    Widget cell(DatePart p) {
      final last = !_hasTime && p == order.last;
      final rest = order.sublist(order.indexOf(p) + 1);
      return switch (p) {
        DatePart.year => seg(
          v?.year,
          1,
          9999,
          60,
          messages.year,
          _partToken(p, tokens),
          (n) => _emit(year: n),
          today: widget.today,
          last: last,
          part: p,
          rest: rest,
        ),
        DatePart.month => seg(
          v?.month,
          1,
          12,
          42,
          messages.month,
          _partToken(p, tokens),
          (n) => _emit(month: n),
          last: last,
          part: p,
          rest: rest,
        ),
        DatePart.day => seg(
          v?.day,
          1,
          31,
          42,
          messages.day,
          _partToken(p, tokens),
          (n) => _emit(day: n),
          last: last,
          part: p,
          rest: rest,
        ),
      };
    }

    var row = <Widget>[];
    if (_hasDate) {
      for (var i = 0; i < order.length; i++) {
        if (i > 0) row.add(_sep(context, sep));
        row.add(cell(order[i]));
      }
    }
    if (_hasDate && _hasTime) row.add(const Spacer());
    if (_hasTime) {
      // A clock reads hours then minutes left to right in every script, so
      // the pair keeps its order in a right-to-left date row.
      row.add(
        Directionality(
          // Physical: hours before minutes.
          textDirection: TextDirection.ltr,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              seg(
                v?.hour,
                0,
                23,
                42,
                messages.hour,
                tokens.hour,
                (n) => _emit(hour: n),
              ),
              _sep(context, ':'),
              seg(
                v?.minute,
                0,
                59,
                42,
                messages.minute,
                tokens.minute,
                (n) => _emit(minute: n),
                last: true,
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Focus(
          focusNode: _cells,
          includeSemantics: false,
          onFocusChange: (focused) {
            if (focused) _given = widget.last;
          },
          child: Row(children: row),
        ),
        const SizedBox(height: AdminSpacing.xs),
        if (error != null)
          FieldMessage(error: error)
        else
          Text(
            _legend(order, sep, Directionality.of(context), tokens),
            style: context.type.caption,
          ),
      ],
    );
  }

  Widget _sep(BuildContext context, String s) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AdminSpacing.xs),
    child: Text(
      s,
      style: context.type.body.copyWith(color: context.colors.foregroundMuted),
    ),
  );
}

/// One bounded numeric cell, zero-padded to its width and blank, showing its
/// [token], while [value] is null. Focusing it, by a click too, selects its
/// digits, so typing replaces them; typing past its width keeps the latest digits. Once no
/// digit more fits, or at a separator, the keyboard goes on to the next cell.
///
/// Until it is typed in, it shows [value], focused or not.
class const _Seg({
  required final int? value,
  required final int min,
  required final int max,
  required final double width,
  required final String semantic,

  /// The part's placeholder, e.g. `DD`.
  required final String token,

  /// Today, in the cell of a year, and null in the others. A year is reported
  /// once its four digits are in, or as the one near today that ends in two
  /// when the cell is left.
  required final DateTime? today,

  /// Whether no cell comes after it.
  required final bool last,

  /// See [_DateEditorState._resets].
  required final int resets,
  required final ValueChanged<int> onChanged,

  /// Called as a key goes in, before what it makes of the cell is reported.
  /// `past` is for a digit typed after the last one that fits, and `anew` for
  /// the first digit of a value typed in place of another.
  required final void Function({required bool anew, required bool past})
  onTyped,

  /// Called once no digit more goes in the cell, or as it is left, after what
  /// is in it was reported.
  required final VoidCallback onWhole,

  /// Called at Enter, after what is in the cell was reported.
  required final VoidCallback onEntered,

  /// Called with a paste that is more than this cell's digits; the cell
  /// stays as it is.
  required final ValueChanged<String> onPaste,

  /// Called when the digits left in the cell are no value of its part.
  required final VoidCallback onRefused,
}) extends StatefulWidget {
  @override
  State<_Seg> createState() => _SegState();
}

class _SegState extends State<_Seg> {
  late final TextEditingController _controller = TextEditingController(
    text: _format(widget.value),
  );
  late final FocusNode _focus = FocusNode()..addListener(_onFocus);
  late final _formatter = _SegFormatter(
    width: _maxLen,
    onTyped: _onTyped,
    onPaste: (text) {
      // Whatever was half typed is gone with it.
      _edited = false;
      widget.onPaste(text);
    },
  );

  int get _maxLen => '${widget.max}'.length;

  bool get _isYear => widget.today != null;

  String _format(int? n) => n == null ? '' : '$n'.padLeft(_maxLen, '0');

  /// Whether the cell was typed in since it got the keyboard, or since a
  /// value from outside last filled it.
  bool _edited = false;

  /// What typing in it last reported.
  int? _reported;

  /// How many digits of a value typed on past a full cell are in, 0 once all
  /// are: 2026 on the 2025 of a cell is four, each of which leaves it full.
  int _past = 0;

  /// Whether the last edit put a digit in, rather than took one out.
  bool _grew = false;

  void _onFocus() {
    if (!_focus.hasFocus) {
      _commit();
      widget.onWhole();
    }
    setState(() {});
  }

  @override
  void didUpdateWidget(covariant _Seg old) {
    super.didUpdateWidget(old);
    if (widget.resets != old.resets) _edited = false;
    final text = _format(widget.value);
    if (text == _controller.text || _focus.hasFocus && _edited) return;
    _controller.value = TextEditingValue(
      text: text,
      // As it is when the cell gets the keyboard.
      selection: _focus.hasFocus
          ? TextSelection(baseOffset: 0, extentOffset: text.length)
          : TextSelection.collapsed(offset: text.length),
    );
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  /// Selects the digits a click has put the caret among: the first key typed
  /// is a new value, not one more digit of the old.
  void _onTap() {
    if (!_edited) _selectAll();
  }

  void _selectAll() => _controller.selection = TextSelection(
    baseOffset: 0,
    extentOffset: _controller.text.length,
  );

  /// Enter finishes the cell as leaving it does. The next key is then a new
  /// value, as when the keyboard came to it.
  void _submit(String _) {
    _commit();
    widget.onEntered();
    _selectAll();
  }

  void _set(String t) => _controller.value = TextEditingValue(
    text: t,
    selection: TextSelection.collapsed(offset: t.length),
  );

  void _onTyped(String character) {
    final digit = int.tryParse(asciiDigits(character)) != null;
    final past =
        digit &&
        _edited &&
        _isFull(_controller.text) &&
        _controller.selection.isCollapsed;
    widget.onTyped(anew: digit && (!_edited || past && _past == 0), past: past);
    _past = digit && (past || _past > 0) ? (_past + 1) % _maxLen : 0;
    _grew = character.isNotEmpty;
    // A separator after digits typed here is done with them. One right after
    // the keyboard came by itself is the one that follows the cell before.
    if (_separator.hasMatch(character) &&
        _edited &&
        _controller.text.isNotEmpty) {
      _next();
    }
  }

  static final _separator = RegExp(r'[^\p{L}\p{M}\p{N}]', unicode: true);

  void _next() {
    if (!widget.last) _focus.nextFocus();
  }

  /// Whether no digit more fits after [digits].
  bool _isFull(String digits) {
    final n = int.tryParse(digits) ?? 0;
    return digits.length == _maxLen || n > 0 && n * 10 > widget.max;
  }

  void _onChanged(String s) {
    if (!_edited) _reported = null;
    _edited = true;
    if (s.length > _maxLen) {
      // Typing on past a full cell — the latest digits, or the last one
      // alone when they read past the part's range.
      var tail = s.substring(s.length - _maxLen);
      if (int.parse(tail) > widget.max) tail = s.substring(s.length - 1);
      s = tail;
      _set(s);
    }
    if (s.isEmpty) return;
    var n = int.parse(s);
    if (n > widget.max) {
      n = widget.max;
      _set('$n');
    }
    // A year on its way to four digits, and the 0 of a 06, are none yet.
    if (n >= widget.min && (!_isYear || s.length == _maxLen)) _report(n);
    if (!_isFull(s)) return;
    widget.onWhole();
    if (_grew) _next();
  }

  void _report(int n) {
    if (n == _reported) return;
    _reported = n;
    widget.onChanged(n);
  }

  void _commit() {
    _past = 0;
    if (!_edited) return;
    _edited = false;
    final text = _controller.text;
    var typed = int.tryParse(text);
    if (typed != null && _isYear && text.length < 3) {
      typed = recentYear(typed, now: widget.today);
    }
    final refused = _isYear && (text.length == 3 || typed == 0);
    if (typed == null || refused) {
      final shown = _format(widget.value);
      if (shown != text) _controller.text = shown;
      if (refused) widget.onRefused();
      return;
    }
    final n = typed.clamp(widget.min, widget.max);
    final shown = _format(n);
    if (shown != text) _controller.text = shown;
    _report(n);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.adminTokens;
    final type = context.type;
    // The field's type on its fixed line, at the control height.
    final style = type.weighted(type.fieldText, type.spec.strong);
    // Each cell in the theme's field anatomy, except that it draws no frame
    // of its own where the field has none to lend it: a filled or underlined
    // theme's cell is its fill and rule, the way Fluent's underline input is.
    final field = tokens.field;
    final border = FieldBorder(
      palette: tokens.palette,
      stroke: tokens.stroke,
      style: field.variant == FieldVariant.outlined
          ? field
          : field.copyWith(variant: FieldVariant.filled),
      borderRadius: BorderRadius.circular(
        math.min(tokens.radii.radiusSmall, tokens.radii.radiusField),
      ),
    );
    return SizedBox(
      width: widget.width,
      child: Semantics(
        label: widget.semantic,
        // Its hint is no text of the page around it, for a drag to select.
        child: SelectionContainer.disabled(
          child: TextField(
            controller: _controller,
            focusNode: _focus,
            textAlign: TextAlign.center,
            keyboardType: TextInputType.number,
            selectAllOnFocus: true,
            onTap: _onTap,
            onEditingComplete: enterKeepsFocus(_controller),
            onSubmitted: _submit,
            inputFormatters: [_formatter],
            onChanged: _onChanged,
            style: style,
            decoration: InputDecoration(
              isDense: true,
              hintText: widget.token,
              hintStyle: style.copyWith(color: tokens.palette.placeholder),
              contentPadding: EdgeInsets.symmetric(
                vertical: fieldPaddingY(type, context.sizes.medium),
                horizontal: AdminSpacing.xs,
              ),
              filled: true,
              fillColor: WidgetStateColor.resolveWith(
                (states) => border.chromeOf(states).fill,
              ),
              hoverColor: const Color(0x00000000),
              border: border,
            ),
          ),
        ),
      ),
    );
  }
}

/// Lets the digits of a key into a cell of [width] digits, and hands on what
/// else is put in: a separator, or a paste of more than the cell's digits.
class _SegFormatter({
  required final int width,
  required final ValueChanged<String> onTyped,
  required final ValueChanged<String> onPaste,
}) extends TextInputFormatter {
  static final _digits = RegExp(r'^\d+$');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final (:text, :typed) = insertedBy(oldValue, newValue);
    final digits = asciiDigits(text).trim();
    if (!typed && !(digits.length <= width && _digits.hasMatch(digits))) {
      onPaste(text);
      return oldValue;
    }
    onTyped(typed ? text : digits);
    // A letter, or a separator, over the cell's digits deletes none of them.
    if (text.isNotEmpty && !_digits.hasMatch(digits)) return oldValue;
    return FilteringTextInputFormatter.digitsOnly.formatEditUpdate(
      oldValue,
      newValue.copyWith(text: asciiDigits(newValue.text)),
    );
  }
}

/// The calendar-icon button used by [DateEditorStyle.inline] — a square of
/// the control height in the field's chrome that opens just the [Calendar]
/// in a popover, and hands focus back to itself when a pick closes it.
class const _CalendarButton({
  required final DateTime? value,
  required final DateTime? min,
  required final DateTime? max,
  required final String? locale,
  required final DateTime? today,
  required final ValueChanged<DateTime> onChanged,
}) extends StatefulWidget {
  @override
  State<_CalendarButton> createState() => _CalendarButtonState();
}

class _CalendarButtonState extends State<_CalendarButton> {
  final _node = FocusNode(debugLabel: 'Calendar button');
  final _content = FocusNode(
    debugLabel: 'Calendar button popover',
    canRequestFocus: false,
    skipTraversal: true,
  );

  @override
  void dispose() {
    _node.dispose();
    _content.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final label = context.adminL10n.selectDate;
    final state = FieldStateScope.of(context);
    final side = context.sizes.medium;
    return Popover(
      side: PopoverSide.bottom,
      align: PopoverAlign.end,
      autofocus: false,
      closeOnFocusOut: true,
      anchor: (context, controller) => Tip(
        message: label,
        excludeFromSemantics: true,
        child: FieldFocus(
          node: _node,
          builder: (context, focused) => Tappable.states(
            onTap: state.enabled ? controller.toggle : null,
            focusNode: _node,
            semanticLabel: label,
            excludeSemantics: true,
            expanded: controller.isOpen,
            // The chrome's field focus shows the focus.
            showFocusRing: false,
            builder: (context, states) => FieldChrome(
              active: controller.isOpen || focused,
              hovered: states.contains(WidgetState.hovered),
              padding: EdgeInsets.zero,
              child: SizedBox.square(
                // Inside a control-wide edge.
                dimension: side - 2 * context.stroke.control,
                child: Center(
                  child: Icon(
                    context.icons.calendar,
                    size: context.sizes.fieldIcon,
                    color: state.iconColor(context.colors),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      content: (context, controller) => FocusTraversalGroup(
        child: Focus(
          focusNode: _content,
          includeSemantics: false,
          child: pickerSurface(
            child: Calendar(
              value: widget.value,
              min: widget.min,
              max: widget.max,
              locale: widget.locale,
              today: widget.today,
              autofocus: Popover.openedByKeyboard(context),
              onChanged: (day) {
                final refocus = _content.hasFocus;
                widget.onChanged(day);
                controller.close();
                if (refocus) _node.requestFocus();
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Holds a popover's content in a focus subtree so a keyboard open can move
/// focus to its first stop: [builder] gets the wrapper for the content and
/// the callback that focuses it, to run once the popover is open.
class const _PopoverFocus({
  required final Widget Function(
    BuildContext context,
    Widget Function(Widget content) content,
    VoidCallback focusFirst,
  )
  builder,
}) extends StatefulWidget {
  @override
  State<_PopoverFocus> createState() => _PopoverFocusState();
}

class _PopoverFocusState extends State<_PopoverFocus> {
  final _content = FocusNode(
    debugLabel: 'date popover',
    canRequestFocus: false,
    skipTraversal: true,
  );

  @override
  void dispose() {
    _content.dispose();
    super.dispose();
  }

  // Its own traversal group, so Tab walks the content in order wherever the
  // popover sits over the page.
  Widget _wrap(Widget content) => FocusTraversalGroup(
    child: Focus(focusNode: _content, child: content),
  );

  /// Focuses the content's first stop, or once it is built when the popover
  /// has only just been told to open.
  void _focusFirst() {
    if (_content.context != null) {
      _content.traversalDescendants.firstOrNull?.requestFocus();
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _content.traversalDescendants.firstOrNull?.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _wrap, _focusFirst);
}

/// The date of these parts on UTC's clock, or on the user's.
DateTime _dateOn(
  int year,
  int month,
  int day,
  int hour,
  int minute, {
  required bool utc,
}) => (utc ? DateTime.utc : DateTime.new)(year, month, day, hour, minute);

/// [locale], a field's own, else the app's.
String? _localeOf(BuildContext context, String? locale) =>
    locale ?? Localizations.maybeLocaleOf(context)?.toString();

/// How a field writes its value, in [locale] or in the app's.
///
/// The part order localizes too (en: "Jun 18, 2026", fr: "18 juin 2026", ja:
/// "2026年6月18日"), and so does the clock (en: "2:30 PM", fr: "14:30"), as a
/// chart's time axis writes it, in the digits of the kit's numbers.
DateFormat _formatOf(
  BuildContext context,
  String? locale,
  DateGranularity granularity,
) {
  final formats = locale == null ? context.adminFormats : AdminFormats(locale);
  final dates = dateLocaleOf(_localeOf(context, locale));
  return formats.dateFormat(switch (granularity) {
    DateGranularity.date => DateFormat.yMMMd(dates),
    DateGranularity.dateTime => DateFormat.yMMMd(dates).add_jm(),
    DateGranularity.time => DateFormat.jm(dates),
  });
}

/// The days a field of [granularity] takes: from [min] to [max], both
/// included, their time of day left out as a [Calendar] leaves it out. A time
/// of day alone has no bounds.
class const _DayBounds({
  required final DateGranularity granularity,
  required final DateTime? min,
  required final DateTime? max,

  /// The field's own, which the message writes the days in; null is the
  /// app's.
  required final String? locale,
}) {
  /// Whether [date] is outside. The day of [last], the date the field holds
  /// or had, never is.
  bool excludes(DateTime date, {required DateTime? last}) {
    if (granularity == DateGranularity.time ||
        DateUtils.isSameDay(date, last)) {
      return false;
    }
    final (day, min, max) = (DateUtils.dateOnly(date), this.min, this.max);
    return min != null && day.isBefore(DateUtils.dateOnly(min)) ||
        max != null && day.isAfter(DateUtils.dateOnly(max));
  }

  /// Whether [date] can still become one they take, with the [rest] of its
  /// parts to come. Its day is the one typed, [day], or the last of a month too
  /// short for it.
  bool mayTake(
    DateTime date, {
    required List<DatePart> rest,
    required int? day,
    required DateTime? last,
  }) {
    // A day outside in the first year may be inside in the next.
    final first = min?.year ?? (max?.year ?? date.year) - 1;
    final years = rest.contains(DatePart.year)
        ? [first, first + 1, ?last?.year]
        : [date.year];
    final months = rest.contains(DatePart.month)
        ? [for (var m = 1; m <= 12; m++) m]
        : [date.month];
    for (final y in years) {
      for (final m in months) {
        final length = DateUtils.getDaysInMonth(y, m);
        final days = rest.contains(DatePart.day)
            ? [for (var d = 1; d <= length; d++) d]
            : [math.min(day ?? date.day, length)];
        if (days.any((d) => !excludes(DateTime(y, m, d), last: last))) {
          return true;
        }
      }
    }
    return false;
  }

  /// What a field says of a date they exclude.
  String errorOf(BuildContext context) {
    final messages = context.adminL10n.fields;
    final format = _formatOf(context, locale, DateGranularity.date);
    String written(DateTime day) {
      final text = format.format(day);
      // A date keeps its own order in a text that runs the other way.
      final mixed =
          Directionality.of(context) == TextDirection.rtl ||
          Bidi.hasAnyRtl(text);
      return mixed ? bidiIsolate(text) : text;
    }

    return switch ((min, max)) {
      (final min?, final max?) => messages.dateBetween(
        written(min),
        written(max),
      ),
      (final min?, null) => messages.dateNotBefore(written(min)),
      (_, final max) => messages.dateNotAfter(written(max!)),
    };
  }
}

/// What a field of [granularity] takes of [text]: the day, the time or both.
/// Null when [text] does not say the day, or the time in a time-only field.
({DateTime? day, ({int hour, int minute})? time})? _readFor(
  DateGranularity granularity,
  String text, {
  required String? locale,
  required bool utc,
  DateTime? now,
}) {
  final time = granularity == DateGranularity.time;
  final reading = DateReader(locale, now: now).read(text, timeOnly: time);
  if (reading == null) return null;
  // A day alone is the one written, whatever its time's zone.
  if (granularity == DateGranularity.date) {
    return reading.day == null ? null : (day: reading.day, time: null);
  }
  final here = reading.inZone(utc: utc);
  if (time) return here.time == null ? null : (day: null, time: here.time);
  return here.day == null ? null : (day: here.day, time: here.time);
}

/// Why a field of [shape] did not take an entry: it takes one like the
/// example, in its own notation.
String _entryError(BuildContext context, _DateShape shape) {
  final messages = context.adminL10n.fields;
  // Past the twelfth, so that the day and the month tell themselves apart.
  final written = shape
      .toMasked(DateTime(2026, 6, 18, 14, 30))
      .replaceFirst('  ', ' ');
  // Its date and time keep their order in right-to-left text.
  final example = Directionality.of(context) == TextDirection.rtl
      ? '\u2066$written\u2069'
      : written;
  return shape.order.isEmpty
      ? messages.timeLike(example)
      : messages.dateLike(example);
}

String _partToken(
  DatePart p,
  ({String year, String month, String day, String hour, String minute}) tokens,
) => switch (p) {
  DatePart.year => tokens.year,
  DatePart.month => tokens.month,
  DatePart.day => tokens.day,
};

int _partValue(DatePart p, DateTime d) => switch (p) {
  DatePart.year => d.year,
  DatePart.month => d.month,
  DatePart.day => d.day,
};

/// A single masked date/time input — the [DateBody] popover's editor under
/// [DateEditorStyle.masked], and usable on its own. A locale-ordered mask with a
/// labelled ghost (`MM/DD/YYYY`), so a date is typed in one field instead of
/// per-part cells.
///
/// **Typing.** It emits only when the text is a whole date of the calendar, and
/// null once it is emptied. Text left unfinished or that is no date, 02/30,
/// stays as typed: the field turns red, [onInvalid] says what it takes, and
/// [value] is kept. A year left at two digits is the near one, 2026 for 26.
/// Enter reads the text as leaving the field does, and leaves the cursor in.
///
/// **Bounds and UTC.** A date outside [min] and [max] stays as typed too, with
/// the days the field takes for a message, and [value] is kept: none, if the
/// text was emptied before it was typed. What it reports is on [value]'s clock,
/// a [DateTime.utc] for a value in UTC; emptied, it keeps the clock of the value
/// it had, and one that never had a value reports local dates.
///
/// **Pasting.** A paste is read as [DateBody] says, whatever its notation,
/// and written in the mask's. One that says no date is refused whole: the
/// text stays, and the field turns red until it is next edited. Part of a date
/// goes in where the mask would write it so: 07/04 over the day and the month,
/// or 06/ in an empty field.
class const MaskedDateField({
  super.key,
  final DateTime? value,
  final ValueChanged<DateTime?>? onChanged,

  /// Reports a short message when the text left in the field, or pasted into
  /// it, is no date or is outside [min] and [max], and null once it is a date
  /// the field takes or another [value] comes, for a shell to show under the
  /// field.
  final ValueChanged<String?>? onInvalid,
  final DateGranularity granularity = DateGranularity.date,

  /// The first and the last day the field takes, both included, whatever
  /// their time of day. The day [value] was on as the keyboard came to the
  /// field, or before it was emptied, is taken all the same, and a time-only
  /// field has no use for them.
  final DateTime? min,
  final DateTime? max,
  final String? locale,
}) extends StatefulWidget {
  @override
  State<MaskedDateField> createState() => _MaskedDateFieldState();
}

class _MaskedDateFieldState extends State<MaskedDateField> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  _DateShape? _shape;
  late DateMaskFormatter _formatter;
  bool _suppress = false;

  /// The text the last edit left, to tell an edit from a move of the caret.
  String _text = '';

  /// Whether the text was edited since it last showed the value.
  bool _edited = false;

  /// The value the host last gave or was last told, to tell another one from
  /// what was typed coming back.
  DateTime? _known;

  /// The value, or the one the field had before it was emptied.
  DateTime? _last;

  /// What [_last] was as the keyboard came to the field, or since as another
  /// value did: its day is taken whatever the bounds.
  DateTime? _given;

  /// The date the text writes, while the field says it is outside the bounds.
  DateTime? _outside;

  /// See [_DateBodyState._resets].
  int? _resets;

  /// Why the text is not taken, or the last paste was not.
  String? _invalid;

  bool get _utc => _last?.isUtc ?? false;

  bool get _disabled => widget.onChanged == null;

  @override
  void initState() {
    super.initState();
    _known = _last = widget.value;
    _controller.addListener(_onText);
    _focus.addListener(_onFocus);
  }

  /// Shapes the text for the locale and granularity.
  void _reshape() {
    final before = _shape;
    final shape = _shape = _DateShape.of(
      _localeOf(context, widget.locale),
      widget.granularity,
      context.adminL10n.fields.dateTokens,
    );
    _formatter = DateMaskFormatter(
      shape.mask,
      bounds: shape.bounds,
      onPaste: _onPaste,
      eager: true,
    );
    // What was being typed is another date in another order.
    if (before == null) return;
    if (before.mask != shape.mask || !listEquals(before.order, shape.order)) {
      _drop();
    }
  }

  /// Gives up what is being typed, so that the value shows again.
  void _drop() {
    _edited = false;
    _outside = null;
    _setInvalid(null);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final body = context.dependOnInheritedWidgetOfExactType<_DateBodyScope>();
    _last ??= body?.last;
    if (_resets != null && _resets != body?.resets) _drop();
    _resets = body?.resets;
    _reshape();
    _syncText();
  }

  @override
  void didUpdateWidget(covariant MaskedDateField old) {
    super.didUpdateWidget(old);
    if (old.granularity != widget.granularity || old.locale != widget.locale) {
      _reshape();
    }
    final another = widget.value != old.value && widget.value != _known;
    _known = widget.value;
    _last = widget.value ?? _last;
    // Another value than the one typed: a day picked in the calendar.
    if (another) {
      _drop();
      _given = _last;
    }
    // Bounds that moved may take in what is typed.
    if (_outside case final date? when !_disabled && !_refuses(date)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _setInvalid(null);
        _commit();
      });
    }
    _syncText();
  }

  @override
  void dispose() {
    _controller.removeListener(_onText);
    _focus.removeListener(_onFocus);
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// Pulls the text back in line with the value, but never over what is typed:
  /// that is written out once it is a date and the field is left.
  void _syncText() {
    if (_edited) return;
    final value = widget.value;
    _show(value == null ? '' : _shape!.toMasked(value));
  }

  void _show(String text) {
    if (_controller.text == text) return;
    _suppress = true;
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    _suppress = false;
    _text = text;
  }

  void _onFocus() {
    if (_focus.hasFocus) {
      _given = _last;
    } else {
      _commit();
    }
  }

  /// Enter finishes the text as leaving the field does, and leaves the
  /// keyboard in it. One that ends what an input method composes is its own.
  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    if (event is KeyDownEvent &&
        (event.logicalKey == LogicalKeyboardKey.enter ||
            event.logicalKey == LogicalKeyboardKey.numpadEnter) &&
        !_controller.value.isComposingRangeValid) {
      _commit();
    }
    return KeyEventResult.ignored;
  }

  void _onText() {
    if (_suppress || _controller.text == _text) return;
    _text = _controller.text;
    _edited = true;
    _outside = null;
    final digits = MaskFormatter.unmask(_shape!.mask, _text);
    if (digits.isEmpty) {
      _setInvalid(null);
      _emit(null);
      return;
    }
    // A partial text keeps the current value; one that is whole and no date
    // says so at once.
    final whole = digits.length == _shape!.length;
    final dt = whole ? _parse(_text) : null;
    if (dt != null && _refuses(dt)) return;
    _setInvalid(whole && dt == null ? _entryError(context, _shape!) : null);
    if (dt != null) _emit(dt);
  }

  /// The date [text] writes in the mask's own order, on the value's day when
  /// it is a time alone.
  DateTime? _parse(String text) => _shape!.parse(
    MaskFormatter.unmask(_shape!.mask, text),
    day: widget.value ?? DateTime.now(),
    utc: _utc,
  );

  /// Whether [date], which the text writes, is outside the bounds, which the
  /// field then says.
  bool _refuses(DateTime date) {
    final bounds = _DayBounds(
      granularity: widget.granularity,
      min: widget.min,
      max: widget.max,
      locale: widget.locale,
    );
    final outside = bounds.excludes(date, last: _given);
    _outside = outside ? date : null;
    if (outside) _setInvalid(bounds.errorOf(context));
    return outside;
  }

  void _emit(DateTime? dt) {
    if (dt == _known) return;
    _known = dt;
    widget.onChanged?.call(dt);
  }

  void _commit() {
    if (!mounted || !_edited || _disabled) return;
    final text = _controller.text;
    final dt = text.isEmpty ? null : _parse(text) ?? _parseShort(text);
    if (text.isNotEmpty && dt == null) {
      _setInvalid(_entryError(context, _shape!));
      return;
    }
    if (dt != null && _refuses(dt)) return;
    // What a refused paste said stays: the text is a date, not the pasted one.
    _edited = false;
    if (dt == null) {
      // Reported as it was emptied; a host that kept a value shows it again.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _syncText();
      });
      return;
    }
    _show(_shape!.toMasked(dt));
    _emit(dt);
  }

  /// The date of a text that lacks digits and no part: '06/18/26' in English,
  /// '2026/06/1' in Japanese.
  DateTime? _parseShort(String text) {
    if (_shape!.hasTime) return null;
    final day = _readFor(
      widget.granularity,
      text,
      locale: _localeOf(context, widget.locale),
      utc: _utc,
    )?.day;
    return day == null
        ? null
        : _dateOn(day.year, day.month, day.day, 0, 0, utc: _utc);
  }

  /// The digits of the date and time [text] says, in the mask's order, or
  /// null when it says none. A day alone leaves the time the field shows.
  String? _onPaste(String text) {
    final reading = _readFor(
      widget.granularity,
      text,
      locale: _localeOf(context, widget.locale),
      utc: _utc,
    );
    if (reading == null) {
      _outside = null;
      _setInvalid(_entryError(context, _shape!));
      return null;
    }
    final (:day, :time) = reading;
    final digits = MaskFormatter.unmask(_shape!.mask, _controller.text);
    final dateLength = _shape!.order.isEmpty ? 0 : 8;
    final whole = [
      if (day != null) _shape!.dateDigits(day),
      if (time != null)
        _shape!.timeDigits(time.hour, time.minute)
      else if (_shape!.hasTime && digits.length > dateLength)
        digits.substring(dateLength),
    ].join();
    // Judged here: the date the field already holds leaves its text as it is.
    final date = _shape!.parse(
      whole,
      day: widget.value ?? DateTime.now(),
      utc: _utc,
    );
    if (date == null || !_refuses(date)) _setInvalid(null);
    return whole;
  }

  void _setInvalid(String? message) {
    if (message == _invalid) return;
    setState(() => _invalid = message);
    final onInvalid = widget.onInvalid;
    if (onInvalid == null) return;
    // Mid-build (a new value from the host) the host hears it the frame
    // after, when it may rebuild.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _invalid == message) onInvalid(message);
      });
    } else {
      onInvalid(message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FieldBodyScope(
      invalid: _invalid != null,
      builder: (context) => Focus(
        canRequestFocus: false,
        skipTraversal: true,
        includeSemantics: false,
        onKeyEvent: _onKey,
        child: MaskedBody(
          controller: _controller,
          focusNode: _focus,
          mask: _shape!.mask,
          formatter: _formatter,
          ghostMask: true,
          ghostTemplate: _shape!.label,
          eager: true,
          readOnly: _disabled,
          keyboardType: TextInputType.number,
        ),
      ),
    );
  }
}

/// The locale-derived shape: the [mask] tokens, a matching ghost [label], and
/// the date-part order used to slice typed digits.
class const _DateShape({
  required final String mask,

  /// The part tokens laid over the mask, or null where a language's tokens
  /// are not as long as their parts: the mask's own blanks show instead.
  required final String? label,

  /// Empty for time-only.
  required final List<DatePart> order,
  required final bool hasTime,
}) {
  /// Per-segment `(min, max)` in mask order — the clamp bounds for
  /// [DateMaskFormatter]. Days use a flat 1–31; the real days-in-month is
  /// applied later in [parse].
  List<(int, int)> get bounds => [
    for (final p in order)
      switch (p) {
        DatePart.year => (1, 9999),
        DatePart.month => (1, 12),
        DatePart.day => (1, 31),
      },
    if (hasTime) ...[(0, 23), (0, 59)],
  ];

  static _DateShape of(
    String? locale,
    DateGranularity g,
    ({String year, String month, String day, String hour, String minute})
    tokens,
  ) {
    final hasDate = g != DateGranularity.time;
    final hasTime = g != DateGranularity.date;
    var order = <DatePart>[];
    var sep = '';
    if (hasDate) (order, sep) = dateLayoutOf(locale);

    final maskParts = [for (final p in order) '#' * p.width];
    final labelParts = [for (final p in order) _partToken(p, tokens)];
    var mask = maskParts.join(sep);
    var label = labelParts.join(sep);
    if (hasDate && hasTime) {
      mask += '  ';
      label += '  ';
    }
    if (hasTime) {
      mask += '##:##';
      label += '${tokens.hour}:${tokens.minute}';
    }
    return _DateShape(
      mask: mask,
      label: label.length == mask.length ? label : null,
      order: order,
      hasTime: hasTime,
    );
  }

  /// How many digits fill the mask.
  int get length => (order.isEmpty ? 0 : 8) + (hasTime ? 4 : 0);

  String dateDigits(DateTime d) =>
      [for (final p in order) _partValue(p, d).toString().padLeft(p.width, '0')]
          .join();

  String timeDigits(int hour, int minute) =>
      '$hour'.padLeft(2, '0') + '$minute'.padLeft(2, '0');

  String toMasked(DateTime d) => MaskFormatter.apply(
    mask,
    dateDigits(d) + (hasTime ? timeDigits(d.hour, d.minute) : ''),
  );

  /// The date that [digits] fill the mask with, or null while some are
  /// missing or when the calendar has no such day. A time-only shape puts the
  /// time on [day].
  DateTime? parse(String digits, {required DateTime day, required bool utc}) {
    if (digits.length != length) return null;
    var at = 0;
    int next(int width) => int.parse(digits.substring(at, at += width));
    final parts = {for (final p in order) p: next(p.width)};
    final hour = hasTime ? next(2) : 0;
    final minute = hasTime ? next(2) : 0;
    if (hour > 23 || minute > 59) return null;
    final y = parts[DatePart.year] ?? day.year;
    final m = parts[DatePart.month] ?? day.month;
    final d = parts[DatePart.day] ?? day.day;
    return isRealDate(y, m, d)
        ? _dateOn(y, m, d, hour, minute, utc: utc)
        : null;
  }
}

/// A [MaskFormatter] that, while typing, clamps each completed numeric segment
/// to its `(min, max)` (month `99→12`, day `99→31`) — Tier-1 of the imask-style
/// "autofix" behaviour. Those after the caret wait for the mask to be full. A
/// paste is [onPaste]'s to read.
class DateMaskFormatter(
  super.mask, {

  /// Per-segment `(min, max)` in mask order.
  required final List<(int, int)> bounds,

  /// The digits a pasted text fills the mask with, or null to refuse it. Not
  /// asked about what fills only part of the mask, a year pasted over another
  /// or '07/04' over '06/18': it goes in where it is pasted.
  required final String? Function(String text) onPaste,
  super.eager,
}) extends MaskFormatter {
  // (charStart, width, min, max) per segment, in the formatted text's columns.
  late final List<(int, int, int, int)> _segments = _segmentsFor(mask, bounds);

  static List<(int, int, int, int)> _segmentsFor(
    String mask,
    List<(int, int)> bounds,
  ) {
    final segs = <(int, int, int, int)>[];
    var i = 0, b = 0;
    while (i < mask.length) {
      if (mask[i] != '#') {
        i++;
        continue;
      }
      final start = i;
      while (i < mask.length && mask[i] == '#') {
        i++;
      }
      final (min, max) = b < bounds.length ? bounds[b] : (0, 0);
      segs.add((start, i - start, min, max));
      b++;
    }
    return segs;
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final (:text, :typed) = insertedBy(oldValue, newValue);
    if (!typed) {
      // An undo, or a part pasted over the same part, leaves a text as the
      // mask writes it: there is no paste to read.
      final written = identical(
        _clamp(super.formatEditUpdate(TextEditingValue.empty, newValue)),
        newValue,
      );
      if (written && text != newValue.text) return newValue;
      final digits = asciiDigits(text).trim();
      if (digits.length >= length || !_digits.hasMatch(digits)) {
        final whole = onPaste(text);
        if (whole == null) {
          // A date typed in part goes back in the field it was deleted from.
          return written && oldValue.text.isEmpty && !complete(text)
              ? newValue
              : oldValue;
        }
        final result = super.formatEditUpdate(
          TextEditingValue.empty,
          TextEditingValue(
            text: whole,
            selection: TextSelection.collapsed(offset: whole.length),
          ),
        );
        // A date an undo puts back keeps the selection it had.
        return result.text == newValue.text ? newValue : result;
      }
    }
    final result = super.formatEditUpdate(
      oldValue,
      _padOnSeparator(
        oldValue,
        newValue.copyWith(text: asciiDigits(newValue.text)),
      ),
    );
    // A deletion leaves the rest as it is.
    return text.isEmpty ? result : _clamp(result);
  }

  static final _digits = RegExp(r'^\d+$');

  // Typing a separator while the current segment is half-filled left-pads it, so
  // "1/1/2000" enters Jan 1 instead of running the digits together into "11/20".
  TextEditingValue _padOnSeparator(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    if (newValue.text.length != oldValue.text.length + 1) return newValue;
    final caret = newValue.selection.end;
    if (caret != newValue.text.length || caret <= 0) return newValue;
    final code = newValue.text.codeUnitAt(caret - 1);
    // A digit, not a separator.
    if (code >= 0x30 && code <= 0x39) return newValue;
    final digits = MaskFormatter.unmask(mask, oldValue.text);
    if (digits.isEmpty) return newValue;
    var acc = 0;
    for (final (_, width, _, _) in _segments) {
      if (digits.length < acc + width) {
        if (digits.length == acc) return newValue; // current segment empty
        final padded = digits.substring(acc).padLeft(width, '0');
        final next = digits.substring(0, acc) + padded;
        return TextEditingValue(
          text: next,
          selection: TextSelection.collapsed(offset: next.length),
        );
      }
      acc += width;
    }
    return newValue;
  }

  // Clamp each fully-typed segment to its (min, max), in place. While digits are
  // missing, those after the caret are not where they belong: over the month of
  // 06/15/2026, a 0 makes it 01/52/026, and a 7 then 07/15/2026.
  TextEditingValue _clamp(TextEditingValue v) {
    final chars = v.text.split('');
    final caret = v.selection.isValid ? v.selection.end : chars.length;
    final typed = chars.length < mask.length ? caret : chars.length;
    var changed = false;
    for (final (start, width, min, max) in _segments) {
      if (start + width > typed) break; // segment not fully typed yet
      final seg = chars.sublist(start, start + width).join();
      if (seg.codeUnits.any((c) => c < 0x30 || c > 0x39)) continue;
      final n = int.parse(seg).clamp(min, max);
      final padded = n.toString().padLeft(width, '0');
      if (padded != seg) {
        for (var k = 0; k < width; k++) {
          chars[start + k] = padded[k];
        }
        changed = true;
      }
    }
    return changed
        ? TextEditingValue(text: chars.join(), selection: v.selection)
        : v;
  }
}
