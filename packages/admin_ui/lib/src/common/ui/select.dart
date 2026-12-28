/// @docImport 'date_range_picker.dart';
library;

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/admin_ui_localizations.dart';
import '../../theme/sizes.dart';
import '../../theme/spacing.dart';
import '../../theme/tokens.dart';
import '../fuzzy.dart';
import 'button.dart';
import 'clear_button.dart';
import 'field_chrome.dart';
import 'input_decoration.dart';
import 'listbox.dart';
import 'popover.dart';
import 'popover_menu.dart';
import 'spinner.dart';
import 'tappable.dart';

/// How a [Select] renders.
enum SelectAppearance {
  /// A closed box that opens a popover list. The default — scales to long lists.
  dropdown,

  /// A row of pills, one per option — for a few prominent choices (2–5).
  segmented,

  /// A vertical list of radios, room for a description line each.
  radio,
}

/// One choice in a [Select]: the [value] it stands for and the [label] people
/// read. An optional [swatch] dot or leading [icon] carries status colour or
/// meaning; [description] shows under the label.
class const SelectOption<T>({
  /// The key of the row, radio or pill built for this option, to find it by
  /// in a test.
  final Key? key,
  required final T value,
  required final String label,
  final String? description,
  final IconData? icon,
  final Color? swatch,

  /// The heading this option is listed under in the dropdown, or null for
  /// none; see [Select] for the order the groups are listed in.
  final String? group,

  /// False greys the option out and refuses it, where leaving it out would
  /// hide that it exists; [description] is the place to say why. The keys
  /// pass over it. As a value already set it stays, checked: a [Select] still
  /// changes to another, a multi-choice can't untick it.
  final bool enabled = true,
});

/// Picks one value of [options]: by default a button that opens a list, or
/// a row of pills or a list of radios ([appearance]).
///
/// **The list.** The dropdown opens a listbox below the button, or above it
/// when the room below is short: at least as wide as the button, wider when
/// an option needs it, with the selected option highlighted and scrolled
/// into view. See [ListboxMenu] for its keys. A filter box tops it on a long
/// list ([searchable]); typing there filters the options by their labels,
/// fuzzily and best match first, and by their descriptions, and highlights
/// the first match. Without a box, letters jump to the option they start.
///
/// **Typing on the button.** With the button focused and the list closed, a
/// letter opens the list and goes where typing goes there: into the filter
/// box, or to the option it starts. So Tab, a few letters and Enter pick a
/// value, as in a text field that filters as you type.
///
/// **Searching.** Pass [onSearch] to fetch the options as the filter box
/// changes instead: the box always shows, with a spinner while a search
/// runs; the latest query wins; a failed search shows [errorText] with a
/// retry; and Enter while a search runs picks its first result. The picked
/// option is kept, so its label outlives the results; [labelFor] names a
/// [value] no option holds (one set before any search ran).
///
/// **Groups.** Options sharing a [SelectOption.group] are listed together in
/// the dropdown under a heading holding its label: first the options with no
/// group, under no heading, then each group where its first option stands,
/// in [options] or in [onSearch]'s results, each in the order given.
/// Filtered, the list keeps that shape: the matches with no group first,
/// then each group with a match, the groups ordered by their best match and
/// each one's matches best first, as cmdk sorts its groups. A group with no
/// match left loses its heading. A heading is not an option: the keys pass
/// over it, a click on it picks nothing, and screen readers hear it as a
/// heading. The other appearances list the options in order, ungrouped.
///
/// **Creating.** With [onCreate], text typed into the filter box that names
/// no option can become a value: a record made from a name, a person
/// invited by an email address. See there.
///
/// **Clearing.** With [clearable], a × before the chevron sets the value
/// back to null while there is one; [onChanged] then gets null, so `T` is
/// nullable: `Select<String?>`.
///
/// **State.** A null [onChanged], or [readOnly], shows the value read-only:
/// focusable at full contrast, with no chevron or clear, never opening.
/// [enabled] false, or a disabled [FieldStateScope], disables it, and an
/// invalid one draws the error outline. [SelectOption.enabled] false
/// disables one option.
class const Select<T>({
  super.key,

  /// The options; the ones the list starts from with [onSearch], which may
  /// leave them empty.
  final List<SelectOption<T>> options = const [],

  /// The selected value; null selects none.
  final T? value,

  /// Called with the value picked, or null when cleared; see [Select].
  final ValueChanged<T>? onChanged,
  final SelectAppearance appearance = SelectAppearance.dropdown,

  /// The dropdown's placeholder while nothing is selected; the localized
  /// "Select…" when null.
  final String? hint,

  /// Whether the dropdown's list has a filter box: null shows one past 12
  /// options. [onSearch] and [onCreate] always show it.
  final bool? searchable,

  /// The filter box's placeholder; "Filter…", "Search…" with [onSearch] or
  /// "Filter or add…" with [onCreate], in the app's language, when null.
  final String? searchHint,

  /// Fetches the options matching what is typed in the filter box,
  /// replacing the local filter; see [Select].
  final Future<List<SelectOption<T>>> Function(String query)? onSearch,

  /// The label of a [value] found neither in [options] nor among the options
  /// picked or fetched so far — needed when [onSearch] is the only source.
  final String Function(T value)? labelFor,

  /// Shows a × that clears the selection back to null while there is one;
  /// `T` must then be nullable.
  final bool clearable = false,

  /// Fixed width; null stretches to the parent's constraints.
  final double? width,

  /// The dropdown button's height and type.
  final ControlSize size = ControlSize.medium,

  /// False disables it; see [Select].
  final bool enabled = true,

  /// Shows the value without changing it; see [Select].
  final bool readOnly = false,

  /// The dropdown button's focus.
  final FocusNode? focusNode,

  /// Focuses the dropdown button as it is first built.
  final bool autofocus = false,

  /// The dropdown button's accessible name, read ahead of its value. When
  /// null, a field label around it names it, or else what it shows does.
  final String? semanticLabel,

  /// Shown when nothing matches: the localized "No matches" when null, or
  /// "No results" for an [onSearch].
  final String? emptyText,

  /// Shown when [onSearch] fails, beside a retry; the localized "Couldn’t
  /// load results" when null.
  final String? errorText,

  /// Makes a value of text typed into the filter box that no option is
  /// labelled, and returns its option, or null to add nothing. The box
  /// shows.
  ///
  /// While such text is typed, and [canCreate] accepts it, the list ends in
  /// an option that creates it, [createLabel]: after the matches, or alone
  /// and highlighted when nothing matches, so Enter creates it. Picking it
  /// calls this with the text, trimmed; meanwhile the row turns to a
  /// spinner, no row takes a pick, and the button shows the text and a
  /// spinner of its own, for a dialog this opens closes the list. The
  /// option returned is then picked: [onChanged] gets its value and the
  /// button shows its label, which it keeps as it keeps a searched option's.
  /// Null leaves the list as it was. A throw turns the row into the failure,
  /// highlighted, reopening the list on the text if it closed: picking it
  /// tries again. Only [SelectAppearance.dropdown] takes it.
  final Future<SelectOption<T>?> Function(String text)? onCreate,

  /// Whether [onCreate] can make a value of [text], trimmed: an email
  /// address, say. Null accepts any.
  final bool Function(String text)? canCreate,

  /// The creating option's label for [text]; "Create “text”" in the app's
  /// language when null.
  final String Function(String text)? createLabel,
}) extends StatelessWidget {
  static const _searchThreshold = 12;

  @override
  Widget build(BuildContext context) {
    assert(
      !clearable || null is T,
      'A clearable Select hands onChanged null, so its type is nullable: '
      'Select<$T?>.',
    );
    final Widget body = switch (appearance) {
      SelectAppearance.dropdown => _Dropdown<T>(select: this),
      SelectAppearance.segmented => _Segmented<T>(select: this),
      SelectAppearance.radio => _RadioList<T>(select: this),
    };
    return FieldStateScope(
      enabled: enabled,
      readOnly: readOnly || onChanged == null,
      invalid: FieldStateScope.of(context).invalid,
      child: width == null ? body : SizedBox(width: width, child: body),
    );
  }
}

/// A leading status dot or icon, sized to sit inline with a label.
class const Glyph({
  super.key,
  required final SelectOption<Object?> option,
  required final Color color,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    if (option.icon != null) {
      return Icon(option.icon, size: context.sizes.fieldIcon, color: color);
    }
    return Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(color: option.swatch, shape: BoxShape.circle),
    );
  }
}

bool _hasGlyph(SelectOption<Object?> option) =>
    option.icon != null || option.swatch != null;

class const _Dropdown<T>({super.key, required final Select<T> select})
    extends StatefulWidget {
  @override
  State<_Dropdown<T>> createState() => _DropdownState<T>();
}

class _DropdownState<T> extends State<_Dropdown<T>> {
  final _listbox = ListboxController();
  final _filter = TextEditingController();
  FocusNode? _ownFocus;
  PopoverController? _popover;

  /// The open list's own context, to close it as a pick does.
  BuildContext? _menu;

  bool _open = false;
  bool _editable = true;

  /// The filter box's text.
  String _query = '';

  /// The options listed, grouped: the filtered options, or the last search's.
  List<SelectOption<T>> _results = const [];

  /// The last option picked here, so its label outlives the search results.
  SelectOption<T>? _picked;

  int _searchId = 0;
  bool _loading = false;
  bool _failed = false;

  /// Enter pressed while a search was in flight: picks its first result.
  bool _pendingEnter = false;

  /// A character typed on the closed button, for the list it opens.
  String? _typed;

  /// The text the list offers to add, after [_results], or null.
  String? _offered;

  /// The text [Select.onCreate] is making a value of.
  String? _creating;

  /// The text [Select.onCreate] last failed on, until the user types or the
  /// list closes.
  String? _createFailed;

  Select<T> get _select => widget.select;

  FocusNode get _focus =>
      _select.focusNode ?? (_ownFocus ??= FocusNode(debugLabel: 'Select'));

  bool get _searchable =>
      _select.onSearch != null ||
      _select.onCreate != null ||
      (_select.searchable ?? _select.options.length > Select._searchThreshold);

  @override
  void didUpdateWidget(_Dropdown<T> old) {
    super.didUpdateWidget(old);
    if (!_open) return;
    // A parent rebuilding with an equal list, written inline, changes nothing.
    if (_select.onSearch == null &&
        !_sameOptions(_select.options, old.select.options)) {
      _replaceOptions();
    } else {
      _update();
    }
  }

  bool _sameOptions(List<SelectOption<T>> a, List<SelectOption<T>> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      final x = a[i], y = b[i];
      if (x.value != y.value ||
          x.label != y.label ||
          x.description != y.description ||
          x.icon != y.icon ||
          x.swatch != y.swatch ||
          x.group != y.group ||
          x.enabled != y.enabled) {
        return false;
      }
    }
    return true;
  }

  @override
  void dispose() {
    _searchId++;
    _listbox.dispose();
    _filter.dispose();
    _ownFocus?.dispose();
    super.dispose();
  }

  /// The option the button shows: the selected one, wherever it is known.
  SelectOption<T>? get _selected {
    final value = _select.value;
    if (value == null) return null;
    for (final o in _select.options) {
      if (o.value == value) return o;
    }
    final picked = _picked;
    if (picked != null && picked.value == value) return picked;
    final named = _select.labelFor?.call(value);
    if (named != null) return SelectOption(value: value, label: named);
    for (final o in _results) {
      if (o.value == value) return o;
    }
    return null;
  }

  void _onOpenChanged(bool open) {
    if (!mounted) return;
    if (!open) {
      // A search still in flight answers nothing now.
      _searchId++;
      _pendingEnter = false;
      setState(() {
        _open = false;
        _loading = false;
        _failed = false;
        _createFailed = null;
      });
      return;
    }
    _open = true;
    final typed = _typed;
    _typed = null;
    // A creation opens on its text: one still being made, or one that
    // failed while the list was closed.
    final text =
        _creating ?? _createFailed ?? (_searchable ? typed : null) ?? '';
    _filter.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    _query = text;
    _refresh();
    if (typed != null && !_searchable) _listbox.typeahead(typed);
  }

  void _onFilter(String query) {
    _createFailed = null;
    _pendingEnter = false;
    setState(() => _query = query);
    _refresh();
  }

  /// Fills the list for the filter's text.
  void _refresh() {
    if (_select.onSearch != null) {
      _search(_query);
    } else {
      _show(_filterLocal(_query));
    }
  }

  /// Lists [options], the highlight on the selected one, or on the first
  /// match once filtering, or on a failed creation.
  void _show(List<SelectOption<T>> options) {
    final results = _grouped(options);
    final offered = _offerFor(results);
    setState(() {
      _results = results;
      _offered = offered;
      _failed = false;
    });
    final failed = offered != null && offered == _createFailed;
    _listbox.reset(
      _itemCount,
      selected: _selectedIndex,
      highlight: failed ? results.length : (_query.isEmpty ? null : 0),
      labelOf: _itemLabel,
      enabledOf: _enabledOf,
    );
  }

  /// Hands the listbox the options as they are, keeping its highlight.
  void _update() {
    _listbox.update(
      _itemCount,
      selected: _selectedIndex,
      labelOf: _itemLabel,
      enabledOf: _enabledOf,
    );
  }

  /// Shows new [Select.options] in the open list, keeping the highlight on
  /// the option it was on while that one is still listed.
  void _replaceOptions() {
    final at = _listbox.highlighted;
    final highlighted = at != null && at < _results.length
        ? _results[at]
        : null;
    final filtered = _filterLocal(_query);
    final results = _grouped(filtered);
    final kept = highlighted == null
        ? -1
        : results.indexWhere((o) => o.value == highlighted.value);
    if (kept < 0) return _show(filtered);
    setState(() {
      _results = results;
      _offered = _offerFor(results);
    });
    _update();
    _listbox.highlight(kept, keyboard: _listbox.highlightFromKeyboard);
  }

  int? get _selectedIndex {
    final value = _select.value;
    if (value == null) return null;
    final at = _results.indexWhere((o) => o.value == value);
    return at < 0 ? null : at;
  }

  /// The text the creating row stands for: the one being made, else the
  /// one offered.
  String? get _createText => _creating ?? _offered;

  /// The options listed, and the one that creates the typed text.
  int get _itemCount => _results.length + (_createText == null ? 0 : 1);

  String _itemLabel(int index) => index < _results.length
      ? _results[index].label
      : ListboxCreateOption.labelOf(
          context,
          _createText!,
          label: _select.createLabel?.call(_createText!),
          failed: _createText == _createFailed,
        );

  /// While a value is made, no row takes a pick.
  bool _enabledOf(int index) =>
      _creating == null &&
      (index >= _results.length || _results[index].enabled);

  /// The filter's text, trimmed, when [Select.onCreate] can make a value of
  /// it: no option listed or given is labelled so, letter case aside.
  String? _offerFor(List<SelectOption<T>> results) {
    if (_select.onCreate == null) return null;
    final text = _query.trim();
    if (text.isEmpty) return null;
    final lower = text.toLowerCase();
    bool named(SelectOption<T> o) => o.label.toLowerCase() == lower;
    if (results.any(named) || _select.options.any(named)) return null;
    if (!(_select.canCreate?.call(text) ?? true)) return null;
    return text;
  }

  /// The options matching [query]: by label, fuzzily and best first, then
  /// by description, each in the order given.
  List<SelectOption<T>> _filterLocal(String query) {
    final options = _select.options;
    if (query.isEmpty) return options;
    final lower = query.toLowerCase();
    final scored = <(int, int)>[];
    for (var i = 0; i < options.length; i++) {
      final o = options[i];
      final score =
          fuzzyMatch(query, o.label)?.score ??
          ((o.description?.toLowerCase().contains(lower) ?? false) ? 0 : null);
      if (score != null) scored.add((score, i));
    }
    scored.sort((a, b) => a.$1 != b.$1 ? b.$1.compareTo(a.$1) : a.$2 - b.$2);
    return [for (final (_, i) in scored) options[i]];
  }

  /// [options] with each group's listed together where the group first
  /// appears, after the options with no group.
  List<SelectOption<T>> _grouped(List<SelectOption<T>> options) {
    if (options.every((o) => o.group == null)) return options;
    final groups = <String?, List<SelectOption<T>>>{null: []};
    for (final o in options) {
      (groups[o.group] ??= []).add(o);
    }
    return [for (final group in groups.values) ...group];
  }

  Future<void> _search(String query) async {
    final id = ++_searchId;
    setState(() {
      _loading = true;
      _failed = false;
    });
    if (_offered != null) {
      // The offer was the last text's: none until this one's results.
      setState(() => _offered = null);
      _update();
    }
    List<SelectOption<T>> results;
    try {
      results = await _select.onSearch!(query);
    } catch (_) {
      if (!mounted || id != _searchId) return;
      setState(() {
        _loading = false;
        _failed = true;
        _results = const [];
        _pendingEnter = false;
      });
      _listbox.reset(0);
      return;
    }
    if (!mounted || id != _searchId) return;
    setState(() => _loading = false);
    _show(results);
    if (_pendingEnter) {
      _pendingEnter = false;
      if (!_open) return;
      for (var i = 0; i < _itemCount; i++) {
        if (_enabledOf(i)) return _activate(i);
      }
    }
  }

  void _activate(int index) {
    if (index < _results.length) {
      _pick(_results[index]);
    } else if (_createText case final text?) {
      _create(text);
    }
  }

  void _pick(SelectOption<T> option) {
    _picked = option;
    _pendingEnter = false;
    final menu = _menu;
    // Focus goes back to the button, not to whatever held it before the
    // list opened.
    if (_open && menu != null && menu.mounted) {
      Popover.dismiss(menu);
    } else if (!_focus.hasFocus) {
      _focus.requestFocus();
    }
    _select.onChanged?.call(option.value);
  }

  /// Makes a value of [text], the list staying open on its row and the
  /// button on the text until the value comes.
  Future<void> _create(String text) async {
    final create = _select.onCreate;
    if (create == null || _creating != null) return;
    _pendingEnter = false;
    setState(() {
      _creating = text;
      _createFailed = null;
    });
    if (_open) _update();
    final SelectOption<T>? option;
    try {
      option = await create(text);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _creating = null;
        _createFailed = text;
      });
      if (_open) {
        _show(_results);
      } else {
        // A dialog it opened closed the list: back to the button, on it.
        _focus.requestFocus();
        _popover?.open();
      }
      return;
    }
    if (!mounted) return;
    setState(() => _creating = null);
    if (option != null) return _pick(option);
    if (_open) _show(_results);
  }

  void _clear() {
    _picked = null;
    _select.onChanged?.call(null as T);
    _focus.requestFocus();
  }

  /// Enter while a search runs waits for its results; on a failed one it
  /// searches again.
  KeyEventResult _onMenuKey(FocusNode node, KeyEvent event) {
    final key = event.logicalKey;
    if (key != LogicalKeyboardKey.enter &&
        key != LogicalKeyboardKey.numpadEnter) {
      return KeyEventResult.ignored;
    }
    if (_loading) {
      if (event is KeyDownEvent) _pendingEnter = true;
      return KeyEventResult.handled;
    }
    if (_failed) {
      if (event is KeyDownEvent) _refresh();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// A letter typed on the focused, closed button opens the list on it; one
  /// typed before the list takes the focus goes there too.
  KeyEventResult _onButtonKey(FocusNode node, KeyEvent event) {
    if ((event is! KeyDownEvent && event is! KeyRepeatEvent) ||
        !_editable ||
        _creating != null ||
        !_focus.hasPrimaryFocus) {
      return KeyEventResult.ignored;
    }
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isControlPressed ||
        keyboard.isMetaPressed ||
        keyboard.isAltPressed) {
      return KeyEventResult.ignored;
    }
    final char = event.character;
    if (char == null ||
        char.length != 1 ||
        char.trim().isEmpty ||
        char.codeUnitAt(0) < 0x20 ||
        char.codeUnitAt(0) == 0x7f) {
      return KeyEventResult.ignored;
    }
    if (!_open) {
      _typed = char;
      _popover?.open();
    } else if (_searchable) {
      final text = _filter.text + char;
      _filter.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
      _onFilter(text);
    } else {
      _listbox.typeahead(char);
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final state = FieldStateScope.of(context);
    final editable = state.enabled && !state.readOnly;
    if (editable != _editable) {
      _editable = editable;
      if (!editable && _open) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _popover?.close());
      }
    }
    return Popover(
      side: PopoverSide.bottom,
      align: PopoverAlign.start,
      autofocus: false,
      closeOnFocusOut: true,
      onOpenChanged: _onOpenChanged,
      anchor: _button,
      content: _list,
    );
  }

  Widget _button(BuildContext context, PopoverController controller) {
    _popover = controller;
    final selected = _selected;
    final creating = _creating;
    final size = _select.size;
    final Widget? trailing;
    if (creating != null) {
      trailing = Spinner(size: context.sizes.fieldIcon, announce: false);
    } else if (_select.clearable && _select.value != null) {
      trailing = ClearButton(
        onPressed: _clear,
        label: context.adminL10n.clearSelection,
      );
    } else {
      trailing = null;
    }
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      onKeyEvent: _onButtonKey,
      child: FieldTrigger(
        controller: controller,
        focusNode: _focus,
        autofocus: _select.autofocus,
        size: size,
        semanticLabel: _select.semanticLabel,
        chevron: creating == null,
        trailing: trailing,
        // Built under the trigger's own state, so the text dims with it.
        child: Builder(
          builder: (context) {
            final colors = context.colors;
            final sizes = context.sizes;
            final enabled = FieldStateScope.of(context).enabled;
            final style = fieldTextStyle(context, size: size);
            return Row(
              children: [
                if (creating == null &&
                    selected != null &&
                    _hasGlyph(selected)) ...[
                  SizedBox.square(
                    dimension: sizes.fieldIcon,
                    child: Center(
                      child: Glyph(
                        option: selected,
                        color: enabled
                            ? colors.foregroundSecondary
                            : colors.foregroundSubtle,
                      ),
                    ),
                  ),
                  Gap(sizes.fieldIconGap),
                ],
                Expanded(
                  child: Text(
                    creating ??
                        selected?.label ??
                        _select.hint ??
                        context.adminL10n.selectPlaceholder,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: creating != null || selected != null
                        ? style
                        : style.copyWith(
                            color: enabled
                                ? colors.placeholder
                                : colors.foregroundSubtle,
                          ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _list(BuildContext context, PopoverController controller) {
    _menu = context;
    final l10n = context.adminL10n;
    final searchable = _searchable;
    final search = _select.onSearch != null;
    final results = _results;
    final createText = _createText;
    final value = _select.value;
    final Widget? message;
    if (_failed) {
      message = _ErrorRow(
        text: _select.errorText ?? l10n.inputs.couldNotLoadResults,
        onRetry: _refresh,
      );
    } else if (_itemCount == 0 && _loading) {
      message = const _LoadingRow();
    } else {
      message = null;
    }
    return ListboxMenu(
      controller: _listbox,
      anchorWidth: controller.anchorWidth,
      itemCount: _failed ? 0 : _itemCount,
      // A pick closes the list itself; the creating row keeps it open until
      // the value comes.
      closeOnSelect: false,
      onSelect: _activate,
      optionsWidth: search
          ? null
          : (context) => _select.options.fold<double>(
              0,
              (widest, o) => math.max(
                widest,
                ListboxOption.widthOf(
                  context,
                  label: o.label,
                  description: o.description,
                  leading: _hasGlyph(o) ? context.sizes.fieldIcon : 0,
                ),
              ),
            ),
      onFilterChanged: searchable ? _onFilter : null,
      filterController: _filter,
      filterHint:
          _select.searchHint ??
          (_select.onCreate != null
              ? l10n.fields.filterOrAdd
              : (search ? l10n.searchPlaceholder : null)),
      filterSuffix: _loading
          ? Spinner(size: context.sizes.fieldIcon, announce: false)
          : null,
      emptyText: _select.emptyText ?? (search ? l10n.noResults : null),
      message: message,
      groupOf: (i) => i < results.length ? results[i].group : null,
      onKeyEvent: _onMenuKey,
      footer: searchable && !search && _query.isNotEmpty
          ? l10n.countOf(results.length, _select.options.length)
          : null,
      itemBuilder: (context, i) {
        if (i == results.length) {
          final text = createText!;
          return ListboxCreateOption(
            controller: _listbox,
            index: i,
            text: text,
            label: _select.createLabel?.call(text),
            busy: text == _creating,
            failed: text == _createFailed,
            onTap: () => _create(text),
          );
        }
        final o = results[i];
        return ListboxOption(
          key: o.key,
          controller: _listbox,
          index: i,
          label: o.label,
          description: o.description,
          leading: _hasGlyph(o)
              ? Glyph(
                  option: o,
                  color: o.enabled
                      ? context.colors.foregroundSecondary
                      : context.colors.foregroundSubtle,
                )
              : null,
          selected: value != null && o.value == value,
          enabled: _enabledOf(i),
          onTap: () => _pick(o),
        );
      },
    );
  }
}

class const _LoadingRow() extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return _MessageRow(
      leading: Spinner(size: context.sizes.fieldIcon, announce: false),
      text: context.adminL10n.searching,
    );
  }
}

class const _MessageRow({
  final Widget? leading,
  required final String text,
  final Widget? trailing,
  final Color? color,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final sizes = context.sizes;
    // As tall as one option in the list's padding.
    final inset = PopoverMenuSurface.rowInset(context);
    return Container(
      constraints: BoxConstraints(minHeight: sizes.medium + 2 * inset),
      padding: EdgeInsets.symmetric(
        horizontal: sizes.fieldPaddingX,
        vertical: inset,
      ),
      child: Row(
        children: [
          if (leading != null) ...[leading!, Gap(sizes.fieldIconGap)],
          Expanded(
            child: Text(
              text,
              style: context.type.fieldText.copyWith(
                color: color ?? context.colors.foregroundMuted,
              ),
            ),
          ),
          if (trailing != null) ...[Gap(sizes.fieldIconGap), trailing!],
        ],
      ),
    );
  }
}

class const _ErrorRow({
  required final String text,
  required final VoidCallback onRetry,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      container: true,
      liveRegion: true,
      child: _MessageRow(
        leading: Icon(
          context.icons.error,
          size: context.sizes.fieldIcon,
          color: colors.dangerText,
        ),
        text: text,
        color: colors.foregroundSecondary,
        trailing: Button(
          context.adminL10n.retry,
          onPressed: onRetry,
          size: ControlSize.small,
          variant: ButtonVariant.ghost,
        ),
      ),
    );
  }
}

/// The padding of a pill or card option: [horizontal] at the sides, one
/// line of field text centred in the medium control height, less the extra
/// width of a selected option's thicker [border] so the content never moves.
EdgeInsets _optionPadding(
  BuildContext context, {
  required double border,
  required double horizontal,
}) {
  final type = context.type.fieldText;
  final rest = context.stroke.control;
  final line = type.fontSize! * type.height!;
  final vertical = math.max(0.0, (context.sizes.medium - 2 * rest - line) / 2);
  return EdgeInsets.symmetric(
    horizontal: horizontal - (border - rest),
    vertical: vertical - (border - rest),
  );
}

class const _Segmented<T>({super.key, required final Select<T> select})
    extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final state = FieldStateScope.of(context);
    return Wrap(
      spacing: AdminSpacing.md,
      runSpacing: AdminSpacing.md,
      children: [for (final o in select.options) _pill(context, o, state)],
    );
  }

  Widget _pill(BuildContext context, SelectOption<T> o, FieldState field) {
    final state = field.merge(enabled: o.enabled || field.readOnly);
    final colors = context.colors;
    final editable = state.enabled && !state.readOnly;
    final value = select.value;
    final selected = value != null && o.value == value;
    final border = selected
        ? context.stroke.controlStrong
        : context.stroke.control;
    final Color fg;
    if (!state.enabled) {
      fg = colors.foregroundSubtle;
    } else {
      fg = selected ? colors.primaryText : colors.foregroundMuted;
    }
    return Tappable(
      key: o.key,
      onTap: editable
          ? () {
              if (!selected) select.onChanged!(o.value);
            }
          : null,
      selected: selected,
      focusRadius: context.radii.radius,
      child: Container(
        constraints: BoxConstraints(minHeight: context.sizes.medium),
        padding: _optionPadding(
          context,
          border: border,
          horizontal: context.sizes.medium / 2 - 4,
        ),
        decoration: BoxDecoration(
          color: !state.enabled
              ? state.fillColor(colors)
              : (selected ? colors.primarySubtle : colors.surface),
          borderRadius: BorderRadius.circular(context.radii.radius),
          border: Border.all(
            color: selected && state.enabled ? colors.primary : colors.border,
            width: border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_hasGlyph(o)) ...[
              Glyph(
                option: o,
                color: !state.enabled
                    ? colors.foregroundSubtle
                    : (selected
                          ? colors.primaryText
                          : colors.foregroundSecondary),
              ),
              const Gap(AdminSpacing.md),
            ],
            Text(
              o.label,
              style: context.type
                  .weighted(context.type.fieldText, FontWeight.w500)
                  .copyWith(color: fg),
            ),
          ],
        ),
      ),
    );
  }
}

/// One Tab stop for the group, on the checked option (the first enabled when
/// none is): the arrow keys move focus and the check between enabled options,
/// like a native radio group.
class const _RadioList<T>({super.key, required final Select<T> select})
    extends StatefulWidget {
  @override
  State<_RadioList<T>> createState() => _RadioListState<T>();
}

class _RadioListState<T> extends State<_RadioList<T>> {
  final _nodes = <FocusNode>[];

  List<SelectOption<T>> get _options => widget.select.options;

  bool _isChecked(SelectOption<T> option) {
    final value = widget.select.value;
    return value != null && option.value == value;
  }

  int get _tabStop {
    final checked = _options.indexWhere((o) => o.enabled && _isChecked(o));
    return checked < 0 ? _options.indexWhere((o) => o.enabled) : checked;
  }

  @override
  void dispose() {
    for (final node in _nodes) {
      node.dispose();
    }
    super.dispose();
  }

  void _syncNodes() {
    while (_nodes.length < _options.length) {
      _nodes.add(FocusNode(debugLabel: 'radio ${_nodes.length}'));
    }
    while (_nodes.length > _options.length) {
      _nodes.removeLast().dispose();
    }
    final stop = _tabStop;
    for (var i = 0; i < _nodes.length; i++) {
      _nodes[i].skipTraversal = i != stop;
    }
  }

  void _move(int delta, {required bool editable}) {
    if (!editable || _options.isEmpty) return;
    final current = _nodes.indexWhere((n) => n.hasFocus);
    if (current < 0) return;
    var next = current;
    do {
      next = (next + delta) % _options.length;
    } while (next != current && !_options[next].enabled);
    if (next == current) return;
    _nodes[next].requestFocus();
    widget.select.onChanged!(_options[next].value);
  }

  @override
  Widget build(BuildContext context) {
    _syncNodes();
    final state = FieldStateScope.of(context);
    final editable = state.enabled && !state.readOnly;
    // Left and right follow the reading direction, as in a native group.
    final forward = Directionality.of(context) == TextDirection.rtl ? -1 : 1;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
            _move(1, editable: editable),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
            _move(forward, editable: editable),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
            _move(-1, editable: editable),
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
            _move(-forward, editable: editable),
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < _options.length; i++) ...[
            if (i > 0) const Gap(AdminSpacing.md),
            _row(context, _options[i], _nodes[i], state),
          ],
        ],
      ),
    );
  }

  Widget _row(
    BuildContext context,
    SelectOption<T> o,
    FocusNode node,
    FieldState field,
  ) {
    final state = field.merge(enabled: o.enabled || field.readOnly);
    final colors = context.colors;
    final sizes = context.sizes;
    final editable = state.enabled && !state.readOnly;
    final selected = _isChecked(o);
    final border = selected
        ? context.stroke.controlStrong
        : context.stroke.control;
    final line = context.type.fieldText;
    return Tappable(
      key: o.key,
      onTap: editable
          ? () {
              if (!selected) widget.select.onChanged!(o.value);
            }
          : null,
      focusNode: node,
      focusRadius: context.radii.radius,
      checked: selected,
      inMutuallyExclusiveGroup: true,
      child: Container(
        constraints: BoxConstraints(minHeight: sizes.medium),
        padding: _optionPadding(
          context,
          border: border,
          horizontal: sizes.fieldPaddingX,
        ),
        decoration: BoxDecoration(
          color: !state.enabled
              ? state.fillColor(colors)
              : (selected ? colors.primaryFaint : colors.surface),
          borderRadius: BorderRadius.circular(context.radii.radius),
          border: Border.all(
            color: selected && state.enabled ? colors.primary : colors.border,
            width: border,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: line.fontSize! * line.height!,
              child: Center(child: _radio(context, selected, state)),
            ),
            Gap(sizes.fieldIconGap),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (_hasGlyph(o)) ...[
                        Glyph(
                          option: o,
                          color: state.enabled
                              ? colors.foregroundSecondary
                              : colors.foregroundSubtle,
                        ),
                        const Gap(AdminSpacing.md),
                      ],
                      Flexible(
                        child: Text(
                          o.label,
                          style: context.type
                              .weighted(
                                line,
                                selected ? FontWeight.w600 : FontWeight.w500,
                              )
                              .copyWith(
                                color: !state.enabled
                                    ? colors.foregroundSubtle
                                    : (selected
                                          ? colors.primaryText
                                          : colors.foreground),
                              ),
                        ),
                      ),
                    ],
                  ),
                  if (o.description != null)
                    Text(
                      o.description!,
                      style: context.type.caption.copyWith(
                        color: !state.enabled
                            ? colors.foregroundSubtle
                            : selected
                            ? colors.foregroundMutedOnTint
                            : colors.foregroundMuted,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _radio(BuildContext context, bool selected, FieldState state) {
    final colors = context.colors;
    final color = !state.enabled
        ? colors.foregroundFaint
        : (selected ? colors.controlAccent : colors.controlBorder);
    return Container(
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: color, width: selected ? 5 : 1.5),
      ),
    );
  }
}
