import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/ui/button.dart';
import '../../common/ui/checkbox.dart';
import '../../common/ui/enter_keeps_focus.dart';
import '../../common/ui/field_chrome.dart';
import '../../common/ui/input_decoration.dart';
import '../../common/ui/kept_selection.dart';
import '../../common/ui/listbox.dart'
    show Listbox, ListboxController, ListboxCreateOption, listboxFilterInset;
import '../../common/ui/popover.dart';
import '../../common/ui/popover_menu.dart';
import '../../common/ui/skeleton.dart';
import '../../common/ui/spinner.dart';
import '../../common/ui/thumbnail_image.dart';
import '../../l10n/admin_ui_localizations.dart';
import '../../theme/sizes.dart';
import '../../theme/spacing.dart';
import '../../theme/tokens.dart';
import 'field_primitives.dart';

/// Resolves stored ids into their entities, batched. The body calls this once
/// per wave of unresolved ids — back it with a shared loader to coalesce across
/// fields. Ids absent from the result render as missing/dangling tiles.
typedef ReferenceResolver<T, K> = Future<List<T>> Function(Iterable<K> ids);

/// One page of search results. [nextCursor] null = last page.
class const ReferencePage<T>(final List<T> items, {final String? nextCursor});

/// Remote, debounced, paginated lookup feeding the picker. An empty [query]
/// should return the default/recent set.
typedef ReferenceSearch<T> = Future<ReferencePage<T>> Function(
  String query, {
  String? cursor,
});

/// Renders one resolved entity — the seam for a custom look. Gets the real [T],
/// not a flattened struct; compose [ReferenceTileCard] for the standard row.
typedef ReferenceTile<T> = Widget Function(BuildContext context, T value);

enum _Phase { loading, ready, missing, error }

class const _Entry<T>(final _Phase phase, [final T? value]);

/// The bare reference control — selected rows + an "add" trigger that opens a
/// search picker, no label or capability chrome — so the same body sits inside
/// a [FieldShell] or one lane of a translatable field.
///
/// Generic over the caller's domain type [T] and primary-key type [K] (`int`,
/// `String`, a typed id…; [K] needs value equality, as it keys the resolve
/// cache and dedup). The stored value is a list of ids ([value]); the body
/// lazily [resolve]s them into [T]s for display, painting skeletons until each
/// arrives, so the editor renders immediately. Selecting from [search] appends
/// an id and seeds the cache.
///
/// With [maxItems] 1 it holds one reference: the chosen row carries a Replace
/// button, which opens the picker with that row marked, and another pick
/// takes its place. A list's picker stays open for the next pick, from its
/// first record on, until the list is full or a record was made with
/// [onCreate]. Escape hands focus back to the button. A pick that closes
/// the picker leaves it on the button that adds another or, with no room for
/// one, on Replace. A list has none: the focus is then on its last row, where
/// Enter does nothing and from which Tab goes to the row's buttons. What the
/// app gives the focus to in [onChanged], or opens, has it instead.
///
/// In the picker the keyboard stays in the search box: up and down move the
/// highlight through the rows, and Enter picks the highlighted one, which is
/// the first result once a search is answered, or the reference already
/// chosen. Until it is, Enter does nothing.
///
/// With [onCreate] the search text can become a record; see there.
///
/// A null [onChanged] renders it read-only: the rows with no add, replace,
/// remove or reorder; with none, the field box shows "No reference" (see
/// [FieldState]). [enabled] false, or a disabled [FieldStateScope], disables
/// it.
class const ReferenceBody<T, K extends Object>({
  super.key,
  required final List<K> value,
  required final ValueChanged<List<K>>? onChanged,

  /// Identity: maps a resolved [T] back to its stored id.
  required final K Function(T) idOf,
  required final ReferenceResolver<T, K> resolve,
  required final ReferenceSearch<T> search,

  /// Renders one resolved entity. Compose [ReferenceTileCard] for the default.
  required final ReferenceTile<T> tile,

  /// Entities the host already holds — prefills the cache so those tiles skip
  /// the skeleton on first paint.
  final List<T>? seed,

  /// Cap on selections. `1` = single: no reorder, and the chosen row's
  /// Replace button opens the picker to choose another. `null`/N = multi
  /// (reorderable). The add trigger hides at the cap.
  final int? maxItems,

  /// Label on the add trigger; null reads "Link…" in the app's language.
  final String? addLabel,

  /// Placeholder in the picker's search box; null reads "Search…".
  final String? searchHint,
  final bool enabled = true,

  /// Makes a record of the text searched for, and returns it, or null to
  /// add nothing: a client made from a name, a person invited by an email
  /// address.
  ///
  /// Once the search has answered the text, and [canCreate] accepts it, the
  /// picker's results end in an option that creates it, [createLabel]; with no
  /// result it stands alone, and Enter creates it. The picker draws records
  /// with [tile] and cannot tell one is named the text: [canCreate] can refuse
  /// text the app knows. Picking it calls this with the text, trimmed;
  /// meanwhile the option turns to a spinner. The record returned is then
  /// linked as a pick would link it, and the picker closes; [resolve] is not
  /// asked for it. Null leaves the picker as it was. A throw turns the option
  /// into the failure, reopening the picker on the text if it closed: picking
  /// it tries again.
  final Future<T?> Function(String text)? onCreate,

  /// Whether [onCreate] can make a record of [text], trimmed: an email
  /// address, say. Null accepts any.
  final bool Function(String text)? canCreate,

  /// The creating option's label for [text]; "Create “text”" in the app's
  /// language when null.
  final String Function(String text)? createLabel,
}) extends StatefulWidget {
  @override
  State<ReferenceBody<T, K>> createState() => _ReferenceBodyState<T, K>();
}

class _ReferenceBodyState<T, K extends Object>
    extends State<ReferenceBody<T, K>> {
  final _cache = <K, _Entry<T>>{};
  final _pending = <K>{};
  bool _flushScheduled = false;

  /// The picker's search box, focused as the picker opens.
  final _searchFocus = FocusNode();

  /// The button that opens the picker to add a reference.
  final _addFocus = FocusNode(debugLabel: 'ReferenceBody add');

  /// The same button under the rows as in an empty field, so that its picker
  /// stays open when the first row comes and when the last one goes.
  final _addKey = GlobalKey(debugLabel: 'ReferenceBody add');

  /// The Replace button of a single reference, or the last row of a list: one
  /// that Enter does not press, as that would undo the pick.
  final _rowFocus = FocusNode(debugLabel: 'ReferenceBody row');

  /// The text [ReferenceBody.onCreate] is making a record of.
  String? _creating;

  /// The text [ReferenceBody.onCreate] last failed on, which the picker
  /// reopens on.
  String? _createFailed;

  /// The picker [_creating] was asked from.
  PopoverController? _createdFrom;

  bool get _single => widget.maxItems == 1;
  bool get _multiple => !_single;
  bool get _atCap =>
      widget.maxItems != null && widget.value.length >= widget.maxItems!;

  @override
  void initState() {
    super.initState();
    for (var t in widget.seed ?? const []) {
      _cache[widget.idOf(t)] = _Entry(_Phase.ready, t);
    }
    _ensureResolved();
  }

  @override
  void didUpdateWidget(ReferenceBody<T, K> old) {
    super.didUpdateWidget(old);
    _ensureResolved();
    // The host can take a while to show a pick. The button that adds goes with
    // the last reference there is room for: that one's row has the keyboard
    // next.
    if (_addFocus.hasFocus && _atCap) _focusAfterPick();
  }

  @override
  void dispose() {
    _searchFocus.dispose();
    _addFocus.dispose();
    _rowFocus.dispose();
    super.dispose();
  }

  /// Mark every unresolved id loading and schedule one batched [resolve].
  void _ensureResolved() {
    var need = [
      for (var id in widget.value)
        if (!_cache.containsKey(id)) id,
    ];
    if (need.isEmpty) return;
    for (var id in need) {
      _cache[id] = const _Entry(_Phase.loading);
      _pending.add(id);
    }
    if (!_flushScheduled) {
      _flushScheduled = true;
      scheduleMicrotask(_flush);
    }
  }

  Future<void> _flush() async {
    _flushScheduled = false;
    if (_pending.isEmpty) return;
    var ids = _pending.toList();
    _pending.clear();
    try {
      var found = await widget.resolve(ids);
      if (!mounted) return;
      var byId = {for (var t in found) widget.idOf(t): t};
      setState(() {
        for (var id in ids) {
          _cache[id] = byId.containsKey(id)
              ? _Entry(_Phase.ready, byId[id])
              : const _Entry(_Phase.missing);
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        for (var id in ids) {
          _cache[id] = const _Entry(_Phase.error);
        }
      });
    }
  }

  void _retry(K id) {
    setState(() => _cache.remove(id));
    _ensureResolved();
  }

  void _remove(K id) {
    widget.onChanged?.call([
      for (var v in widget.value)
        if (v != id) v,
    ]);
  }

  void _pick(T item) {
    var id = widget.idOf(item);
    _cache[id] = _Entry(_Phase.ready, item);
    if (_single) {
      // Picking the row already chosen changes nothing.
      if (widget.value.length == 1 && widget.value.first == id) return;
      widget.onChanged?.call([id]);
    } else if (!widget.value.contains(id) && !_atCap) {
      widget.onChanged?.call([...widget.value, id]);
    }
  }

  void _reorder(int oldIndex, int newIndex) {
    var ids = [...widget.value];
    var moved = ids.removeAt(oldIndex);
    ids.insert(newIndex, moved);
    widget.onChanged?.call(ids);
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      // Enter held down picks a row and no more: the keyboard goes from the
      // picker to a button of the field.
      onKeyEvent: dropHeldEnter,
      child: FieldBodyScope(
        enabled: widget.enabled,
        readOnly: widget.onChanged == null,
        builder: _build,
      ),
    );
  }

  Widget _build(BuildContext context) {
    final state = FieldStateScope.of(context);
    final editable = state.enabled && !state.readOnly;
    if (widget.value.isEmpty) {
      // Disabled keeps the trigger, dimmed, like any other field.
      return state.readOnly
          ? readOnlyEmpty(context, context.adminL10n.fields.noReference)
          : _trigger();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _multiple ? _reorderableList(editable) : _singleRow(editable),
        if (editable && !_atCap) ...[const Gap(AdminSpacing.md), _trigger()],
      ],
    );
  }

  /// The row of a single reference. While it can be edited, the row is the
  /// anchor of the picker its Replace button opens, so the picker stands
  /// where the add trigger's would.
  Widget _singleRow(bool editable) {
    final id = widget.value.first;
    if (!editable) return _row(id, 0, editable: false);
    return Popover(
      side: PopoverSide.bottom,
      align: PopoverAlign.start,
      autofocus: false,
      anchor: (context, controller) => _row(
        id,
        0,
        editable: true,
        replace: (
          expanded: controller.isOpen,
          onTap: () => _toggle(controller),
        ),
      ),
      content: _picker,
    );
  }

  void _toggle(PopoverController controller) {
    if (controller.isOpen) return controller.close();
    controller.open();
    // The search box takes focus however the picker was opened: after a key
    // press the button still holds it, and nothing else would move it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && controller.isOpen) _searchFocus.requestFocus();
    });
  }

  /// Has the page forget which of its controls had the keyboard before the
  /// picker, ahead of a pick. The button that opened the picker can be gone with
  /// the pick, and Flutter would hand the keyboard to the control used before
  /// the field, for the next Enter to press. That button has the keyboard again
  /// if the picker is closed before the record it creates has come.
  void _beforePick() {
    final focused = FocusManager.instance.primaryFocus;
    final at = focused?.context;
    if (at == null) return;
    if (_addFocus.hasPrimaryFocus || isInPopoverOver(at, context)) {
      focusAnew(focused!);
    }
  }

  /// Gives the keyboard to a control of the field once a pick has taken the
  /// one that had it away, with [picker] or without, unless the app gave it to
  /// another as it took the pick, or opened something over the page.
  void _focusAfterPick([PopoverController? picker]) {
    final page = FocusScope.of(context, createDependency: false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Still open: a list takes several.
      if ((picker?.isOpen ?? false) && _isShown(_searchFocus)) return;
      if (!pageHasKeyboard(page) || handOver(page)) return;
      final control = _atCap ? _rowFocus : _addFocus;
      // Not in a field the pick has disabled.
      if (_isShown(control)) control.requestFocus();
    });
  }

  static bool _isShown(FocusNode node) => node.context?.mounted ?? false;

  Widget _reorderableList(bool editable) {
    var canReorder = editable && widget.value.length > 1;
    final last = widget.value.length - 1;
    return ReorderableListView(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      buildDefaultDragHandles: false,
      padding: EdgeInsets.zero,
      onReorderItem: _reorder,
      children: [
        for (var i = 0; i < widget.value.length; i++)
          Padding(
            key: ValueKey(widget.value[i]),
            padding: EdgeInsets.only(bottom: i == last ? 0 : AdminSpacing.md),
            child: _row(
              widget.value[i],
              i,
              editable: editable,
              reorderable: canReorder,
            ),
          ),
      ],
    );
  }

  Widget _row(
    K id,
    int index, {
    required bool editable,
    bool reorderable = false,
    ({bool expanded, VoidCallback onTap})? replace,
  }) {
    var entry = _cache[id] ?? const _Entry(_Phase.loading);
    var content = switch (entry.phase) {
      _Phase.ready => widget.tile(context, entry.value as T),
      _Phase.loading => const _SkeletonRow(),
      _Phase.missing => _MissingRow(id: '$id'),
      _Phase.error => _ErrorRow(id: '$id', onRetry: () => _retry(id)),
    };
    return _SelectedRow(
      index: index,
      reorderable: reorderable,
      onReplace: replace?.onTap,
      replaceExpanded: replace?.expanded,
      focusNode: editable && index == widget.value.length - 1
          ? _rowFocus
          : null,
      onRemove: editable ? () => _remove(id) : null,
      onRetry: entry.phase == _Phase.error ? () => _retry(id) : null,
      invalid: entry.phase == _Phase.error,
      child: content,
    );
  }

  Widget _trigger() {
    return Popover(
      key: _addKey,
      side: PopoverSide.bottom,
      align: PopoverAlign.start,
      autofocus: false,
      anchor: (context, controller) => _AddTrigger(
        label: widget.addLabel ?? context.adminL10n.linkPlaceholder,
        controller: controller,
        focusNode: _addFocus,
        onToggle: () => _toggle(controller),
      ),
      content: _picker,
    );
  }

  /// The search picker over the ids chosen so far. A single reference's
  /// pick is its whole choice, and closes it.
  Widget _picker(BuildContext context, PopoverController controller) {
    final failed = _createFailed;
    if (failed != null) {
      // The picker keeps it; a later one opens fresh.
      WidgetsBinding.instance.addPostFrameCallback((_) => _createFailed = null);
    }
    return _ReferencePicker<T, K>(
      searchFocus: _searchFocus,
      search: widget.search,
      idOf: widget.idOf,
      tile: widget.tile,
      selectedIds: widget.value.toSet(),
      single: _single,
      maxItems: widget.maxItems,
      hint: widget.searchHint ?? context.adminL10n.searchPlaceholder,
      onSelect: (item) {
        _beforePick();
        _pick(item);
        if (_single) controller.close();
        _focusAfterPick(controller);
      },
      onDeselect: _remove,
      onCreate: widget.onCreate == null || (_atCap && !_single)
          ? null
          : (text) => _create(text, controller),
      canCreate: widget.canCreate,
      createLabel: widget.createLabel,
      creating: _creating,
      createFailed: failed,
    );
  }

  /// Makes a record of [text], the picker staying open on its row until the
  /// record comes.
  Future<void> _create(String text, PopoverController from) async {
    final create = widget.onCreate;
    if (create == null || _creating != null) return;
    setState(() {
      _creating = text;
      _createdFrom = from;
    });
    final T? item;
    try {
      item = await create(text);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _creating = null;
        _createFailed = text;
      });
      // Closed meanwhile, the picker opens on the failure.
      if (!from.isOpen) _createdFrom?.open();
      return;
    }
    if (!mounted) return;
    setState(() => _creating = null);
    if (item == null) return;
    _beforePick();
    _pick(item);
    if (!from.isOpen) return;
    from.close();
    _focusAfterPick(from);
  }
}

/// The standard reference row content: an optional thumbnail/glyph, a title and
/// a subtitle. Compose it inside [ReferenceTile] for the common case; return any
/// widget for a fully custom tile.
class const ReferenceTileCard({
  super.key,
  required final String title,
  final String? subtitle,
  final ImageProvider? thumbnail,
  final IconData? icon,
  final Color? swatch,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _leading(context),
        const Gap(AdminSpacing.lg),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.bodyStrong,
              ),
              if (subtitle != null) ...[
                const Gap(AdminSpacing.xxs),
                Text(
                  subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  // The picker lays the tile on its selected and hovered
                  // row fills.
                  style: context.type.caption.copyWith(
                    color: context.colors.foregroundMutedOnTint,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _leading(BuildContext context) {
    if (thumbnail != null) {
      return ThumbnailImage(
        image: thumbnail!,
        size: _thumb,
        borderRadius: BorderRadius.circular(context.radii.radiusSmall),
      );
    }
    final colors = context.colors;
    final tint = swatch;
    return _ThumbBox(
      fill: tint == null ? colors.background : colors.statusFill(tint),
      child: Icon(
        icon ?? context.icons.link,
        size: context.iconSizes.lg,
        color: tint == null
            ? colors.foregroundMuted
            : colors.readableOn(tint, surfaces: [colors.statusFill(tint)]),
      ),
    );
  }
}

/// Bordered container + leading drag handle + trailing replace, retry and
/// remove, wrapped around the caller's tile content (or a skeleton / missing
/// / error stand-in). Replace comes first of the three: it is the row's
/// trigger, which Escape in its picker hands focus back to. [focusNode] is
/// Replace's, or the row's own where it has no Replace. That one is no Tab stop.
class const _SelectedRow({
  required final int index,
  required final bool reorderable,
  required final bool invalid,
  required final Widget child,
  final VoidCallback? onReplace,
  final bool? replaceExpanded,
  final FocusNode? focusNode,
  final VoidCallback? onRemove,
  final VoidCallback? onRetry,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final l10n = context.adminL10n;
    final ownFocus = onReplace == null ? focusNode : null;
    final row = FieldChrome(
      invalid: invalid,
      padding: const EdgeInsets.all(AdminSpacing.md),
      child: Row(
        children: [
          if (reorderable)
            ReorderableDragStartListener(
              index: index,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(end: AdminSpacing.sm),
                child: Icon(
                  context.icons.dragHandle,
                  size: context.iconSizes.md,
                  color: context.colors.foregroundFaint,
                ),
              ),
            ),
          Expanded(child: child),
          if (onReplace != null) ...[
            const Gap(AdminSpacing.md),
            CircleButton(
              icon: context.icons.replace,
              onTap: onReplace!,
              label: l10n.fields.replaceReference,
              expanded: replaceExpanded,
              focusNode: focusNode,
            ),
          ],
          if (onRetry != null) ...[
            const Gap(AdminSpacing.md),
            CircleButton(
              icon: context.icons.retry,
              onTap: onRetry!,
              label: l10n.retry,
            ),
          ],
          if (onRemove != null) ...[
            const Gap(AdminSpacing.md),
            CircleButton(
              icon: context.icons.close,
              onTap: onRemove!,
              label: l10n.remove,
            ),
          ],
        ],
      ),
    );
    return Focus(
      focusNode: ownFocus,
      canRequestFocus: ownFocus != null,
      skipTraversal: true,
      includeSemantics: false,
      child: row,
    );
  }
}

class const _MissingRow({required final String id}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _ThumbBox(
          fill: context.colors.background,
          child: Icon(
            context.icons.linkBroken,
            size: context.iconSizes.lg,
            color: context.colors.foregroundMuted,
          ),
        ),
        const Gap(AdminSpacing.lg),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.adminL10n.fields.unavailable,
                style: context.type.bodyStrong.copyWith(
                  color: context.colors.foregroundMuted,
                ),
              ),
              const Gap(AdminSpacing.xxs),
              Text(
                id,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.caption.copyWith(
                  color: context.colors.foregroundMuted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class const _ErrorRow({
  required final String id,
  required final VoidCallback onRetry,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Row(
      children: [
        _ThumbBox(
          fill: colors.statusFill(colors.danger),
          border: colors.statusBorder(colors.danger),
          child: Icon(
            context.icons.error,
            size: context.iconSizes.lg,
            color: colors.dangerText,
          ),
        ),
        const Gap(AdminSpacing.lg),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.adminL10n.couldNotLoad,
                style: context.type.bodyStrong.copyWith(
                  color: colors.dangerText,
                ),
              ),
              const Gap(AdminSpacing.xxs),
              Text(
                id,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.caption.copyWith(
                  color: colors.foregroundMuted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class const _SkeletonRow() extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return const SkeletonGroup(
      child: Row(
        children: [
          Skeleton(width: _thumb, height: _thumb),
          Gap(AdminSpacing.lg),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Skeleton(width: 140, height: 10),
                Gap(AdminSpacing.md),
                Skeleton(width: 90, height: 9),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The add trigger: an [AddRowButton] with the link glyph that opens the
/// picker — on Enter and Space, or ArrowDown as a field trigger does.
class const _AddTrigger({
  required final String label,
  required final PopoverController controller,
  required final FocusNode focusNode,
  required final VoidCallback onToggle,
}) extends StatelessWidget {
  void _open() {
    if (!controller.isOpen) onToggle();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = FieldStateScope.of(context).enabled;
    return CallbackShortcuts(
      bindings: {
        if (enabled) ...{
          const SingleActivator(LogicalKeyboardKey.arrowDown): _open,
          const SingleActivator(LogicalKeyboardKey.arrowDown, alt: true): _open,
        },
      },
      child: AddRowButton(
        label: label,
        icon: context.icons.addLink,
        focusNode: focusNode,
        expanded: controller.isOpen,
        onPressed: enabled ? onToggle : null,
      ),
    );
  }
}

/// The picker popover: a search box over [search] with its own state machine —
/// loading / results / empty / error / load-more. The keys typed in the box
/// drive the rows under it.
class const _ReferencePicker<T, K extends Object>({
  required final FocusNode searchFocus,
  required final ReferenceSearch<T> search,
  required final K Function(T) idOf,
  required final ReferenceTile<T> tile,
  required final Set<K> selectedIds,
  required final bool single,
  required final int? maxItems,
  required final String hint,
  required final ValueChanged<T> onSelect,
  required final ValueChanged<K> onDeselect,
  required final ValueChanged<String>? onCreate,
  required final bool Function(String text)? canCreate,
  required final String Function(String text)? createLabel,

  /// The text a record is being made of: its row waits.
  required final String? creating,

  /// The text a creation failed on: the picker shows the failure, opening
  /// on it.
  required final String? createFailed,
}) extends StatefulWidget {
  @override
  State<_ReferencePicker<T, K>> createState() => _ReferencePickerState<T, K>();
}

/// The rows of a picker that follow its results.
enum _After { loadMore, create }

class _ReferencePickerState<T, K extends Object>
    extends State<_ReferencePicker<T, K>> {
  final _controller = TextEditingController();
  late final Set<K> _selected = {...widget.selectedIds};
  late final _listbox = ListboxController(onActivate: _activate);

  /// What each row the listbox knows of stands for: a result's id, or an
  /// [_After].
  List<Object> _rows = const [];

  Timer? _debounce;
  int _req = 0;
  String _query = '';
  List<T> _results = [];
  String? _cursor;
  bool _loading = false;
  bool _loadingMore = false;
  bool _failed = false;

  /// The query [_results] answer.
  String? _answered;

  /// The text a creation failed on, until the user types.
  String? _createFailed;

  @override
  void initState() {
    super.initState();
    if (widget.createFailed case final text?) {
      _createFailed = text;
      _query = text;
      _controller.text = text;
    }
    _run(reset: true);
  }

  @override
  void didUpdateWidget(_ReferencePicker<T, K> old) {
    super.didUpdateWidget(old);
    final failed = widget.createFailed;
    if (failed != null && failed != old.createFailed) _createFailed = failed;
    _updateRows();
  }

  /// Hands the listbox the rows as they are now. The highlight stays on the
  /// row it is on, wherever that has gone: results that load above the row
  /// that creates a record must not slip under Enter. From the row that loads
  /// more it goes to the first of what is loaded, which takes its place.
  ///
  /// With [answered] they are another search's, and the highlight is on the
  /// chosen one, else on the first.
  void _updateRows({bool answered = false}) {
    final at = _listbox.highlighted;
    final was = at == null ? null : _rows[at];
    _rows = [
      for (final item in _results) widget.idOf(item),
      if (_results.isNotEmpty && _cursor != null) _After.loadMore,
      if (_createText != null) _After.create,
    ];
    if (answered) {
      _listbox.reset(
        _rows.length,
        selected: widget.single ? _rows.indexWhere(_selected.contains) : null,
        enabledOf: _canPick,
      );
      return;
    }
    _listbox.update(_rows.length, enabledOf: _canPick);
    if (was != null && was != _After.loadMore) {
      final now = _rows.indexOf(was);
      if (now >= 0 && now != _listbox.highlighted) {
        _listbox.highlight(now, keyboard: _listbox.highlightFromKeyboard);
      }
    }
  }

  /// Whether the highlight can be on row [index]: on any but a result past
  /// the cap, once the rows answer what is typed. The one that loads more keeps
  /// it as it loads, and the one that creates a record as it is made.
  bool _canPick(int index) {
    if (_answered != _query) return false;
    final row = _rows[index];
    return row is _After || _selected.contains(row) || !_atCap;
  }

  void _activate(int index) {
    switch (_rows[index]) {
      case _After.loadMore:
        if (!_loadingMore) _run(reset: false);
      case _After.create:
        _create();
      case _:
        _tap(_results[index]);
    }
  }

  KeyEventResult _onSearchKey(FocusNode _, KeyEvent event) {
    // The keys are an input method's while it composes a word.
    if (_controller.value.isComposingRangeValid) return KeyEventResult.ignored;
    final result = _listbox.handleKey(event, textInput: true);
    final enter =
        event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter;
    // Enter with nothing to pick stays in the box.
    return enter ? KeyEventResult.handled : result;
  }

  /// The search text, trimmed, once the search has answered it, when
  /// [_ReferencePicker.onCreate] can make a record of it.
  String? get _offered {
    if (widget.onCreate == null || _loading || _failed) return null;
    final text = _query.trim();
    if (text.isEmpty || _answered != _query) return null;
    if (!(widget.canCreate?.call(text) ?? true)) return null;
    return text;
  }

  /// The text the creating row stands for: the one being made, else the
  /// one offered.
  String? get _createText => widget.creating ?? _offered;

  void _create() {
    if (widget.creating != null) return;
    if (_offered case final text?) widget.onCreate!(text);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _listbox.dispose();
    super.dispose();
  }

  void _onQuery(String q) {
    setState(() {
      _query = q;
      _createFailed = null;
      _updateRows();
    });
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 250),
      () => _run(reset: true),
    );
  }

  Future<void> _run({required bool reset}) async {
    var token = ++_req;
    final query = _query;
    setState(() {
      _failed = false;
      if (reset) {
        _loading = true;
        _results = [];
        _cursor = null;
        _updateRows();
      } else {
        _loadingMore = true;
      }
    });
    try {
      var page = await widget.search(_query, cursor: reset ? null : _cursor);
      if (token != _req || !mounted) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        _results = reset ? page.items : [..._results, ...page.items];
        _cursor = page.nextCursor;
        _answered = query;
        _updateRows(answered: reset);
      });
    } catch (_) {
      if (token != _req || !mounted) return;
      setState(() {
        _loading = false;
        _loadingMore = false;
        _failed = true;
        _updateRows();
      });
    }
  }

  void _tap(T item) {
    if (widget.single) {
      widget.onSelect(item);
      return;
    }
    var id = widget.idOf(item);
    if (_selected.contains(id)) {
      widget.onDeselect(id);
      setState(() {
        _selected.remove(id);
        _updateRows();
      });
    } else if (!_atCap) {
      widget.onSelect(item);
      setState(() {
        _selected.add(id);
        _updateRows();
      });
    }
  }

  bool get _atCap =>
      !widget.single &&
      widget.maxItems != null &&
      _selected.length >= widget.maxItems!;

  @override
  Widget build(BuildContext context) {
    return PopoverMenuSurface(
      width: 360,
      maxHeight: 400,
      // The results scroll in the room there is beside the row or the
      // button that opened the picker, which it covers only in a window too
      // short to show a few of them beside it.
      fitAvailableHeight: true,
      leastHeight: 5 * context.sizes.medium,
      // A click on a row leaves the keyboard in the search box.
      child: TextFieldTapRegion(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _searchBox(),
            Divider(height: 1, thickness: 1, color: context.colors.separator),
            Flexible(
              child: _results.isEmpty
                  ? (_createText == null ? _placeholder() : _createRow(0))
                  : _list(),
            ),
          ],
        ),
      ),
    );
  }

  /// The search box, drawn as a listbox menu's filter box is.
  Widget _searchBox() {
    return Padding(
      padding: EdgeInsets.all(listboxFilterInset(context)),
      // The field's own state is not the box's.
      child: FieldStateScope(
        child: ChromelessFieldScope.reset(
          child: Focus(
            canRequestFocus: false,
            skipTraversal: true,
            includeSemantics: false,
            onKeyEvent: _onSearchKey,
            child: KeptSelection(
              builder: (context, selectAllOnFocus) => TextField(
                controller: _controller,
                focusNode: widget.searchFocus,
                autofocus: true,
                onChanged: _onQuery,
                // Enter on an on-screen keyboard, which closes it over the
                // results. With nothing found it creates what was searched
                // for.
                onSubmitted: (_) {
                  if (_results.isEmpty) _create();
                },
                style: fieldTextStyle(context),
                decoration: fieldInputDecoration(
                  context,
                  hint: widget.hint,
                  size: ControlSize.small,
                  leadingIcon: context.icons.search,
                  suffix: _loading
                      ? Spinner(size: context.sizes.fieldIcon, announce: false)
                      : null,
                ),
                selectAllOnFocus: selectAllOnFocus,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _placeholder() {
    if (_loading) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AdminSpacing.xxl),
        child: Center(child: Spinner(size: context.iconSizes.lg)),
      );
    }
    final l10n = context.adminL10n;
    if (_failed) return _message(l10n.searchFailed, retry: true);
    if (_query.trim().isEmpty) return _message(l10n.fields.typeToSearch);
    return _message(l10n.noResults);
  }

  Widget _message(String text, {bool retry = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: AdminSpacing.xl,
        horizontal: AdminSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            text,
            textAlign: TextAlign.center,
            style: context.type.bodySmall.copyWith(
              color: context.colors.foregroundMuted,
            ),
          ),
          if (retry) ...[
            const Gap(AdminSpacing.md),
            Button.ghost(
              context.adminL10n.retry,
              size: ControlSize.small,
              onPressed: () => _run(reset: true),
            ),
          ],
        ],
      ),
    );
  }

  Widget _list() {
    return Listbox(
      controller: _listbox,
      padding: const EdgeInsets.symmetric(vertical: AdminSpacing.xs),
      itemCount: _rows.length,
      itemBuilder: (context, i) => switch (_rows[i]) {
        _After.loadMore => _loadMore(i),
        _After.create => _createRow(i),
        _ => _resultRow(i, _results[i]),
      },
    );
  }

  /// Row [index], over [fill]: [child] in an ink that calls [onTap].
  ///
  /// The pointer and the keys share one highlight, so what is drawn under the
  /// pointer is the listbox's and not the ink's. The fill is the ink's own
  /// Material, so its focus and its splash show over it.
  Widget _row(
    int index, {
    Color fill = Colors.transparent,
    required VoidCallback? onTap,
    required Widget child,
  }) {
    return ListenableBuilder(
      listenable: _listbox,
      builder: (context, child) => Material(
        color: _listbox.highlighted == index
            ? Color.alphaBlend(context.colors.hoverOverlay, fill)
            : fill,
        child: child,
      ),
      // Movement, not entry: a row the list scrolls under a still pointer
      // must not take the highlight from the keyboard.
      child: MouseRegion(
        onHover: (_) => _listbox.highlight(index),
        child: InkWell(
          onTap: onTap,
          onFocusChange: (focused) {
            if (focused) _listbox.highlight(index);
          },
          mouseCursor: WidgetStateMouseCursor.clickable,
          hoverColor: Colors.transparent,
          child: child,
        ),
      ),
    );
  }

  Widget _resultRow(int index, T item) {
    var id = widget.idOf(item);
    var selected = _selected.contains(id);
    var inert = !selected && _atCap;
    var row = _row(
      index,
      fill: selected ? context.colors.primaryFaint : Colors.transparent,
      onTap: inert ? null : () => _tap(item),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AdminSpacing.lg,
          vertical: AdminSpacing.md,
        ),
        child: Row(
          children: [
            Expanded(
              child: Opacity(
                opacity: inert ? context.colors.stateLayer.disabledContent : 1,
                child: SelectionContainer.disabled(
                  child: widget.tile(context, item),
                ),
              ),
            ),
            const Gap(AdminSpacing.md),
            if (widget.single)
              Icon(
                selected ? context.icons.done : null,
                size: context.iconSizes.lg,
                color: context.colors.primaryText,
              )
            else
              // Drawn only: the row is the control.
              IgnorePointer(
                child: ExcludeFocus(
                  child: ExcludeSemantics(
                    child: Check(value: selected, readOnly: !inert),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    return Semantics(
      container: true,
      selected: widget.single ? selected : null,
      checked: widget.single ? null : selected,
      enabled: !inert,
      child: row,
    );
  }

  /// The option that creates what was searched for: "Create “text”", or,
  /// once that failed, "Couldn’t create “text”" over "Retry".
  Widget _createRow(int index) {
    final text = _createText!;
    final colors = context.colors;
    final busy = text == widget.creating;
    final failed = !busy && text == _createFailed;
    final label = ListboxCreateOption.labelOf(
      context,
      text,
      label: widget.createLabel?.call(text),
      failed: failed,
    );
    final Widget content;
    if (failed) {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label, style: context.type.fieldText),
          Text(
            context.adminL10n.retry,
            style: context.type.bodySmall.copyWith(
              color: colors.foregroundMuted,
            ),
          ),
        ],
      );
    } else {
      content = ListboxCreateOption.title(context, label, text);
    }
    return Semantics(
      button: true,
      enabled: !busy,
      liveRegion: failed,
      label: label,
      excludeSemantics: true,
      child: _row(
        index,
        onTap: busy ? null : _create,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AdminSpacing.lg,
            vertical: AdminSpacing.md,
          ),
          child: Row(
            children: [
              if (busy)
                Spinner(size: context.iconSizes.lg, announce: false)
              else
                Icon(
                  failed ? context.icons.error : context.icons.add,
                  size: context.iconSizes.lg,
                  color: failed ? colors.dangerText : colors.primaryText,
                ),
              const Gap(AdminSpacing.md),
              Expanded(child: SelectionContainer.disabled(child: content)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _loadMore(int index) {
    if (_loadingMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AdminSpacing.lg),
        child: Center(child: Spinner(size: context.iconSizes.md)),
      );
    }
    return _row(
      index,
      onTap: () => _run(reset: false),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AdminSpacing.lg),
        child: Center(
          child: SelectionContainer.disabled(
            child: Text(
              context.adminL10n.loadMore,
              style: context.type.weighted(
                context.type.bodySmall.copyWith(
                  color: context.colors.primaryText,
                ),
                FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The side of a reference row's leading thumbnail.
const _thumb = 36.0;

/// A reference row's leading square: [fill] under a hairline [border] (the
/// theme's border when null), on the small radius, holding [child].
class const _ThumbBox({
  required final Color fill,
  final Color? border,
  required final Widget child,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: _thumb,
      height: _thumb,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(context.radii.radiusSmall),
        border: Border.all(color: border ?? context.colors.border),
      ),
      child: child,
    );
  }
}
