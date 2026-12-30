/// @docImport '../../theme/palette.dart';
/// @docImport 'collection_table.dart';
library;

import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/pointer.dart';
import '../../common/ui/checkbox.dart';
import '../../common/ui/delayed_loading.dart';
import '../../common/ui/empty_state.dart';
import '../../common/ui/focus_ring.dart';
import '../../common/ui/keyboard_focus.dart';
import '../../common/ui/press_focus.dart';
import '../../common/ui/skeleton.dart';
import '../../common/ui/tappable.dart';
import '../../l10n/admin_ui_localizations.dart';
import '../../theme/spacing.dart';
import '../../theme/tokens.dart';
import '../collection_position.dart';
import 'return_focus.dart';
import 'row_ticks.dart';
import 'start_scroll_controller.dart';
import 'view_support.dart';

/// A presentational card/grid view of a collection — the gallery counterpart to
/// `CollectionTable`, fed by the same data. Each row is rendered by the caller's
/// [cardBuilder] inside shared card chrome (border, hover lift, selected tint
/// and ring).
///
/// Pure View: plain [rows] in, intent out via callbacks. No fetching, no global
/// reads. The grid reflows to as many columns as fit at [minTileWidth] and
/// builds only the tiles in view. Tiles share one width; with a [tileHeight]
/// every tile takes it, and without one each row of tiles stretches to its
/// tallest card, so the bottoms line up.
///
/// Selection is controlled: pass [selected] + [onSelectionChanged]. Rows are
/// told apart by [rowKey] (by `==` without one). A corner checkbox shows
/// under the pointer and while the card holds focus, on every card once
/// anything is selected, and always under touch. A long press toggles a
/// card; from the keyboard Space toggles the focused card and Enter opens it.
/// With Shift, a click on a checkbox or Space takes every card from the last
/// one ticked, as in a `CollectionTable`; Ctrl+A or ⌘A ticks the cards of the
/// page and Escape clears the selection. A mouse click on a card puts the
/// keyboard on it, with no ring until a key is pressed. A field or a button in a card
/// keeps its own keys.
///
/// The checkbox stands over the card's top-start corner, on a chip that
/// keeps it legible over a cover image. A card whose first line would run
/// under it reads [checkRoomOf] and starts that line past it.
///
/// [onCardTap] opens a card, and [canOpen] leaves out the rows that have
/// nothing to open yet, such as an upload still on its way.
///
/// [loading]/[empty]/[error] drive the body state ([error] takes precedence,
/// then [loading]). A load that runs past 150ms shows a top progress bar and
/// dims the cards, which take no input until it lands; the first load
/// sketches skeleton cards. An empty result reads "No results" with a "Clear
/// filters" action ([onClearFilters]) while [filtered], and [empty] (by
/// default "Nothing here yet") otherwise.
///
/// **Coming back.** A card view that gives its place to the page of a card
/// it opened, and is built again when that page is left, can stand where it
/// stood: [onLeave] says where that is as it goes, and [initialPosition]
/// starts the new one there, scrolled as it was and with the focus on that
/// card, ringed until the next click to say where the user came from.
class const CollectionCards<T>({
  super.key,
  required final List<T> rows,

  /// Builds a card's content, with the card's context, as
  /// `KanbanBoard.cardBuilder` does. A selected card is filled with
  /// [AdminPalette.tableRowSelected]: set muted secondary text on it — a SKU,
  /// a caption — in [AdminPalette.foregroundMutedOnTint], which reads there
  /// as it does on the surface.
  required final Widget Function(BuildContext context, T row) cardBuilder,

  /// Opens a card. The tap is named for what the view draws: a table's
  /// `onRowTap`, a card view's or a board's `onCardTap`.
  final void Function(T row)? onCardTap,

  /// Whether [onCardTap] opens [row]; null opens every row. A card that does
  /// not open is content, not a control: no hand, no hover lift, no Tab stop
  /// and no button for assistive technology. Under a selection its tap still
  /// selects it.
  final bool Function(T row)? canOpen,

  /// The address of the page [onCardTap] opens for a row, such as
  /// `/orders/42`, which makes its card a link in a browser; see
  /// [Tappable.uri]. Null, or null for a row, is no link.
  final Uri? Function(T row)? cardUri,

  /// Identifies a row across reloads — a record id — so a refetch that
  /// returns fresh objects keeps its selection.
  final Object Function(T row)? rowKey,
  final Set<T>? selected,
  final ValueChanged<Set<T>>? onSelectionChanged,
  final bool loading = false,
  final Widget? empty,

  /// Whether a search or filter narrows [rows]; see [CollectionCards].
  final bool filtered = false,
  final VoidCallback? onClearFilters,
  final Widget? error,

  /// Smallest a tile may get before the grid drops a column.
  final double minTileWidth = 240,

  /// Fixed tile height, or null to size each row of tiles to its tallest card.
  final double? tileHeight,
  final double spacing = AdminSpacing.xl,
  final EdgeInsetsGeometry padding = const EdgeInsets.all(AdminSpacing.xl),

  /// Where the view starts, once it has rows: scrolled to
  /// [CollectionPosition.offset], with the focus on the card
  /// [CollectionPosition.opened] if nothing else holds it. Read once, as
  /// the view is first built.
  final CollectionPosition? initialPosition,

  /// Called as the view leaves the screen, with where it stands — for the
  /// view built in its place to start there through [initialPosition].
  final ValueChanged<CollectionPosition>? onLeave,

  /// What names the rows asked for; when it changes, the cards scroll back
  /// to the top. See [CollectionTable.scrollToTopOn].
  final Object? scrollToTopOn,

  /// Whether the grid is as tall as its cards, up to the height it is
  /// given, rather than filling that height: for cards in a page that
  /// scrolls. See [CollectionTable.shrinkWrap].
  final bool shrinkWrap = false,
}) extends StatefulWidget {
  /// The corner of the card around [context] that its selection check
  /// takes, measured from the card's top-start corner and with the space to
  /// keep after the check: content on the lines the check stands on starts
  /// past its width, and content under the check starts below its height.
  ///
  /// It is [Size.zero] on a card that cannot be selected, and outside a
  /// card, so a card's content needs no flag of its own to know. It is the
  /// same whether the check shows or not: on a card that can be selected it
  /// comes and goes with the pointer.
  ///
  /// A card that pads its content by `inset` starts its first line clear of
  /// the check with:
  ///
  /// ```dart
  /// final check = CollectionCards.checkRoomOf(context);
  /// Row(children: [
  ///   if (check.width > inset) Gap(check.width - inset),
  ///   Text(title),
  /// ]);
  /// ```
  ///
  /// A card with a cover image leaves the check over it, which is what its
  /// chip is for.
  static Size checkRoomOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_CheckRoom>()?.room ??
      Size.zero;

  @override
  State<CollectionCards<T>> createState() => _CollectionCardsState<T>();
}

class _CollectionCardsState<T> extends State<CollectionCards<T>> {
  final _scroll = StartScrollController();

  /// [CollectionCards.initialPosition] until there are cards to start from.
  CollectionPosition? _start;

  /// The card opened last, by its key.
  Object? _opened;

  /// The focus of each card on screen, by its key.
  final _tileFocus = <Object?, FocusNode>{};

  @override
  void initState() {
    super.initState();
    _start = widget.initialPosition;
  }

  @override
  void didUpdateWidget(CollectionCards<T> old) {
    super.didUpdateWidget(old);
    _ticks.sync();
    if (widget.scrollToTopOn != old.scrollToTopOn) {
      _start = null;
      _scroll.toTopAfterFrame();
    }
  }

  @override
  void deactivate() {
    widget.onLeave?.call(
      _start ?? CollectionPosition(offset: _scroll.lastPixels, opened: _opened),
    );
    super.deactivate();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Takes up [_start] as the first cards are built.
  void _startFrom(CollectionPosition start) {
    _start = null;
    _scroll.start = start.offset;
    final opened = _opened = start.opened;
    if (opened != null) {
      focusOnReturn(context, () {
        final card = _tileFocus[opened];
        if (card == null) return;
        card.requestFocus();
        KeyboardFocus.instance.showUntilPress();
      });
    }
  }

  /// Whether the last pointer on the grid was a finger or a pen; null until
  /// one lands.
  bool? _touch;

  /// Whether the pointer is coarse — the last one was a finger or a pen, or
  /// none has landed on a touch-first platform. The checkboxes then stay up,
  /// as there is no hover to reveal them.
  bool get _coarse => _touch ?? coarsePointerByDefault;

  bool get _selectable =>
      widget.selected != null && widget.onSelectionChanged != null;

  Object? _key(T row) => widget.rowKey == null ? row : widget.rowKey!(row);

  late final _ticks = RowTicks<T>(
    rows: () => widget.rows,
    ticked: () => widget.selected ?? const {},
    keyOf: _key,
    onChanged: (rows) => widget.onSelectionChanged!(rows),
  );

  /// A key on a card or its checkbox.
  KeyEventResult _onCardKey(T row, KeyEvent event) {
    if (event is KeyUpEvent || !_selectable) return KeyEventResult.ignored;
    // Held, a key acts once: the next Space would open the card.
    final repeat = event is KeyRepeatEvent;
    final keyboard = HardwareKeyboard.instance;
    final alt = keyboard.isAltPressed;
    final ctrl = keyboard.isControlPressed || keyboard.isMetaPressed;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.space when !alt && !ctrl:
        if (!repeat) _ticks.press(row);
      case LogicalKeyboardKey.keyA
          when ctrl && !alt && !keyboard.isShiftPressed:
        if (!repeat) _ticks.setAll(true);
      case LogicalKeyboardKey.escape
          when !repeat && widget.selected!.isNotEmpty:
        _ticks.clear();
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  void _onPointerDown(PointerDownEvent event) {
    final coarse = isCoarsePointer(event.kind);
    if (coarse != _touch) setState(() => _touch = coarse);
  }

  int _columns(double available) {
    final inner = available - widget.padding.horizontal + widget.spacing;
    final n = (inner / (widget.minTileWidth + widget.spacing)).floor();
    return n < 1 ? 1 : n;
  }

  double _tileWidth(double available, int cols) {
    final inner = available - widget.padding.horizontal;
    return math.max(0, (inner - widget.spacing * (cols - 1)) / cols);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: _onPointerDown,
      child: DelayedLoading(
        loading: widget.loading,
        builder: (context, show) {
          final hasRows = widget.rows.isNotEmpty;
          if (widget.error != null || (!hasRows && !widget.loading)) {
            _start = null;
          }
          final shrinkWrap = widget.shrinkWrap;
          // Shrink-wrapped, a message is as tall as it, not the room.
          final heightFactor = shrinkWrap ? 1.0 : null;
          final Widget body;
          if (widget.error != null) {
            body = Center(heightFactor: heightFactor, child: widget.error!);
          } else if (!hasRows) {
            body = !widget.loading
                ? Center(heightFactor: heightFactor, child: _empty())
                : (show ? _skeleton() : const SizedBox.shrink());
          } else {
            body = _grid();
          }
          final dim = show && hasRows && widget.error == null;
          return Stack(
            children: [
              if (shrinkWrap)
                SizedBox(width: double.infinity, child: body)
              else
                Positioned.fill(child: body),
              // Stale cards: dimmed, and out of reach until the load lands.
              if (dim)
                Positioned.fill(
                  child: ColoredBox(
                    // token-literal: the veil over stale cards
                    color: context.colors.surface.withValues(alpha: 0.45),
                  ),
                ),
              if (show)
                const PositionedDirectional(
                  top: 0,
                  start: 0,
                  end: 0,
                  child: TopProgressBar(),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _empty() {
    if (widget.filtered) {
      return NoResultsState(onClearFilters: widget.onClearFilters);
    }
    return widget.empty ??
        EmptyState(title: context.adminL10n.collection.nothingHereYet);
  }

  Widget _grid() {
    if (_start case final start?) _startFrom(start);
    final selectable = _selectable;
    final keys = selectable
        ? {for (final r in widget.selected!) _key(r)}
        : const <Object?>{};
    final checks = selectable && (keys.isNotEmpty || _coarse);

    Widget tile(int index) {
      final row = widget.rows[index];
      final selected = selectable && keys.contains(_key(row));
      final open = widget.onCardTap;
      final opens = open != null && (widget.canOpen?.call(row) ?? true);
      return _CardTile(
        // Keyed by record, so focus follows a card the list reorders.
        key: widget.rowKey == null ? null : ValueKey(_key(row)),
        index: index,
        selectable: selectable,
        selected: selected,
        showCheck: checks,
        rowKey: _key(row),
        focusRegistry: _tileFocus,
        onOpen: opens
            ? () {
                _opened = _key(row);
                open(row);
              }
            : null,
        uri: opens ? widget.cardUri?.call(row) : null,
        onToggle: selectable ? () => _ticks.press(row) : null,
        onKey: (event) => _onCardKey(row, event),
        child: Builder(builder: (context) => widget.cardBuilder(context, row)),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = _columns(constraints.maxWidth);
        final count = widget.rows.length;
        if (widget.tileHeight case final height?) {
          return GridView.builder(
            controller: _scroll,
            shrinkWrap: widget.shrinkWrap,
            padding: widget.padding,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: cols,
              mainAxisExtent: height,
              mainAxisSpacing: widget.spacing,
              crossAxisSpacing: widget.spacing,
            ),
            itemCount: count,
            itemBuilder: (context, i) => tile(i),
          );
        }
        final width = _tileWidth(constraints.maxWidth, cols);
        final rows = (count / cols).ceil();
        return ListView.builder(
          controller: _scroll,
          shrinkWrap: widget.shrinkWrap,
          padding: widget.padding,
          itemCount: rows,
          itemBuilder: (context, r) {
            final last = r == rows - 1;
            return Padding(
              padding: EdgeInsets.only(bottom: last ? 0 : widget.spacing),
              child: _EqualHeightRow(
                tileWidth: width,
                spacing: widget.spacing,
                children: [
                  for (
                    var i = r * cols;
                    i < math.min(count, (r + 1) * cols);
                    i++
                  )
                    tile(i),
                ],
              ),
            );
          },
        );
      },
    );
  }

  /// Placeholder cards for a first load: two rows of a cover and two lines.
  Widget _skeleton() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = _columns(constraints.maxWidth);
        final width = _tileWidth(constraints.maxWidth, cols);
        final radius = context.radii.radiusLarge;
        Widget card() => Container(
          width: width,
          height: widget.tileHeight,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: context.colors.surface,
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: context.colors.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.tileHeight == null)
                const Skeleton(height: 96, borderRadius: BorderRadius.zero)
              else
                const Expanded(
                  child: Skeleton(
                    height: double.infinity,
                    borderRadius: BorderRadius.zero,
                  ),
                ),
              Padding(
                padding: const EdgeInsets.all(AdminSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Skeleton(width: width * 0.6, height: 12),
                    const Gap(AdminSpacing.sm),
                    Skeleton(width: width * 0.35, height: 10),
                  ],
                ),
              ),
            ],
          ),
        );
        return SkeletonGroup(
          child: SingleChildScrollView(
            physics: const NeverScrollableScrollPhysics(),
            padding: widget.padding,
            child: Wrap(
              spacing: widget.spacing,
              runSpacing: widget.spacing,
              children: [for (var i = 0; i < cols * 2; i++) card()],
            ),
          ),
        );
      },
    );
  }
}

/// How far a card's selection check stands from the card's top and start
/// edges, and the space content keeps after it.
const _checkInset = AdminSpacing.md;
const _checkGap = AdminSpacing.md;

/// What a check's chip keeps around its box: the 18px box inset to the 24px
/// minimum target.
const _chipInset = 3.0;

/// The corner a selectable card's check takes under [context]'s theme, with
/// [_checkGap] after it: what [CollectionCards.checkRoomOf] answers on such
/// a card.
Size _checkRoom(BuildContext context) => Size.square(
  _checkInset + context.selectionStyle.checkSize + _chipInset * 2 + _checkGap,
);

/// Tells a card's content the corner its check takes.
class const _CheckRoom({required final Size room, required super.child})
    extends InheritedWidget {
  @override
  bool updateShouldNotify(_CheckRoom old) => old.room != room;
}

class const _CardTile({
  super.key,

  /// The row's position on the page, which names its checkbox.
  required final int index,
  required final bool selectable,
  required final bool selected,

  /// Keeps the checkbox up whatever the pointer and focus do.
  required final bool showCheck,

  /// The row's key, by which [focusRegistry] holds the card's focus.
  required final Object? rowKey,
  required final Map<Object?, FocusNode> focusRegistry,
  required final VoidCallback? onOpen,

  /// The page [onOpen] opens.
  required final Uri? uri,
  required final VoidCallback? onToggle,

  /// Answers a key on the card or its checkbox, not on a control in it.
  required final KeyEventResult Function(KeyEvent event) onKey,
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<_CardTile> createState() => _CardTileState();
}

/// A Tab stop that Enter opens and Space selects. Its selection checkbox —
/// the next Tab stop — shows under the pointer and while focus is on the card
/// or on it; the card's ring stays off while that checkbox holds focus.
class _CardTileState extends State<_CardTile> {
  /// Holds the card's Tab stop and its checkbox's as siblings: the checkbox
  /// sits inside the card's [Tappable] on screen, but is a Tab stop of its
  /// own, not a second stop on the card.
  final _within = FocusNode(debugLabel: 'card and its checkbox');

  /// The card's own Tab stop.
  final _focus = FocusNode(debugLabel: 'card');

  bool _focusWithin = false;

  /// Whether it is a press that gave the card the keyboard, which shows
  /// nothing of it then: neither the ring nor the checkbox.
  bool _pressed = false;

  /// Whether the card was opened: its ring shows as the focus comes back to
  /// it, although a click brought the user back.
  bool _marksReturn = false;

  /// A mouse press on a card that can be ticked takes the keyboard there, for
  /// the keys that tick others with it. A finger, which scrolls the cards too,
  /// leaves it to the field that has it, and the screen's keyboard up.
  void _onPointerDown(PointerDownEvent event) {
    if (isCoarsePointer(event.kind)) return;
    setState(() => _pressed = true);
    _marksReturn = false;
    focusOnPress(_focus, again: () => _pressed = true);
  }

  void _onFocusWithin(bool focused) {
    setState(() {
      _focusWithin = focused;
      if (!focused) _pressed = false;
    });
    if (!focused || !_marksReturn) return;
    _marksReturn = false;
    KeyboardFocus.instance.showUntilPress();
  }

  void _open() {
    _marksReturn = true;
    widget.onOpen!();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    // A control in the card's content keeps its keys.
    if (_focus.hasFocus && !_focus.hasPrimaryFocus) {
      return KeyEventResult.ignored;
    }
    final result = widget.onKey(event);
    if (_pressed &&
        (result == KeyEventResult.handled ||
            event.logicalKey == LogicalKeyboardKey.tab)) {
      setState(() => _pressed = false);
    }
    return result;
  }

  @override
  void initState() {
    super.initState();
    widget.focusRegistry[widget.rowKey] = _focus;
  }

  @override
  void didUpdateWidget(_CardTile old) {
    super.didUpdateWidget(old);
    if (old.rowKey != widget.rowKey) {
      _unregister(old);
      widget.focusRegistry[widget.rowKey] = _focus;
    }
  }

  @override
  void dispose() {
    _unregister(widget);
    _within.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _unregister(_CardTile tile) {
    if (identical(tile.focusRegistry[tile.rowKey], _focus)) {
      tile.focusRegistry.remove(tile.rowKey);
    }
  }

  /// Hidden, [child] takes no pointer: a click there opens the card.
  Widget _reveal(bool visible, Widget child) => IgnorePointer(
    ignoring: !visible,
    child: Opacity(
      opacity: visible ? 1 : 0,
      alwaysIncludeSemantics: true,
      child: child,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final radius = context.radii.radiusLarge;
    final selected = widget.selected;
    final toggle = widget.onToggle;
    final shape = BorderRadius.circular(radius);

    Widget tile = Tappable.states(
      // Without an open action, a tap selects.
      onTap: widget.onOpen == null ? toggle : _open,
      uri: widget.uri,
      focusNode: _focus,
      selected: widget.selectable ? selected : null,
      showFocusRing: false,
      builder: (context, states) {
        // The lift says a tap does something, so a card with no tap of its
        // own stays flat under the pointer.
        final hovered =
            states.contains(WidgetState.hovered) &&
            (widget.onOpen != null || toggle != null);
        return FocusRing(
          focused: states.contains(WidgetState.focused) && !_pressed,
          radius: radius,
          child: AnimatedContainer(
            duration: context.motion.fast,
            curve: context.motion.standard,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: selected ? colors.tableRowSelected : colors.surface,
              borderRadius: shape,
              border: Border.all(
                color: selected
                    ? colors.primary
                    : (hovered ? colors.border : colors.borderSubtle),
              ),
              boxShadow: hovered && !selected ? context.elevation.md : null,
            ),
            // The ring is drawn over the card, inside its edge, so selecting
            // never moves the content.
            foregroundDecoration: selected
                ? BoxDecoration(
                    borderRadius: shape,
                    border: Border.all(
                      color: colors.primary,
                      width: context.stroke.indicator,
                    ),
                  )
                : null,
            child: Stack(
              children: [
                _CheckRoom(
                  room: widget.selectable ? _checkRoom(context) : Size.zero,
                  child: widget.child,
                ),
                if (widget.selectable)
                  PositionedDirectional(
                    top: _checkInset,
                    start: _checkInset,
                    child: _reveal(
                      widget.showCheck ||
                          hovered ||
                          selected ||
                          (_focusWithin && !_pressed),
                      Focus(
                        parentNode: _within,
                        canRequestFocus: false,
                        skipTraversal: true,
                        child: _CheckChip(
                          value: selected,
                          label: context.adminL10n.collection.selectCard(
                            widget.index + 1,
                          ),
                          onChanged: (_) => toggle?.call(),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );

    if (toggle != null) {
      tile = Listener(
        onPointerDown: _onPointerDown,
        child: GestureDetector(
          excludeFromSemantics: true,
          onLongPress: toggle,
          child: tile,
        ),
      );
    }

    return Focus(
      focusNode: _within,
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: _onFocusWithin,
      onKeyEvent: _onKey,
      child: tile,
    );
  }
}

/// The selection checkbox sits on a small opaque chip so it stays legible over
/// whatever the card paints behind it (a cover image, a colour block). The
/// whole 24px chip is the checkbox — its target, its focus ring and its hover
/// — so it meets the minimum target size the 18px box alone would miss.
class const _CheckChip({
  required final bool value,
  required final String label,
  required final ValueChanged<bool>? onChanged,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final radius = context.radii.radius;
    final changed = onChanged;
    return Tappable.states(
      onTap: changed == null ? null : () => changed(!value),
      checked: value,
      semanticLabel: label,
      focusRadius: radius,
      builder: (context, states) => Container(
        padding: const EdgeInsets.all(_chipInset),
        decoration: BoxDecoration(
          color: states.contains(WidgetState.hovered)
              ? Color.alphaBlend(colors.hoverOverlay, colors.surface)
              : colors.surface,
          borderRadius: BorderRadius.circular(radius),
          boxShadow: context.elevation.sm,
        ),
        // Drawn only: the chip is the control.
        child: ExcludeFocus(
          child: ExcludeSemantics(
            child: IgnorePointer(child: Check(value: value, readOnly: true)),
          ),
        ),
      ),
    );
  }
}

/// One run of cards, each [tileWidth] wide and [spacing] apart, stretched to
/// the tallest of them — what a CSS grid row does. Each card is laid out
/// once at its own height to find the tallest, then again at least that
/// tall: not held to it, so a card whose content grows later (a font that
/// lands, an image that sizes it) lays the row out again rather than
/// overflowing the height it had.
class const _EqualHeightRow({
  required final double tileWidth,
  required final double spacing,
  required super.children,
}) extends MultiChildRenderObjectWidget {
  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderEqualHeightRow(
        tileWidth: tileWidth,
        spacing: spacing,
        textDirection: Directionality.of(context),
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderEqualHeightRow renderObject,
  ) {
    renderObject
      ..tileWidth = tileWidth
      ..spacing = spacing
      ..textDirection = Directionality.of(context);
  }
}

class _RowParentData extends ContainerBoxParentData<RenderBox> {}

class _RenderEqualHeightRow({
  required var double _tileWidth,
  required var double _spacing,
  required var TextDirection _textDirection,
}) extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _RowParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _RowParentData> {
  set tileWidth(double value) {
    if (value == _tileWidth) return;
    _tileWidth = value;
    markNeedsLayout();
  }

  set spacing(double value) {
    if (value == _spacing) return;
    _spacing = value;
    markNeedsLayout();
  }

  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _RowParentData) {
      child.parentData = _RowParentData();
    }
  }

  double get _contentWidth => childCount == 0
      ? 0
      : childCount * _tileWidth + (childCount - 1) * _spacing;

  double _tallest(double Function(RenderBox child) height) {
    var tallest = 0.0;
    var child = firstChild;
    while (child != null) {
      tallest = math.max(tallest, height(child));
      child = childAfter(child);
    }
    return tallest;
  }

  @override
  double computeMinIntrinsicWidth(double height) => _contentWidth;

  @override
  double computeMaxIntrinsicWidth(double height) => _contentWidth;

  @override
  double computeMinIntrinsicHeight(double width) =>
      _tallest((c) => c.getMinIntrinsicHeight(_tileWidth));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _tallest((c) => c.getMaxIntrinsicHeight(_tileWidth));

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final height = _tallest(
      (c) => c.getDryLayout(BoxConstraints.tightFor(width: _tileWidth)).height,
    );
    return constraints.constrain(Size(_width(constraints), height));
  }

  double _width(BoxConstraints constraints) => constraints.hasBoundedWidth
      ? constraints.maxWidth
      : constraints.constrainWidth(_contentWidth);

  @override
  void performLayout() {
    final natural = BoxConstraints.tightFor(width: _tileWidth);
    final height = constraints.constrainHeight(
      _tallest((c) {
        c.layout(natural, parentUsesSize: true);
        return c.size.height;
      }),
    );
    final width = _width(constraints);
    final rtl = _textDirection == TextDirection.rtl;
    var x = 0.0;
    var child = firstChild;
    while (child != null) {
      child.layout(
        BoxConstraints(
          minWidth: _tileWidth,
          maxWidth: _tileWidth,
          minHeight: height,
        ),
        parentUsesSize: true,
      );
      final data = child.parentData! as _RowParentData;
      data.offset = Offset(rtl ? width - x - _tileWidth : x, 0);
      x += _tileWidth + _spacing;
      child = data.nextSibling;
    }
    size = constraints.constrain(Size(width, height));
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
}
