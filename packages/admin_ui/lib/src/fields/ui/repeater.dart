import 'dart:math' as math;

import 'package:flutter/foundation.dart' show internal;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/ui/enter_keeps_focus.dart';
import '../../common/ui/field_chrome.dart';
import '../../common/ui/icon_action.dart';
import '../../common/ui/panel.dart';
import '../../common/ui/text_selection_area.dart';
import '../../l10n/admin_ui_localizations.dart';
import '../../theme/spacing.dart';
import '../../theme/tokens.dart';
import 'field_primitives.dart';

/// A repeatable list of sub-records — a gallery's captions, a page's FAQ items,
/// a product's variants. Index-based like `ListView.builder`: the caller owns
/// the list and passes [itemCount] + [itemBuilder]; the Repeater supplies the
/// per-item chrome (drag handle, remove) plus an [AddRowButton] and an empty
/// state.
///
/// Reordering turns on when [onReorder] is given (and there's more than one
/// item). For correct drag animations, give each item a stable identity via
/// [keyForItem]; the default falls back to the index.
///
/// Removing a row of a list that reorders from its remove action, with the
/// keyboard, goes on to that of the row that takes its place, else to that of
/// the last row, else to the add button, unless the app gives the keyboard to
/// another control. A row that goes while the keyboard is in one of its fields
/// leaves it in its place, where Tab goes on and no key does anything. In a
/// list that does not reorder, only its last row hands the keyboard on, to the
/// remove action of the row before.
///
/// With [onReorder] the rows are in a scroll view that scrolls nothing,
/// whatever their number, so the list cannot be measured by an
/// [IntrinsicHeight].
///
/// Under a read-only or disabled [FieldStateScope] (a read-only form, say)
/// the rows show without the add, remove and reorder actions, as if none of
/// [onAdd], [onRemove] and [onReorder] were given. Under an invalid one (a
/// list its rules want a row in) the default empty state takes the field's
/// error edge, as an invalid input's box does.
class const Repeater({
  super.key,
  required final int itemCount,
  required final Widget Function(BuildContext context, int index) itemBuilder,

  /// Stable per-item key. Defaults to `ValueKey(index)` — fine visually, but
  /// supply a real identity so reorder animations track the right row, and
  /// what a row's fields hold (the keyboard, a selection) goes where it goes.
  final Key Function(int index)? keyForItem,

  /// Called when a row is dragged to a new position. `newIndex` is the final
  /// resting index (already adjusted for the removed row) — just
  /// `items.insert(newIndex, items.removeAt(oldIndex))`.
  final void Function(int oldIndex, int newIndex)? onReorder,
  final void Function(int index)? onRemove,

  /// The accessible name and tooltip of a row's remove action, so each one
  /// says which row it removes. Defaults to "Remove item 1", "Remove item 2"…
  /// in the app's language.
  final String Function(int index)? removeLabel,
  final VoidCallback? onAdd,

  /// The add button's label; null reads "Add item" in the app's language.
  final String? addLabel,

  /// Shown in place of the list when [itemCount] is 0. Defaults to a muted
  /// "No items yet." placeholder.
  final Widget? emptyState,

  /// Vertical gap between items.
  final double spacing = AdminSpacing.md,

  /// Called with the list's context as a row starts to be dragged, for what
  /// goes around that row until it is dropped: it is drawn over the page, out
  /// of the scopes the list is in.
  @internal
  final Widget Function(Widget row) Function(BuildContext list)? aroundDragged,
}) extends StatefulWidget {
  @override
  State<Repeater> createState() => _RepeaterState();
}

class _RepeaterState extends State<Repeater> {
  final _rows = <_ItemState>{};

  /// Where the keyboard is left when the list has no row any more.
  final _emptyFocus = FocusNode(debugLabel: 'Repeater', skipTraversal: true);

  final _addFocus = FocusNode(debugLabel: 'Repeater add');

  /// What goes around the row being dragged.
  Widget Function(Widget row)? _around;

  /// The row drawn over the page, while it is dragged and until it is dropped.
  _DragProxyState? _lifted;

  /// The row to leave out of this frame, and its height. As rows come or go,
  /// Flutter lets go of the one being dragged, but takes it from over the page
  /// only in the next frame, and it cannot be in both places.
  ({Key key, double? height})? _leftOut;

  bool _inTree = true;

  bool get _reorders => widget.onReorder != null;

  @override
  void didUpdateWidget(Repeater old) {
    super.didUpdateWidget(old);
    final lifted = _lifted;
    if (lifted == null || old.itemCount == widget.itemCount) return;
    final box = lifted.context.findRenderObject()! as RenderBox;
    _leftOut = (
      key: lifted.widget.rowKey,
      height: box.hasSize ? box.size.height : null,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _leftOut = null);
    });
  }

  @override
  void activate() {
    super.activate();
    _inTree = true;
  }

  @override
  void deactivate() {
    _inTree = false;
    super.deactivate();
  }

  @override
  void dispose() {
    _emptyFocus.dispose();
    _addFocus.dispose();
    super.dispose();
  }

  String _removeLabelOf(BuildContext context, int index) =>
      widget.removeLabel?.call(index) ??
      context.adminL10n.fields.removeItemAt(index + 1);

  /// The row at [index] has gone with the keyboard, which was on its remove
  /// action ([onRemove]) or elsewhere in it. Flutter would hand it to the
  /// control used before, or start again from the top of the page.
  void _onKeyboardGone(int index, {required bool onRemove}) {
    if (!_inTree) return;
    if (!_reorders && (index == 0 || index != widget.itemCount)) return;
    final page = FocusScope.of(context, createDependency: false);
    page.focusedChild?.unfocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !pageHasKeyboard(page) || handOver(page)) return;
      final at = math.min(index, widget.itemCount - 1);
      final row = _rows.where((row) => row.widget.index == at).firstOrNull;
      for (final node in [
        if (onRemove) row == null ? _addFocus : row._removeFocus,
        row?._focus ?? _emptyFocus,
      ]) {
        if (node.context?.mounted ?? false) return node.requestFocus();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final itemCount = widget.itemCount;
    final spacing = widget.spacing;
    final state = FieldStateScope.of(context);
    final editable = state.enabled && !state.readOnly;
    final reorderable = editable && itemCount > 1 && _reorders;
    final last = itemCount - 1;
    final onRemove = editable ? widget.onRemove : null;
    final onAdd = editable ? widget.onAdd : null;
    final keys = [
      for (var i = 0; i < itemCount; i++)
        widget.keyForItem?.call(i) ?? ValueKey(i),
    ];
    _Item row(int i, {Key? key}) => _Item(
      key: key,
      list: this,
      index: i,
      reorderable: reorderable,
      onRemove: onRemove,
      removeLabel: _removeLabelOf(context, i),
      child: widget.itemBuilder(context, i),
    );
    final addButton = AddRowButton(
      label: widget.addLabel ?? context.adminL10n.addItem,
      focusNode: _addFocus,
      onPressed: onAdd,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (itemCount == 0)
          Focus(
            focusNode: _emptyFocus,
            includeSemantics: false,
            child: widget.emptyState ?? const _Empty(),
          )
        else if (_reorders)
          // For one row and a list that cannot be edited too, so that the
          // rows keep what they hold as that changes.
          Actions(
            actions: {ScrollIntent: _ScrollPage(context)},
            child: ReorderableListView(
              shrinkWrap: true,
              primary: false,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              onReorderStart: (_) {
                _around = widget.aroundDragged?.call(context);
                // Flutter fails on a selected text that leaves the page and
                // comes back in one frame with other words, as a number does.
                letGoOfSelectionAround(context);
              },
              onReorderItem: reorderable ? widget.onReorder : (_, _) {},
              proxyDecorator: (child, index, _) => _DragProxy(
                list: this,
                rowKey: keys[index],
                child: _around?.call(child) ?? child,
              ),
              children: [
                for (var i = 0; i < itemCount; i++)
                  if (_leftOut case final row? when row.key == keys[i])
                    SizedBox(key: ObjectKey(this), height: row.height)
                  else
                    Padding(
                      key: keys[i],
                      padding: EdgeInsets.only(
                        bottom: reorderable || i != last ? spacing : 0,
                      ),
                      child: row(i),
                    ),
              ],
            ),
          )
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < itemCount; i++) ...[
                if (i > 0) Gap(spacing),
                row(i, key: keys[i]),
              ],
            ],
          ),
        if (onAdd != null) ...[
          if (itemCount > 0) Gap(spacing),
          if (_reorders) _PressedOnce(child: addButton) else addButton,
        ],
      ],
    );
  }
}

class const _Item({
  super.key,
  required final _RepeaterState list,
  required final int index,
  required final bool reorderable,
  required final void Function(int index)? onRemove,
  required final String removeLabel,
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<_Item> createState() => _ItemState();
}

class _ItemState extends State<_Item> {
  /// The row's own, around its controls: no Tab stop, and no key does anything
  /// on it.
  final _focus = FocusNode(debugLabel: 'Repeater row', skipTraversal: true);

  final _removeFocus = FocusNode(debugLabel: 'Repeater remove');

  /// The control of the row that had the keyboard as it left the tree.
  FocusNode? _focused;

  @override
  void initState() {
    super.initState();
    widget.list._rows.add(this);
  }

  @override
  void deactivate() {
    final page = FocusScope.of(context, createDependency: false);
    final focused = page.focusedChild;
    final own = [_removeFocus, _focus];
    _focused = [?focused, ...?focused?.ancestors].any(own.contains)
        ? focused
        : null;
    super.deactivate();
  }

  @override
  void dispose() {
    widget.list._rows.remove(this);
    if (_focused case final focused?) {
      widget.list._onKeyboardGone(
        widget.index,
        onRemove: focused == _removeFocus,
      );
    }
    _focus.dispose();
    _removeFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final onRemove = widget.onRemove;
    final row = Panel(
      padding: const EdgeInsets.symmetric(
        horizontal: AdminSpacing.md,
        vertical: AdminSpacing.lg,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.reorderable) ...[
            ReorderableDragStartListener(
              index: widget.index,
              child: MouseRegion(
                cursor: SystemMouseCursors.grab,
                child: Icon(
                  context.icons.dragHandle,
                  size: context.iconSizes.md,
                  color: context.colors.foregroundFaint,
                  semanticLabel: context.adminL10n.fields.moveItemAt(
                    widget.index + 1,
                  ),
                ),
              ),
            ),
            const Gap(AdminSpacing.sm),
          ],
          // The key keeps the row's state as the handle and the remove
          // action come and go.
          Expanded(key: const ValueKey('item'), child: widget.child),
          if (onRemove != null) ...[
            const Gap(AdminSpacing.sm),
            _PressedOnce(
              child: IconAction(
                context.icons.close,
                label: widget.removeLabel,
                size: IconActionSize.inline,
                danger: true,
                focusNode: _removeFocus,
                onPressed: () => onRemove(widget.index),
              ),
            ),
          ],
        ],
      ),
    );
    if (!widget.list._reorders) return row;
    return Focus(focusNode: _focus, includeSemantics: false, child: row);
  }
}

/// A button that Enter or Space presses once however long it is held: the
/// keyboard goes from a removed row to another button, which the repeats would
/// press.
class const _PressedOnce({required final Widget child})
    extends StatelessWidget {
  static KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) =>
      event is KeyRepeatEvent && event.logicalKey == LogicalKeyboardKey.space
      ? KeyEventResult.handled
      : dropHeldEnter(node, event);

  @override
  Widget build(BuildContext context) {
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      onKeyEvent: _onKeyEvent,
      child: child,
    );
  }
}

/// Has the action around the [list], Flutter's, the app's or a popover's, answer
/// Page Down from a control in a row, for the page or for a scroll view in the
/// row. Left alone it went to the rows' own scroll view, which has nowhere to
/// go.
class _ScrollPage(final BuildContext list) extends ContextAction<ScrollIntent> {
  BuildContext _from(ScrollIntent intent, BuildContext? context) {
    if (context == null) return list;
    final axis = axisDirectionToAxis(intent.direction);
    final page = Scrollable.maybeOf(list, axis: axis);
    var view = Scrollable.maybeOf(context, axis: axis);
    while (view != null && view != page) {
      final position = view.position;
      if (position.hasContentDimensions &&
          position.maxScrollExtent > position.minScrollExtent) {
        return view.notificationContext ?? context;
      }
      view = Scrollable.maybeOf(view.context, axis: axis);
    }
    return list;
  }

  @override
  bool isEnabled(ScrollIntent intent, [BuildContext? context]) =>
      switch (Actions.maybeFind<Intent>(list, intent: intent)) {
        final ContextAction<Intent> action => action.isEnabled(
          intent,
          _from(intent, context),
        ),
        final action => action?.isEnabled(intent) ?? false,
      };

  @override
  Object? invoke(ScrollIntent intent, [BuildContext? context]) =>
      Actions.of(list).invokeAction(
        Actions.find<Intent>(list, intent: intent),
        intent,
        _from(intent, context),
      );

  @override
  KeyEventResult toKeyEventResult(ScrollIntent intent, Object? result) =>
      Actions.find<Intent>(
        list,
        intent: intent,
      ).toKeyEventResult(intent, result);
}

/// A subtle floating look for the row being dragged.
class const _DragProxy({
  required final _RepeaterState list,
  required final Key rowKey,
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<_DragProxy> createState() => _DragProxyState();
}

class _DragProxyState extends State<_DragProxy> {
  final _selection = StaticSelectionContainerDelegate();

  @override
  void initState() {
    super.initState();
    widget.list._lifted = this;
  }

  @override
  void deactivate() {
    widget.list._lifted = null;
    super.deactivate();
  }

  @override
  void dispose() {
    _selection.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    var row = widget.child;
    // Where the page's text can be selected, so can the row's while it is over
    // the page: a list inside the row fails when it finds itself in no
    // selection after it was in one.
    if (SelectionContainer.maybeOf(widget.list.context) != null) {
      row = SelectionContainer(delegate: _selection, child: row);
    }
    return Material(
      color: Colors.transparent,
      elevation: 6,
      // token-literal: the lifted item's shadow
      shadowColor: context.colors.shadow.withValues(alpha: 0.18),
      borderRadius: BorderRadius.circular(context.radii.radiusLarge),
      child: row,
    );
  }
}

class const _Empty() extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final empty = Panel(
      padding: const EdgeInsets.symmetric(vertical: AdminSpacing.xl),
      child: Center(
        child: Text(
          context.adminL10n.fields.noItemsYet,
          style: context.type.bodyMuted,
        ),
      ),
    );
    if (!FieldStateScope.of(context).invalid) return empty;
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(context.radii.radiusLarge),
        border: Border.all(
          color: context.colors.danger,
          width: context.stroke.fieldError,
        ),
      ),
      child: empty,
    );
  }
}
