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
import 'labeled_field.dart';
import 'listbox.dart';
import 'popover.dart';
import 'popover_menu.dart';
import 'spinner.dart';

/// One choice in a [Combobox].
class ComboboxOption<T> {
  final T value;
  final String label;
  final String? description;
  final IconData? icon;

  /// The heading this option is listed under, or null for none; see
  /// [Combobox] for the order the groups are listed in.
  final String? group;

  /// The key of the row built for this option, to find it by in a test.
  final Key? key;

  const ComboboxOption(
    this.value,
    this.label, {
    this.key,
    this.description,
    this.icon,
    this.group,
  });
}

/// A searchable single-select: a text field that filters [options] into a
/// dropdown as you type.
///
/// By default it filters [options] locally (fuzzy). Pass [onSearch] to fetch
/// matches asynchronously instead — the View stays pure; the Screen wires the
/// callback to a fetcher. The picked option is kept, so its label survives a
/// search that no longer returns it; [labelFor] names a [value] the widget
/// has never seen (one set before any search ran).
///
/// **Keyboard.** Focus stays in the field while the list is open (the
/// active-descendant pattern of a [ListboxController]). Typing, a click,
/// ArrowDown or Alt+ArrowDown open the list — tabbing in does not. The list
/// opens on every option with the selected one highlighted and scrolled into
/// view; typing filters it and highlights the first match. ArrowUp/ArrowDown,
/// Home/End and PageUp/PageDown move the highlight, Enter picks it (while a
/// search is in flight Enter waits for its results and picks the first),
/// Escape or Alt+ArrowUp close the list and restore the selected label, and
/// focus leaving the field closes it too. After a pick focus stays in the
/// field.
///
/// **Groups.** Options sharing a [ComboboxOption.group] are listed together
/// under a heading holding its label: first the options with no group, under
/// no heading, then each group where its first option stands, in [options]
/// or in [onSearch]'s results, each in the order given. Typed into, the
/// local filter keeps that shape: the matches with no group first, then each
/// group with a match, the groups ordered by their best match and each one's
/// matches best first, as cmdk sorts its groups. A group with no match left
/// loses its heading. A heading is not an option: the keys pass over it, a
/// click on it picks nothing, and screen readers hear it as a heading.
///
/// **Creating.** With [onCreate], text that names no option can become a
/// value: a record made from a name, a person invited by an email address.
/// See there.
///
/// **State.** A null [onChanged], or [readOnly], shows the value read-only:
/// focusable and selectable at full contrast, with no chevron or clear, never
/// opening. [enabled] false — or a disabled [FieldStateScope] — disables it.
/// An invalid [FieldStateScope] draws the error outline.
///
/// The dropdown is at least as wide as the field, opens below it or above
/// when the room below is short, and stays on screen, aligned to the field's
/// start edge.
class Combobox<T> extends StatefulWidget {
  final List<ComboboxOption<T>> options;
  final T? value;
  final ValueChanged<T?>? onChanged;

  /// The placeholder; the localized "Select…" when null.
  final String? hint;

  /// Shows a × that clears the selection back to null while there is one,
  /// just before the chevron — on by default, as on a [DateRangePicker].
  final bool clearable;

  /// Fixed width; null stretches to the parent's constraints.
  final double? width;

  /// Async matcher. When set, replaces local filtering and shows a spinner in
  /// the field while in flight. Latest query wins (out-of-order responses are
  /// dropped); a failed search shows [errorText] with a retry.
  final Future<List<ComboboxOption<T>>> Function(String query)? onSearch;

  /// The label of a [value] found neither in [options] nor among the options
  /// picked or fetched so far — needed when [onSearch] is the only source.
  final String Function(T value)? labelFor;

  /// Shown when nothing matches: the localized "No matches" when null, or
  /// "No results" for an [onSearch].
  final String? emptyText;

  /// Shown when [onSearch] fails, beside a retry; the localized "Couldn’t
  /// load results" when null.
  final String? errorText;

  final ControlSize size;

  /// False disables the field; see [Combobox].
  final bool enabled;

  /// Shows the value without editing it; see [Combobox].
  final bool readOnly;

  final FocusNode? focusNode;
  final bool autofocus;

  /// The field's accessible name. When null, a [LabeledField] around the
  /// combobox names it, or else the [hint] does.
  final String? semanticLabel;

  /// Makes a value of typed text that no option is labelled, and returns
  /// its option, or null to add nothing.
  ///
  /// While the user has typed such text, and [canCreate] accepts it, the
  /// list ends in an option that creates it, [createLabel]: after the
  /// matches, or alone and highlighted when nothing matches, so Enter
  /// creates it. Picking it calls this with the text, trimmed. Meanwhile the
  /// option turns to a spinner, no option takes a pick, and the field holds
  /// the text, read-only, with a spinner of its own, for a dialog this
  /// opens takes the focus and closes the list. The option returned is then
  /// picked: [onChanged] gets its value and the field shows its label, which
  /// it keeps as it keeps a searched option's. Null leaves the list as it
  /// was, or puts the selected label back once it closed. A throw turns the
  /// option into the failure, highlighted, reopening the list on the text
  /// if it closed: picking it tries again.
  final Future<ComboboxOption<T>?> Function(String text)? onCreate;

  /// Whether [onCreate] can make a value of [text], trimmed: an email
  /// address, say. Null accepts any.
  final bool Function(String text)? canCreate;

  /// The creating option's label for [text]; "Create “text”" in the app's
  /// language when null.
  final String Function(String text)? createLabel;

  const Combobox({
    super.key,
    this.options = const [],
    required this.value,
    required this.onChanged,
    this.hint,
    this.clearable = true,
    this.width,
    this.onSearch,
    this.labelFor,
    this.emptyText,
    this.errorText,
    this.size = ControlSize.medium,
    this.enabled = true,
    this.readOnly = false,
    this.focusNode,
    this.autofocus = false,
    this.semanticLabel,
    this.onCreate,
    this.canCreate,
    this.createLabel,
  });

  @override
  State<Combobox<T>> createState() => _ComboboxState<T>();
}

class _ComboboxState<T> extends State<Combobox<T>> {
  /// Keeps the plain arrows moving the caret: the popover's anchor maps them
  /// to menu traversal.
  static const _caretShortcuts = <ShortcutActivator, Intent>{
    SingleActivator(
      LogicalKeyboardKey.arrowLeft,
    ): ExtendSelectionByCharacterIntent(
      forward: false,
      collapseSelection: true,
    ),
    SingleActivator(
      LogicalKeyboardKey.arrowRight,
    ): ExtendSelectionByCharacterIntent(
      forward: true,
      collapseSelection: true,
    ),
  };

  final _controller = TextEditingController();
  late final _listbox = ListboxController(onActivate: _pickAt);
  FocusNode? _ownFocus;
  PopoverController? _popover;

  bool _open = false;
  bool _editable = true;
  List<ComboboxOption<T>> _results = const [];

  /// The last option picked here, so its label outlives the search results.
  ComboboxOption<T>? _picked;

  /// The text as last seen, so a selection or composing change is no edit.
  String _lastText = '';

  /// Whether the user has typed since the list opened.
  bool _dirty = false;

  int _searchId = 0;
  bool _loading = false;
  bool _failed = false;

  /// Enter pressed while a search was in flight: picks its first result.
  bool _pendingEnter = false;

  /// The pointers down in the open list.
  final _presses = <int>{};

  /// The text the list offers to add, after [_results], or null.
  String? _offered;

  /// The text [Combobox.onCreate] is making a value of.
  String? _creating;

  /// The text [Combobox.onCreate] last failed on, until the user types.
  String? _createFailed;

  FocusNode get _focus =>
      widget.focusNode ?? (_ownFocus ??= FocusNode(debugLabel: 'Combobox'));

  @override
  void initState() {
    super.initState();
    _setText(_labelOf(widget.value));
    _controller.addListener(_onText);
    _focus.addListener(_onFocus);
  }

  @override
  void didUpdateWidget(Combobox<T> old) {
    super.didUpdateWidget(old);
    if (widget.focusNode != old.focusNode) {
      (old.focusNode ?? _ownFocus)?.removeListener(_onFocus);
      _focus.addListener(_onFocus);
    }
    // A parent rebuilding with an equal list, written inline, changes nothing.
    final optionsChanged = !_sameOptions(widget.options, old.options);
    if (widget.value != old.value ||
        optionsChanged ||
        widget.labelFor != old.labelFor) {
      if (!_dirty && _creating == null) _setText(_labelOf(widget.value));
      if (_open && !_dirty && optionsChanged && widget.onSearch == null) {
        _replaceOptions();
      }
    }
  }

  bool _sameOptions(List<ComboboxOption<T>> a, List<ComboboxOption<T>> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      final x = a[i], y = b[i];
      if (x.value != y.value ||
          x.label != y.label ||
          x.description != y.description ||
          x.icon != y.icon ||
          x.group != y.group) {
        return false;
      }
    }
    return true;
  }

  @override
  void dispose() {
    _searchId++;
    _focus.removeListener(_onFocus);
    _controller.dispose();
    _ownFocus?.dispose();
    _listbox.dispose();
    super.dispose();
  }

  String _labelOf(T? value) {
    if (value == null) return '';
    for (final o in widget.options) {
      if (o.value == value) return o.label;
    }
    final picked = _picked;
    if (picked != null && picked.value == value) return picked.label;
    final named = widget.labelFor?.call(value);
    if (named != null) return named;
    for (final o in _results) {
      if (o.value == value) return o.label;
    }
    return '';
  }

  void _setText(String text) {
    _lastText = text;
    if (_controller.text == text) return;
    _controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  void _onText() {
    final text = _controller.text;
    if (text == _lastText) return;
    _lastText = text;
    if (!_editable || _creating != null) return;
    _dirty = true;
    _pendingEnter = false;
    _createFailed = null;
    if (_open) {
      _refresh();
    } else {
      _popover?.open();
    }
  }

  void _onFocus() {
    if (_focus.hasFocus || !_open) return;
    // A press in the list leaves focus in the field, but a host's
    // SelectionArea takes it once the press outlasts the tap timeout. Closing
    // then would pull the option from under the release.
    if (_presses.isNotEmpty) {
      _focus.requestFocus();
      return;
    }
    _popover?.close();
  }

  void _onOpenChanged(bool open) {
    if (!mounted) return;
    if (open) {
      setState(() => _open = true);
      _refresh();
      return;
    }
    // A search still in flight answers nothing now.
    _searchId++;
    _pendingEnter = false;
    _presses.clear();
    setState(() {
      _open = false;
      _loading = false;
      _failed = false;
      _createFailed = null;
    });
    // While a value is made from it, the field keeps the text.
    if (_dirty && _creating == null) {
      _dirty = false;
      _setText(_labelOf(widget.value));
    }
  }

  void _openList() {
    if (_editable && !_open && _creating == null) _popover?.open();
  }

  /// Fills the list for the current text: every option until the user types.
  void _refresh() {
    final query = _dirty ? _controller.text : '';
    if (widget.onSearch != null) {
      _search(query);
    } else {
      _show(_filterLocal(query));
    }
  }

  void _show(List<ComboboxOption<T>> options) {
    final results = _grouped(options);
    final offered = _offerFor(results);
    setState(() {
      _results = results;
      _offered = offered;
      _failed = false;
    });
    final selected = results.indexWhere((o) => o.value == widget.value);
    // A failed add is highlighted, so Enter tries it again.
    final failed = offered != null && offered == _createFailed;
    _listbox.reset(
      _itemCount,
      selected: selected < 0 ? null : selected,
      highlight: failed ? results.length : (_dirty ? 0 : null),
      labelOf: _itemLabel,
      // While a value is made none takes a pick.
      enabledOf: (_) => _creating == null,
    );
  }

  /// The text the creating option stands for: the one being made, else the
  /// one offered.
  String? get _createText => _creating ?? _offered;

  /// The options listed, and the one that creates the typed text.
  int get _itemCount => _results.length + (_createText == null ? 0 : 1);

  String _itemLabel(int index) => index < _results.length
      ? _results[index].label
      : ListboxCreateOption.labelOf(
          context,
          _createText!,
          label: widget.createLabel?.call(_createText!),
          failed: _createText == _createFailed,
        );

  /// The typed text, trimmed, when [Combobox.onCreate] can add it: no
  /// option in [results] is labelled so, letter case aside.
  String? _offerFor(List<ComboboxOption<T>> results) {
    if (widget.onCreate == null || !_dirty) return null;
    final text = _controller.text.trim();
    if (text.isEmpty) return null;
    final lower = text.toLowerCase();
    if (results.any((o) => o.label.toLowerCase() == lower)) return null;
    if (!(widget.canCreate?.call(text) ?? true)) return null;
    return text;
  }

  /// Shows new [Combobox.options] in the open, untyped list, keeping the
  /// highlight on the option it was on while that one is still offered.
  void _replaceOptions() {
    final at = _listbox.highlighted;
    final highlighted = at != null && at < _results.length
        ? _results[at]
        : null;
    final results = _grouped(widget.options);
    final kept = highlighted == null
        ? -1
        : results.indexWhere((o) => o.value == highlighted.value);
    if (kept < 0) {
      _show(results);
      return;
    }
    setState(() {
      _results = results;
      _failed = false;
    });
    final selected = results.indexWhere((o) => o.value == widget.value);
    _listbox
      ..update(
        results.length,
        selected: selected < 0 ? null : selected,
        labelOf: (i) => results[i].label,
      )
      ..highlight(kept, keyboard: _listbox.highlightFromKeyboard);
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
      final selected = _results.indexWhere((o) => o.value == widget.value);
      _listbox.update(
        _results.length,
        selected: selected < 0 ? null : selected,
        labelOf: _itemLabel,
      );
    }
    List<ComboboxOption<T>> results;
    try {
      results = await widget.onSearch!(query);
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
      if (_open && _itemCount > 0) _pickAt(0);
    }
  }

  List<ComboboxOption<T>> _filterLocal(String q) {
    if (q.isEmpty) return widget.options;
    final scored = <(int, ComboboxOption<T>)>[];
    for (final o in widget.options) {
      final m = fuzzyMatch(q, o.label);
      if (m != null) scored.add((m.score, o));
    }
    scored.sort((a, b) => b.$1.compareTo(a.$1));
    return [for (final s in scored) s.$2];
  }

  /// [options] with each group's listed together where the group first
  /// appears, after the options with no group.
  List<ComboboxOption<T>> _grouped(List<ComboboxOption<T>> options) {
    if (options.every((o) => o.group == null)) return options;
    final groups = <String?, List<ComboboxOption<T>>>{null: []};
    for (final o in options) {
      (groups[o.group] ??= []).add(o);
    }
    return [for (final group in groups.values) ...group];
  }

  void _pickAt(int index) {
    if (index < _results.length) {
      _pick(_results[index]);
    } else if (_offered case final text?) {
      _create(text);
    }
  }

  /// Makes a value of [text], the list staying open on its option and the
  /// field on the text until the value comes.
  Future<void> _create(String text) async {
    final create = widget.onCreate;
    if (create == null || _creating != null) return;
    _pendingEnter = false;
    setState(() {
      _creating = text;
      _createFailed = null;
    });
    if (_open) _show(_results);
    final ComboboxOption<T>? option;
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
        // A dialog it opened closed the list: back to the field, on it.
        _focus.requestFocus();
        _popover?.open();
      }
      return;
    }
    if (!mounted) return;
    setState(() => _creating = null);
    if (option != null) return _pick(option);
    if (_open) {
      _show(_results);
    } else {
      _dirty = false;
      _setText(_labelOf(widget.value));
    }
  }

  void _pick(ComboboxOption<T> option) {
    _picked = option;
    _dirty = false;
    _pendingEnter = false;
    _setText(option.label);
    widget.onChanged?.call(option.value);
    _popover?.close();
    if (!_focus.hasFocus) _focus.requestFocus();
  }

  void _clear() {
    _picked = null;
    _dirty = false;
    _setText('');
    widget.onChanged?.call(null);
    _focus.requestFocus();
    if (_open) _refresh();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (!_editable ||
        _creating != null ||
        (event is! KeyDownEvent && event is! KeyRepeatEvent)) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    final alt = HardwareKeyboard.instance.isAltPressed;
    final vertical =
        key == LogicalKeyboardKey.arrowDown ||
        key == LogicalKeyboardKey.arrowUp;
    if (!_open) {
      if (vertical) {
        _openList();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }
    if (alt && vertical) {
      if (key == LogicalKeyboardKey.arrowUp) _popover?.close();
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      if (event is KeyDownEvent) {
        if (_loading) {
          _pendingEnter = true;
        } else if (_failed) {
          _refresh();
        } else {
          _listbox.handleKey(event, textInput: true);
        }
      }
      // Kept from the field while open, which would end editing on it.
      return KeyEventResult.handled;
    }
    return _listbox.handleKey(event, textInput: true);
  }

  @override
  Widget build(BuildContext context) {
    final outer = FieldStateScope.of(context);
    return FieldStateScope(
      enabled: widget.enabled,
      readOnly: widget.readOnly || widget.onChanged == null,
      invalid: outer.invalid,
      child: Popover(
        autofocus: false,
        onOpenChanged: _onOpenChanged,
        anchor: (context, controller) {
          _popover = controller;
          return _field(context);
        },
        content: _panel,
      ),
    );
  }

  Widget _field(BuildContext context) {
    final state = FieldStateScope.of(context);
    final editable = state.enabled && !state.readOnly;
    if (editable != _editable) {
      _editable = editable;
      if (!editable && _open) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _popover?.close());
      }
    }
    // The chevron always shows, as on every field trigger; the spinner takes
    // its place while a search runs, and a clear sits just before it.
    final creating = _creating != null;
    final suffix = _loading || creating
        ? Spinner(size: context.sizes.fieldIcon, announce: false)
        : const FieldChevron();
    final clear =
        widget.clearable && widget.value != null && editable && !creating
        ? ClearButton(
            onPressed: _clear,
            label: context.adminL10n.clearSelection,
          )
        : null;
    final hint = widget.hint ?? context.adminL10n.selectPlaceholder;
    Widget field = TextField(
      controller: _controller,
      focusNode: _focus,
      autofocus: widget.autofocus,
      readOnly: state.readOnly || creating,
      // Closed, a click opens the list; open, typing filters it.
      mouseCursor: editable && !_open && !creating
          ? SystemMouseCursors.click
          : null,
      style: fieldTextStyle(context, size: widget.size),
      onTap: _openList,
      decoration: fieldInputDecoration(
        context,
        hint: hint,
        size: widget.size,
        suffix: suffix,
        trailing: clear,
      ),
    );
    field = Shortcuts(
      shortcuts: _caretShortcuts,
      includeSemantics: false,
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        includeSemantics: false,
        onKeyEvent: _onKey,
        child: field,
      ),
    );
    final labelled =
        context.findAncestorWidgetOfExactType<LabeledField>() != null;
    return SizedBox(
      width: widget.width,
      child: Semantics(
        textField: true,
        expanded: editable ? _open : null,
        label: widget.semanticLabel ?? (labelled ? null : hint),
        child: field,
      ),
    );
  }

  Widget _panel(BuildContext context, PopoverController controller) {
    final anchor =
        controller.anchorWidth ?? widget.width ?? ListboxMenu.minWidth;
    final l10n = context.adminL10n;
    final Widget body;
    if (_failed) {
      body = _ErrorRow(
        text: widget.errorText ?? l10n.inputs.couldNotLoadResults,
        onRetry: _refresh,
      );
    } else if (_itemCount == 0) {
      body = _loading
          ? const _LoadingRow()
          : _MessageRow(
              text:
                  widget.emptyText ??
                  (widget.onSearch == null ? l10n.noMatches : l10n.noResults),
            );
    } else {
      body = Listbox(
        controller: _listbox,
        itemCount: _itemCount,
        groupOf: (i) => i < _results.length ? _results[i].group : null,
        itemBuilder: (context, i) {
          if (i == _results.length) {
            final text = _createText!;
            return ListboxCreateOption(
              controller: _listbox,
              index: i,
              text: text,
              label: widget.createLabel?.call(text),
              busy: text == _creating,
              failed: text == _createFailed,
              onTap: () => _create(text),
            );
          }
          final o = _results[i];
          return ListboxOption(
            key: o.key,
            controller: _listbox,
            index: i,
            label: o.label,
            description: o.description,
            leading: o.icon == null
                ? null
                : Icon(
                    o.icon,
                    size: context.sizes.fieldIcon,
                    color: context.colors.foregroundMuted,
                  ),
            selected: o.value == widget.value,
            enabled: _creating == null,
            onTap: () => _pick(o),
          );
        },
      );
    }
    // Taps in the list count as inside the field, which keeps its focus;
    // nothing in it takes focus from the field.
    return TextFieldTapRegion(
      child: Listener(
        onPointerDown: (event) => _presses.add(event.pointer),
        onPointerUp: (event) => _presses.remove(event.pointer),
        onPointerCancel: (event) => _presses.remove(event.pointer),
        child: ExcludeFocus(
          child: PopoverMenuSurface(
            width: math.max(anchor, ListboxMenu.minWidth),
            maxHeight: _listMaxHeight,
            fitAvailableHeight: true,
            child: body,
          ),
        ),
      ),
    );
  }
}

/// The results list's height cap, shorter than a menu's (shadcn's command
/// list stops at 300): the field stays in view above the results.
const _listMaxHeight = 300.0;

class _LoadingRow extends StatelessWidget {
  const _LoadingRow();

  @override
  Widget build(BuildContext context) {
    return _MessageRow(
      leading: Spinner(size: context.sizes.fieldIcon, announce: false),
      text: context.adminL10n.searching,
    );
  }
}

class _MessageRow extends StatelessWidget {
  final Widget? leading;
  final String text;
  final Widget? trailing;
  final Color? color;

  const _MessageRow({
    this.leading,
    required this.text,
    this.trailing,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final sizes = context.sizes;
    return Container(
      constraints: BoxConstraints(
        minHeight: sizes.medium + 2 * AdminSpacing.xs,
      ),
      padding: EdgeInsets.symmetric(
        horizontal: sizes.fieldPaddingX,
        vertical: AdminSpacing.xs,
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

class _ErrorRow extends StatelessWidget {
  final String text;
  final VoidCallback onRetry;

  const _ErrorRow({required this.text, required this.onRetry});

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
