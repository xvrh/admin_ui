import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/ui/field_chrome.dart';
import '../../common/ui/input_decoration.dart';
import '../../common/ui/listbox.dart';
import '../../common/ui/popover.dart';
import '../../common/ui/spinner.dart';
import '../../l10n/admin_ui_localizations.dart';
import '../../theme/spacing.dart';
import '../../theme/tokens.dart';
import 'field_primitives.dart';

export 'field_primitives.dart' show Tappable, CircleButton;

/// How the choice control renders.
enum SelectAppearance {
  /// A closed box that opens a popover list. The default — scales to long lists.
  dropdown,

  /// A row of pills, one per option — for a few prominent choices (2–5).
  segmented,

  /// A vertical list of radios, room for a description line each.
  radio,
}

/// One choice in a [SelectBody]. [value] is the stored code (e.g. an enum name);
/// [label] is what the editor reads. An optional [swatch] dot or leading [icon]
/// carries status colour or meaning; [description] shows under the label in the
/// [SelectAppearance.radio] and dropdown lists.
class SelectOption {
  final String value;
  final String label;
  final IconData? icon;
  final Color? swatch;
  final String? description;

  /// The key of the row, radio or card built for this option, to find it by in
  /// a test.
  final Key? key;

  const SelectOption({
    this.key,
    required this.value,
    required this.label,
    this.icon,
    this.swatch,
    this.description,
  });
}

/// The bare single-choice control — no label or capability chrome — so the same
/// body sits inside a [FieldShell] (a real `String`/enum) or one lane of a
/// translatable field. A Dart enum is just a select whose [options] come from
/// `MyEnum.values`.
///
/// A null [onChanged] shows the value read-only: full contrast, no chevron,
/// nothing opens. A disabled [FieldStateScope] disables it, and an invalid
/// one draws the dropdown's error outline.
///
/// The dropdown opens a listbox at least as wide as the trigger, with the
/// selected option highlighted and scrolled into view; see [ListboxMenu] for
/// its keys. A filter box tops it on long lists ([searchable]), and with
/// [onCreate] what is typed there can become an option.
class SelectBody extends StatelessWidget {
  final List<SelectOption> options;
  final String? value;
  final ValueChanged<String>? onChanged;
  final SelectAppearance appearance;

  /// Placeholder shown by [SelectAppearance.dropdown] when nothing is
  /// selected; null reads "Select…" in the app's language.
  final String? hint;

  /// Show a filter box at the top of the dropdown. Null auto-enables it once
  /// the list grows past [_searchThreshold]. Ignored by other appearances.
  final bool? searchable;

  /// Makes an option of text typed into the dropdown's filter box that no
  /// option is labelled, and returns it, or null to add nothing. The box
  /// shows whatever [searchable] says.
  ///
  /// While such text is typed, and [canCreate] accepts it, the list ends in
  /// an option that creates it, [createLabel]: after the matches, or alone
  /// and highlighted when nothing matches, so Enter creates it. Picking it
  /// calls this with the text, trimmed; meanwhile the row turns to a
  /// spinner, no row takes a pick, and the box shows the text and a spinner
  /// of its own, for a dialog this opens closes the list. The option
  /// returned is then selected and the list closes, its label shown until
  /// [options] holds it. Null leaves the list as it was. A throw turns the
  /// row into the failure, highlighted, reopening the list on the text if
  /// it closed: picking it tries again. Only [SelectAppearance.dropdown]
  /// takes it.
  final Future<SelectOption?> Function(String text)? onCreate;

  /// Whether [onCreate] can make an option of [text], trimmed: an email
  /// address, say. Null accepts any.
  final bool Function(String text)? canCreate;

  /// The creating option's label for [text]; "Create “text”" in the app's
  /// language when null.
  final String Function(String text)? createLabel;

  const SelectBody({
    super.key,
    required this.options,
    this.value,
    this.onChanged,
    this.appearance = SelectAppearance.dropdown,
    this.hint,
    this.searchable,
    this.onCreate,
    this.canCreate,
    this.createLabel,
  });

  static const _searchThreshold = 12;

  SelectOption? get _selected {
    for (var o in options) {
      if (o.value == value) return o;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    switch (appearance) {
      case SelectAppearance.dropdown:
        return _Dropdown(
          options: options,
          value: value,
          selected: _selected,
          hint: hint ?? context.adminL10n.selectPlaceholder,
          searchable:
              onCreate != null ||
              (searchable ?? options.length > _searchThreshold),
          onChanged: onChanged,
          onCreate: onCreate,
          canCreate: canCreate,
          createLabel: createLabel,
        );
      case SelectAppearance.segmented:
        return _Segmented(options: options, value: value, onChanged: onChanged);
      case SelectAppearance.radio:
        return _RadioList(options: options, value: value, onChanged: onChanged);
    }
  }
}

/// A leading status dot or icon, sized to sit inline with a label.
class Glyph extends StatelessWidget {
  final SelectOption option;
  final Color color;

  const Glyph({super.key, required this.option, required this.color});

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

/// Filters [options] by label and description, case-insensitively.
List<SelectOption> _filter(List<SelectOption> options, String query) {
  if (query.isEmpty) return options;
  final q = query.toLowerCase();
  return [
    for (final o in options)
      if (o.label.toLowerCase().contains(q) ||
          (o.description?.toLowerCase().contains(q) ?? false))
        o,
  ];
}

class _Dropdown extends StatefulWidget {
  final List<SelectOption> options;
  final String? value;
  final SelectOption? selected;
  final String hint;
  final bool searchable;
  final ValueChanged<String>? onChanged;
  final Future<SelectOption?> Function(String text)? onCreate;
  final bool Function(String text)? canCreate;
  final String Function(String text)? createLabel;

  const _Dropdown({
    required this.options,
    required this.value,
    required this.selected,
    required this.hint,
    required this.searchable,
    required this.onChanged,
    required this.onCreate,
    required this.canCreate,
    required this.createLabel,
  });

  @override
  State<_Dropdown> createState() => _DropdownState();
}

class _DropdownState extends State<_Dropdown> {
  final _listbox = ListboxController();
  final _filterController = TextEditingController();
  PopoverController? _popover;
  String _query = '';
  bool _open = false;

  /// The text [_Dropdown.onCreate] is making an option of.
  String? _creating;

  /// The text [_Dropdown.onCreate] last failed on, until the list closes or
  /// the user types.
  String? _createFailed;

  /// The option [_Dropdown.onCreate] made last, for its label until the
  /// options hold it.
  SelectOption? _created;

  List<SelectOption> get _items => _filter(widget.options, _query);

  SelectOption? get _selected =>
      widget.selected ??
      (_created != null && _created!.value == widget.value ? _created : null);

  /// The filter's text, trimmed, when [_Dropdown.onCreate] can make an
  /// option of it: no option is labelled so, letter case aside.
  String? get _offered {
    if (widget.onCreate == null) return null;
    final text = _query.trim();
    if (text.isEmpty) return null;
    final lower = text.toLowerCase();
    if (widget.options.any((o) => o.label.toLowerCase() == lower)) {
      return null;
    }
    if (!(widget.canCreate?.call(text) ?? true)) return null;
    return text;
  }

  @override
  void didUpdateWidget(_Dropdown oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_open) _sync(reset: false);
  }

  @override
  void dispose() {
    _listbox.dispose();
    _filterController.dispose();
    super.dispose();
  }

  void _onOpenChanged(bool open) {
    _open = open;
    if (!open) {
      _createFailed = null;
      return;
    }
    // A creation opens on its text: one still being made, or one that
    // failed while the list was closed.
    final text = _creating ?? _createFailed ?? '';
    _filterController.text = text;
    setState(() => _query = text);
    _sync(reset: true);
  }

  void _onFilter(String query) {
    _createFailed = null;
    setState(() => _query = query);
    _sync(reset: true);
  }

  /// The text the creating row stands for: the one being made, else the
  /// one offered.
  String? get _createText => _creating ?? _offered;

  /// Hands the listbox the current options: with the highlight on the
  /// selected one — or, once filtering, the first match, or a failed
  /// creation — on [reset]. While an option is made none takes a pick.
  void _sync({required bool reset}) {
    final items = _items;
    final text = _createText;
    final at = items.indexWhere((o) => o.value == _selected?.value);
    final selected = at < 0 ? null : at;
    String labelOf(int i) => i < items.length
        ? items[i].label
        : ListboxCreateOption.labelOf(
            context,
            text!,
            label: widget.createLabel?.call(text),
            failed: text == _createFailed,
          );
    bool enabledOf(int i) => _creating == null;
    final count = items.length + (text == null ? 0 : 1);
    if (reset) {
      final failed = text != null && text == _createFailed;
      _listbox.reset(
        count,
        selected: selected,
        highlight: failed ? items.length : (_query.isEmpty ? null : 0),
        labelOf: labelOf,
        enabledOf: enabledOf,
      );
    } else {
      _listbox.update(
        count,
        selected: selected,
        labelOf: labelOf,
        enabledOf: enabledOf,
      );
    }
  }

  void _choose(SelectOption option) => widget.onChanged?.call(option.value);

  /// The open list's own context, to close it as a pick does.
  BuildContext? _menuContext;

  /// Makes an option of [text], the list staying open on its row until the
  /// option comes.
  Future<void> _create(String text) async {
    final create = widget.onCreate;
    if (create == null || _creating != null) return;
    setState(() {
      _creating = text;
      _createFailed = null;
    });
    if (_open) _sync(reset: false);
    final SelectOption? option;
    try {
      option = await create(text);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _creating = null;
        _createFailed = text;
      });
      _open ? _sync(reset: true) : _popover?.open();
      return;
    }
    if (!mounted) return;
    setState(() {
      _creating = null;
      if (option != null) _created = option;
    });
    if (option == null) {
      if (_open) _sync(reset: false);
      return;
    }
    final menu = _menuContext;
    if (_open && menu != null && menu.mounted) Popover.dismiss(menu);
    widget.onChanged?.call(option.value);
  }

  @override
  Widget build(BuildContext context) {
    return Popover(
      side: PopoverSide.bottom,
      align: PopoverAlign.start,
      autofocus: false,
      closeOnFocusOut: true,
      onOpenChanged: _onOpenChanged,
      anchor: _trigger,
      content: _menu,
    );
  }

  Widget _trigger(BuildContext context, PopoverController controller) {
    _popover = controller;
    final sel = _selected;
    final creating = _creating;
    return FieldTrigger(
      controller: controller,
      readOnly: widget.onChanged == null,
      chevron: creating == null,
      trailing: creating == null
          ? null
          : Spinner(size: context.sizes.fieldIcon, announce: false),
      // Built under the trigger's own state, so the text dims with it.
      child: Builder(
        builder: (context) {
          final colors = context.colors;
          final sizes = context.sizes;
          final enabled = FieldStateScope.of(context).enabled;
          final style = fieldTextStyle(context);
          return Row(
            children: [
              if (creating == null &&
                  sel != null &&
                  (sel.swatch != null || sel.icon != null)) ...[
                SizedBox.square(
                  dimension: sizes.fieldIcon,
                  child: Center(
                    child: Glyph(
                      option: sel,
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
                  creating ?? sel?.label ?? widget.hint,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: creating != null || sel != null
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
    );
  }

  Widget _menu(BuildContext context, PopoverController controller) {
    _menuContext = context;
    final items = _items;
    final createText = _createText;
    final selected = _selected?.value;
    return ListboxMenu(
      controller: _listbox,
      anchorWidth: controller.anchorWidth,
      itemCount: items.length + (createText == null ? 0 : 1),
      // A pick closes the list; the creating row keeps it open until the
      // option comes.
      closeOnSelect: false,
      onSelect: (i) {
        if (i < items.length) {
          Popover.dismiss(context);
          _choose(items[i]);
        } else {
          _create(createText!);
        }
      },
      optionsWidth: (context) => widget.options.fold<double>(
        0,
        (widest, o) => math.max(
          widest,
          ListboxOption.widthOf(
            context,
            label: o.label,
            description: o.description,
            leading: o.swatch != null || o.icon != null
                ? context.sizes.fieldIcon
                : 0,
          ),
        ),
      ),
      onFilterChanged: widget.searchable ? _onFilter : null,
      filterController: _filterController,
      filterHint: widget.onCreate == null
          ? null
          : context.adminL10n.fields.filterOrAdd,
      footer: widget.searchable && _query.isNotEmpty
          ? context.adminL10n.countOf(items.length, widget.options.length)
          : null,
      itemBuilder: (context, i) {
        if (i == items.length) {
          final text = createText!;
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
        final o = items[i];
        return ListboxOption(
          key: o.key,
          controller: _listbox,
          index: i,
          label: o.label,
          description: o.description,
          leading: o.swatch != null || o.icon != null
              ? Glyph(option: o, color: context.colors.foregroundSecondary)
              : null,
          selected: o.value == selected,
          enabled: _creating == null,
          // Focus goes back to the trigger, not to whatever held it before
          // the menu opened.
          onTap: () {
            Popover.dismiss(context);
            _choose(o);
          },
        );
      },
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

class _Segmented extends StatelessWidget {
  final List<SelectOption> options;
  final String? value;
  final ValueChanged<String>? onChanged;

  const _Segmented({
    required this.options,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final state = FieldStateScope.of(context)
        .merge(readOnly: onChanged == null);
    return Wrap(
      spacing: AdminSpacing.md,
      runSpacing: AdminSpacing.md,
      children: [for (var o in options) _pill(context, o, state)],
    );
  }

  Widget _pill(BuildContext context, SelectOption o, FieldState state) {
    final colors = context.colors;
    final editable = state.enabled && !state.readOnly;
    final selected = o.value == value;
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
              if (!selected) onChanged!(o.value);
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
            if (o.swatch != null || o.icon != null) ...[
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

/// One Tab stop for the group, on the checked option (the first when none
/// is): the arrow keys move focus and the check between options, like a
/// native radio group.
class _RadioList extends StatefulWidget {
  final List<SelectOption> options;
  final String? value;
  final ValueChanged<String>? onChanged;

  const _RadioList({
    required this.options,
    required this.value,
    required this.onChanged,
  });

  @override
  State<_RadioList> createState() => _RadioListState();
}

class _RadioListState extends State<_RadioList> {
  final _nodes = <FocusNode>[];

  List<SelectOption> get options => widget.options;
  String? get value => widget.value;
  ValueChanged<String>? get onChanged => widget.onChanged;

  FieldState get _state =>
      FieldStateScope.of(context).merge(readOnly: onChanged == null);

  bool get _editable => _state.enabled && !_state.readOnly;

  int get _tabStop {
    var i = options.indexWhere((o) => o.value == value);
    return i < 0 ? 0 : i;
  }

  @override
  void dispose() {
    for (final node in _nodes) {
      node.dispose();
    }
    super.dispose();
  }

  void _syncNodes() {
    while (_nodes.length < options.length) {
      _nodes.add(FocusNode(debugLabel: 'radio ${_nodes.length}'));
    }
    while (_nodes.length > options.length) {
      _nodes.removeLast().dispose();
    }
    var stop = _tabStop;
    for (var i = 0; i < _nodes.length; i++) {
      _nodes[i].skipTraversal = i != stop;
    }
  }

  void _move(int delta) {
    if (!_editable || options.isEmpty) return;
    var current = _nodes.indexWhere((n) => n.hasFocus);
    if (current < 0) return;
    var next = (current + delta) % options.length;
    _nodes[next].requestFocus();
    onChanged!(options[next].value);
  }

  @override
  Widget build(BuildContext context) {
    _syncNodes();
    final state = _state;
    // Left and right follow the reading direction, as in a native group.
    final forward = Directionality.of(context) == TextDirection.rtl ? -1 : 1;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowDown): () => _move(1),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
            _move(forward),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () => _move(-1),
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
            _move(-forward),
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < options.length; i++) ...[
            if (i > 0) const Gap(AdminSpacing.md),
            _row(context, options[i], _nodes[i], state),
          ],
        ],
      ),
    );
  }

  Widget _row(
    BuildContext context,
    SelectOption o,
    FocusNode node,
    FieldState state,
  ) {
    final colors = context.colors;
    final sizes = context.sizes;
    final editable = state.enabled && !state.readOnly;
    final selected = o.value == value;
    final border = selected
        ? context.stroke.controlStrong
        : context.stroke.control;
    final line = context.type.fieldText;
    return Tappable(
      key: o.key,
      onTap: editable
          ? () {
              if (!selected) onChanged!(o.value);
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
                      if (o.swatch != null || o.icon != null) ...[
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
