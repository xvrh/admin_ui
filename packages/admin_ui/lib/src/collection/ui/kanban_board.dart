import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/drag_escape.dart';
import '../../common/edge_scroll.dart';
import '../../common/pointer.dart';
import '../../common/text_metrics.dart';
import '../../common/ui/focus_ring.dart';
import '../../common/ui/icon_action.dart';
import '../../common/ui/menu.dart';
import '../../common/ui/popover.dart';
import '../../common/ui/tappable.dart';
import '../../l10n/admin_ui_localizations.dart';
import '../../l10n/formats.dart';
import '../../theme/sizes.dart';
import '../../theme/spacing.dart';
import '../../theme/tokens.dart';

/// One column of a [KanbanBoard]. [id] is the stable key reported back on a move
/// and used as the drop-target identity, a different one for each column of a
/// board; [items] are the cards currently in it.
/// Optional chrome: an [accent] for the header dot and the drop highlight, a
/// [subtitle] under the title, and a [trailing] control at the header's end.
class const KanbanColumn<T>({
  required final String id,
  required final String title,
  required final List<T> items,
  final Color? accent,
  final String? subtitle,

  /// A small control after the count — an add-card or column-menu
  /// [IconAction] at [IconActionSize.small], or a small button. The title row
  /// keeps one height, so columns with and without it line up.
  final Widget? trailing,
});

/// A generic, presentational kanban board: columns of draggable cards,
/// horizontally scrollable, each column scrolling its own cards. The columns
/// are [columnWidth] wide, or share the board's width with [fitColumns].
///
/// Pure View — [columns] in, intent out via [onMove] (a card dropped on a
/// different column) and [onCardTap]. It holds no data; the parent holds the
/// card→column assignment and rebuilds after a move. The board only supplies
/// drag mechanics and column chrome; [cardBuilder] fully owns each card's
/// visual (border, tint, badges), so a caller can, e.g., flag an outdated card
/// with its own red border without the board knowing.
///
/// Every column header has the same shape — a title row (dot, title, count,
/// [KanbanColumn.trailing]) over a subtitle line whenever any column has a
/// subtitle — so first cards line up across the board. The header starts
/// where a card's content does, given a card padded by [cardPadding] inside
/// a 1px border.
///
/// **Moving a card.** Without [onMove] the cards don't drag. With it a card
/// is dragged to another column. Held near a side of the board, or past it,
/// it scrolls the board, and near the top or the bottom of a column's cards,
/// or over its header, that column. Escape puts it back, with nothing moved.
/// A drag is never the only way:
///
/// - every card is a Tab stop, whether or not it opens, and Alt+← / Alt+→
///   move the focused card a column over, the way the arrow points. The
///   focus goes with the card, and the next press moves it on, whenever the
///   parent has made the move and wherever it put the card. The board scrolls
///   to the card as it lands, and as a move that failed puts it back, but not
///   as the parent then moves it within its column. When the parent takes the
///   card off the board, Tab goes on to the one now in its place;
/// - a ⋯ in the card's top end corner opens a menu with a "Move to …" item
///   per other column. It shows while the pointer is over the card or focus
///   is on or in it, and for good where the pointer is a finger, which has
///   no hover; it is the Tab stop after its card either way, and a screen
///   reader is read it while it shows. Opened by a pointer, it moves the
///   card and leaves the board where it is, as a drop does. It lies over
///   the card, on a chip of its own, 28px square and [AdminSpacing.sm] in
///   from the corner: a card keeps what must stay readable out of there;
/// - assistive technology is offered the same "Move to …" actions on the
///   card itself.
///
/// Enter opens the focused card that [onCardTap] opens.
///
/// Place inside a bounded-height slot (an [Expanded] in a [Column]); columns
/// take the full height and scroll their cards internally.
class KanbanBoard<T> extends StatefulWidget {
  final List<KanbanColumn<T>> columns;
  final Widget Function(BuildContext context, T item) cardBuilder;

  /// Stable identity per card — the widget key and drag-payload identity.
  final Object Function(T item) itemKey;

  /// A card was dropped on a different column. `from` and `to` are the
  /// columns' [KanbanColumn.id]s.
  final void Function(T item, String from, String to)? onMove;

  /// Opens a card. The tap is named for what the view draws: a table's
  /// `onRowTap`, a card view's or a board's `onCardTap`.
  final void Function(T item)? onCardTap;

  /// Whether [onCardTap] opens [item]; null opens every card. A card that
  /// does not open shows no hand and Enter does nothing on it. It still
  /// moves with [onMove], and is then a Tab stop to move it from; without
  /// [onMove] it is none.
  final bool Function(T item)? canOpen;

  /// The address of the page [onCardTap] opens for an item, such as
  /// `/orders/42`, which makes its card a link in a browser; see
  /// [Tappable.uri]. Null, or null for an item, is no link.
  final Uri? Function(T item)? cardUri;

  /// Placeholder for a column with no cards. Defaults to a muted "No items",
  /// which reads "Drop here" while a card is being dragged, in the app's
  /// language.
  ///
  /// A builder, where the table and the card view take an `empty` widget:
  /// it fills one column, which it is given, and an empty column is a drop
  /// target on a board that has cards, not an empty result.
  final Widget Function(BuildContext context, KanbanColumn<T> column)?
  emptyBuilder;

  /// How wide a column is; with [fitColumns], the narrowest it gets.
  final double columnWidth;

  /// The space around the columns. It scrolls with them, so the side the
  /// board ends on shows once the last column is in view.
  ///
  /// [AdminSpacing.xl] on every side unless given. A board in a page that
  /// has its own gutter passes less, [EdgeInsets.zero] say, so that its
  /// first column starts on the page's line.
  final EdgeInsetsGeometry padding;

  /// The space between two columns.
  final double columnSpacing;

  /// Whether the columns share the board's width, each [columnWidth] wide
  /// or wider, where every one is [columnWidth] wide whatever the board's.
  ///
  /// A board of fixed columns is cut where its width ends, through a
  /// column's cards as often as not, which reads as an overflow, not as
  /// something to scroll. With this:
  ///
  /// - where every column fits at [columnWidth], they fill the board
  ///   between its [padding] and nothing scrolls;
  /// - where they do not, as many whole columns as fit share the width,
  ///   so that the board's edge falls in the space after one of them and
  ///   the others scroll in.
  ///
  /// A board narrower than one column and its [padding] keeps the column
  /// [columnWidth] wide, and scrolls.
  final bool fitColumns;

  /// The padding a card gives its content inside its 1px border: the column
  /// header is inset to match, so its dot and count line up with the cards'
  /// content.
  static const cardPadding = EdgeInsets.all(AdminSpacing.lg);

  const KanbanBoard({
    super.key,
    required this.columns,
    required this.cardBuilder,
    required this.itemKey,
    this.onMove,
    this.onCardTap,
    this.canOpen,
    this.cardUri,
    this.emptyBuilder,
    this.columnWidth = 300,
    this.padding = const EdgeInsets.all(AdminSpacing.xl),
    this.columnSpacing = AdminSpacing.lg,
    this.fitColumns = false,
  }) : assert(columnWidth > 0, 'A column needs a width'),
       assert(
         columnSpacing >= 0,
         'The space between columns cannot be negative',
       );

  @override
  State<KanbanBoard<T>> createState() => _KanbanBoardState<T>();
}

class _KanbanBoardState<T> extends State<KanbanBoard<T>>
    with SingleTickerProviderStateMixin {
  /// Horizontal inset of the cards from the column edge.
  static const _inset = AdminSpacing.md;

  /// Horizontal inset of the header: a card's content inset, border and
  /// [KanbanBoard.cardPadding] included.
  static final _headerStart = _inset + 1 + KanbanBoard.cardPadding.left;
  static final _headerEnd = _inset + 1 + KanbanBoard.cardPadding.right;

  /// The card being dragged, one at a time.
  _CardDrag? _drag;

  late final _escape = DragEscape(() => _drag?.cancel());

  /// Brings in the columns, and the cards of one, that a drag reaches for.
  late final EdgeScroller _edges;

  /// On the columns, inside the board's own scroll.
  final _row = GlobalKey();

  /// Where on the card the pointer took hold of it, from its top left corner,
  /// and how wide the card was: the copy under the pointer hangs from there,
  /// and is as wide.
  ({Offset at, double width}) _grip = (at: Offset.zero, width: 0);

  /// Whether the last pointer on the board was a finger or a pen; null
  /// until one lands.
  bool? _touch;

  /// Whether the pointer is coarse: the last one was a finger or a pen, or
  /// none has landed on a touch-first platform. The cards' menus then stay
  /// up, as there is no hover to reveal them.
  bool get _coarse => _touch ?? coarsePointerByDefault;

  /// The cards built now, of a board that moves them.
  final _cards = <_Place, _MovableCardState>{};

  /// Keeps the keyboard for the card that has it. A card goes from the tree
  /// with its focus as it changes column or scrolls away, and the focus then
  /// falls on what had it before, another card as often as not, which the
  /// next key would move. This node is next in line instead, and gives the
  /// keyboard back to the card once it is built again.
  late final _stand = FocusNode(debugLabel: 'kanban board', skipTraversal: true)
    ..addListener(_returnKeyboard);

  /// The card that had the keyboard last.
  _Place? _held;

  /// How many cards were above it in its column as it was last built.
  int _heldAt = 0;

  /// Where the board scrolls after a card moved with its keys: the places it
  /// was asked to go to, and those it left, for saves that fail. It scrolls
  /// after no card that a pointer moves, or that another person takes
  /// elsewhere, nor once the keyboard is on another card. Also the card that
  /// the keyboard goes on to from one that is gone.
  Set<_Place> _asked = const {};

  /// The card that is still to move as its keys last asked. The board scrolls
  /// to the first place it then goes to, whichever the page chose.
  Object? _moving;

  /// The place it scrolled to last, or where the card lay as it was asked to
  /// go, or as the keyboard came back to it after it went. It scrolls to a
  /// place once: from there on the card is the user's to scroll away.
  _Place? _shown;

  /// The column that builds all its cards, for as long as it takes to reach
  /// the one that has the keyboard: a list knows no place for a card that it
  /// never laid out.
  String? _reaching;

  @override
  void initState() {
    super.initState();
    _edges = EdgeScroller(vsync: this, scrollablesAt: _scrollablesAt);
  }

  @override
  void didUpdateWidget(KanbanBoard<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The card that had the keyboard may be back.
    if (_stand.hasPrimaryFocus) _returnKeyboardAfterFrame();
  }

  @override
  void dispose() {
    _stand.dispose();
    _escape.dispose();
    _edges.dispose();
    super.dispose();
  }

  /// Picks up the card at [place], which the pointer took at [at]: [start]
  /// is what its [Draggable] does then.
  Drag? _pickUp(ValueGetter<Drag?> start, _Place place, Offset at) {
    if (_drag != null) return null;
    final drag = start();
    if (drag == null) return null;
    _escape.start();
    final held = _CardDrag(
      drag,
      place,
      at,
      columnAt: _columnAt,
      onEnd: _onDragEnd,
    );
    setState(() => _drag = held);
    _edges.follow(at);
    _watchAfterFrame(held);
    return held;
  }

  /// Looks again at what is under the pointer after each frame of [drag]. A
  /// scroll or a refresh may have moved it, and the drag itself looks only as
  /// the pointer moves: the card would drop on the column that was there
  /// before.
  void _watchAfterFrame(_CardDrag drag) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_drag != drag) return;
      // A card whose board went from the page goes with it. Only now: the
      // column it is over cannot be told while the page is built.
      if (!mounted) return drag.cancel();
      if (_columnAt(drag.at) != drag.over) drag.look();
      _edges.follow(drag.at);
      _watchAfterFrame(drag);
    });
  }

  /// The id of the column that a drag at [at], a place on the screen, is
  /// over.
  String? _columnAt(Offset at) {
    final result = HitTestResult();
    WidgetsBinding.instance.hitTestInView(result, at, View.of(context).viewId);
    for (final HitTestEntry(:target) in result.path) {
      if (target
          case RenderMetaData(metaData: _ColumnMark(:final board, :final id))
          when board == this) {
        return id;
      }
    }
    return null;
  }

  /// What a card held at [pointer] can scroll: the board, and the column
  /// under it.
  Iterable<ScrollableState> _scrollablesAt(Offset pointer) sync* {
    final row = _row.currentContext;
    if (row == null) return;
    // However far past its side the card is pushed, as long as it is level
    // with the board.
    if (Scrollable.maybeOf(row, axis: Axis.horizontal) case final board?) {
      final box = board.context.findRenderObject()! as RenderBox;
      final y = box.globalToLocal(pointer).dy;
      if (y >= 0 && y < box.size.height) yield board;
    }
    // Any card of the column says what it scrolls in. Over the column's
    // header, too, which is past the top of its cards.
    for (final MapEntry(key: place, value: card) in _cards.entries) {
      if (place.column != _drag?.over) continue;
      if (Scrollable.maybeOf(card.context, axis: Axis.vertical)
          case final cards?) {
        yield cards;
      }
      return;
    }
  }

  void _onDragEnd() {
    if (!mounted) return;
    _escape.end();
    _edges.stop();
    setState(() => _drag = null);
  }

  void _cardBuilt(_MovableCardState card) {
    final place = card.widget.place;
    _cards[place] = card;
    if (_stand.hasPrimaryFocus && place.card == _held?.card) {
      _returnKeyboardAfterFrame();
    }
  }

  void _cardGone(_MovableCardState card) {
    final place = card.widget.place;
    if (_cards[place] == card) _cards.remove(place);
    if (place == _held) _heldAt = card.widget.index;
  }

  /// The keyboard came to the card at [place], or to something in it.
  void _cardFocused(_Place place) {
    _held = place;
    if (_asked.any((asked) => asked.card != place.card)) {
      _asked = const {};
      _moving = null;
    }
    // It went while the keyboard was elsewhere: the board scrolls to it no
    // more.
    if (_moving != null && place != _shown) {
      _moving = null;
      _shown = place;
    }
    final focused = FocusManager.instance.primaryFocus;
    // What is open over the card, its menu, hands the keyboard back itself.
    if (focused == null || focused.enclosingScope != _stand.enclosingScope) {
      return;
    }
    // Puts [_stand] in line behind it. Nothing hears of it: the focus is
    // where it was by the time it is looked at.
    _stand.requestFocus();
    focused.requestFocus();
  }

  void _returnKeyboardAfterFrame() =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _returnKeyboard();
      });

  /// Gives the keyboard that [_stand] keeps back to its card, wherever that
  /// card is now. It stays with [_stand] while the card is nowhere on the
  /// board, as between two steps of a save, or is out of sight and was not
  /// moved with the keys.
  void _returnKeyboard() {
    final held = _held;
    String? reaching;
    if (held != null && _stand.hasPrimaryFocus && widget.onMove != null) {
      final place = _placeNow(held);
      // Gone as it is moved, it may come back to the very column it left.
      if (place == null && held.card == _moving) _shown = null;
      final follow =
          place != null &&
          place != _shown &&
          (place.card == _moving || _asked.contains(place));
      if (_cards[place] case final card?) {
        card.takeKeyboard();
        if (follow) {
          card.reveal();
          _shown = place;
          _moving = null;
        }
      } else if (follow) {
        reaching = place.column;
      }
    }
    if (reaching != _reaching) setState(() => _reaching = reaching);
  }

  /// Where the card that lay at [last] is now; null when it is nowhere on
  /// the board. One that lies in several columns is looked for where it was,
  /// then where it was asked to go.
  _Place? _placeNow(_Place last) {
    for (final place in [
      last,
      ..._asked.where((asked) => asked.card == last.card),
      for (final column in widget.columns) (column: column.id, card: last.card),
    ]) {
      if (_itemAt(place) != null) return place;
    }
    return null;
  }

  /// The column at [place] and the card there, if it is there.
  (int, T)? _itemAt(_Place place) {
    for (final (index, column) in widget.columns.indexed) {
      if (column.id != place.column) continue;
      for (final item in column.items) {
        if (widget.itemKey(item) == place.card) return (index, item);
      }
    }
    return null;
  }

  /// The keys pressed while [_stand] has the keyboard. Alt and an arrow move
  /// the card it keeps it for, and no other.
  KeyEventResult _onStandKey(FocusNode node, KeyEvent event) {
    if (!node.hasPrimaryFocus) return KeyEventResult.ignored;
    final left = _MovableCard.leftKey.accepts(event, HardwareKeyboard.instance);
    if (!left &&
        !_MovableCard.rightKey.accepts(event, HardwareKeyboard.instance)) {
      return _goOn(event);
    }
    if (_held case final held?) {
      if (_placeNow(held) case final place?) _step(place, left: left);
    }
    // Handled with no card to move, too, or it would take a browser back.
    return KeyEventResult.handled;
  }

  static const _onKeys = [
    SingleActivator(LogicalKeyboardKey.tab),
    SingleActivator(LogicalKeyboardKey.arrowDown),
    SingleActivator(LogicalKeyboardKey.arrowLeft),
    SingleActivator(LogicalKeyboardKey.arrowRight),
  ];
  static const _backKeys = [
    SingleActivator(LogicalKeyboardKey.tab, shift: true),
    SingleActivator(LogicalKeyboardKey.arrowUp),
  ];

  /// Tab or an arrow once the card that had the keyboard is gone from the
  /// board: they go on from where it was, to the card now in its place, or
  /// back to the one before it. [_stand] is as large as the board: from there
  /// Tab would start over, and an arrow go past the cards in sight.
  KeyEventResult _goOn(KeyEvent event) {
    bool pressed(SingleActivator key) =>
        key.accepts(event, HardwareKeyboard.instance);
    final back = _backKeys.any(pressed);
    final held = _held;
    if (!back && !_onKeys.any(pressed) ||
        held == null ||
        widget.onMove == null ||
        _placeNow(held) != null) {
      return KeyEventResult.ignored;
    }
    final columns = widget.columns;
    final own = math.max(0, columns.indexWhere((c) => c.id == held.column));
    // From a column left empty, to the nearest on that side that is not.
    for (final KanbanColumn(:id, :items)
        in back
            ? columns.take(own + 1).toList().reversed
            : columns.skip(own).followedBy(columns)) {
      if (items.isEmpty) continue;
      // The place in its column says nothing of another, which starts at its
      // first card.
      final at = id != held.column
          ? 0
          : (back ? _heldAt - 1 : _heldAt).clamp(0, items.length - 1);
      final next = (column: id, card: widget.itemKey(items[at]));
      _held = next;
      _asked = {next};
      _moving = _shown = null;
      _returnKeyboard();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// The [Draggable.dragAnchorStrategy] of a card, which reads its [_grip].
  Offset _takeHold(Draggable<Object> _, BuildContext context, Offset position) {
    final card = context.findRenderObject()! as RenderBox;
    final at = card.globalToLocal(position);
    _grip = (at: at, width: card.size.width);
    return at;
  }

  void _onPointerDown(PointerDownEvent event) {
    final coarse = isCoarsePointer(event.kind);
    if (coarse != _touch) setState(() => _touch = coarse);
  }

  /// How wide each column is in a board [available] wide, when
  /// [KanbanBoard.fitColumns] shares the width out.
  double _fittedWidth(BuildContext context, double available) {
    final count = widget.columns.length;
    final narrowest = widget.columnWidth;
    final spacing = widget.columnSpacing;
    if (count == 0 || !available.isFinite) return narrowest;
    final padding = widget.padding.resolve(Directionality.of(context));
    // Every column fits: they fill the board, and nothing scrolls.
    final filling =
        (available - padding.horizontal - spacing * (count - 1)) / count;
    if (filling >= narrowest) return filling;
    // Some scroll in. The padding the board ends on only shows at its end,
    // so the room is the width less the padding it starts on, and each
    // column brings the space after it: the board's edge falls in that
    // space, after the last whole column. One fewer than all of them at
    // most, as all of them do not fit.
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final room = available - (rtl ? padding.right : padding.left);
    final whole = math.min((room / (narrowest + spacing)).floor(), count - 1);
    // No room for one whole column, or the board's only one does not fit:
    // it keeps its width, and scrolls.
    if (whole < 1) return narrowest;
    return room / whole - spacing;
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.fitColumns) return _board(context, widget.columnWidth);
    return LayoutBuilder(
      builder: (context, constraints) =>
          _board(context, _fittedWidth(context, constraints.maxWidth)),
    );
  }

  Widget _board(BuildContext context, double columnWidth) {
    final columns = widget.columns;
    final subtitles = columns.any((c) => c.subtitle != null);
    return Focus(
      focusNode: _stand,
      includeSemantics: false,
      onKeyEvent: _onStandKey,
      child: Listener(
        onPointerDown: widget.onMove == null ? null : _onPointerDown,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: widget.padding,
          child: Row(
            key: _row,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < columns.length; i++) ...[
                if (i > 0) Gap(widget.columnSpacing),
                SizedBox(
                  // A column keeps its scroll, and the keyboard its card, as
                  // others come and go beside it.
                  key: ValueKey(columns[i].id),
                  width: columnWidth,
                  child: MetaData(
                    metaData: _ColumnMark(this, columns[i].id),
                    // As its drop target is: anywhere in the column.
                    behavior: HitTestBehavior.translucent,
                    child: _column(context, i, subtitles: subtitles),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _column(BuildContext context, int index, {required bool subtitles}) {
    final c = context.colors;
    final column = widget.columns[index];
    final accent = column.accent ?? c.foregroundMuted;
    final radius = BorderRadius.circular(context.radii.radiusLarge);
    return DragTarget<_KanbanDrag<T>>(
      onWillAcceptWithDetails: (d) => d.data.from.column != column.id,
      onAcceptWithDetails: (d) =>
          _move(d.data.item, d.data.from, column.id, follow: false),
      builder: (context, candidate, rejected) {
        final active = candidate.isNotEmpty;
        final fill = active
            ? Color.alphaBlend(
                accent.withValues(alpha: c.stateLayer.tintHover),
                c.background,
              )
            : c.background;
        // The highlight is painted over the resting 1px border rather than
        // widening it, so the cards never shift as a drag passes over.
        return AnimatedContainer(
          duration: context.motion.fast,
          curve: context.motion.standard,
          decoration: BoxDecoration(
            color: fill,
            borderRadius: radius,
            border: Border.all(color: c.border),
          ),
          foregroundDecoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(
              color: active ? accent : accent.withValues(alpha: 0),
              width: context.stroke.indicator,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _header(context, column, accent, subtitles: subtitles),
              Expanded(child: _body(context, index, fill)),
            ],
          ),
        );
      },
    );
  }

  Widget _header(
    BuildContext context,
    KanbanColumn<T> column,
    Color accent, {
    required bool subtitles,
  }) {
    final c = context.colors;
    // Tall enough for a small trailing control, so a column with one is no
    // taller than one without, and taller by as much as the title grows at
    // a large text size.
    final rowHeight =
        math.max(context.sizes.small, IconActionSize.small.box) +
        textGrowthOf(context, context.type.bodyStrong);
    const dot = 8.0;
    const dotGap = AdminSpacing.md;
    final subtitle = column.subtitle;
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        _headerStart,
        AdminSpacing.md,
        _headerEnd,
        AdminSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: rowHeight,
            child: Row(
              children: [
                Container(
                  width: dot,
                  height: dot,
                  decoration: BoxDecoration(
                    color: accent,
                    shape: BoxShape.circle,
                  ),
                ),
                const Gap(dotGap),
                Expanded(
                  child: Text(
                    column.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.type.bodyStrong,
                  ),
                ),
                const Gap(AdminSpacing.sm),
                _count(context, column.items.length),
                if (column.trailing != null) ...[
                  const Gap(AdminSpacing.xs),
                  column.trailing!,
                ],
              ],
            ),
          ),
          // A column without a subtitle keeps the line empty, so every
          // header on the board has one height.
          if (subtitles)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: dot + dotGap),
              child: subtitle == null
                  ? ExcludeSemantics(
                      child: Text(' ', style: context.type.caption),
                    )
                  : Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.caption.copyWith(
                        color: c.readableOn(
                          c.foregroundMuted,
                          surfaces: [c.background],
                        ),
                      ),
                    ),
            ),
        ],
      ),
    );
  }

  Widget _count(BuildContext context, int count) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AdminSpacing.md,
        vertical: AdminSpacing.xxs,
      ),
      decoration: BoxDecoration(
        color: c.borderSubtle,
        borderRadius: BorderRadius.circular(context.radii.radiusPill),
      ),
      child: Text(
        context.adminFormats.integer(count),
        style: context.type
            .weighted(context.type.caption, FontWeight.w700)
            .copyWith(color: c.foregroundSecondary),
      ),
    );
  }

  Widget _body(BuildContext context, int index, Color fill) {
    final column = widget.columns[index];
    if (column.items.isEmpty) {
      return widget.emptyBuilder?.call(context, column) ??
          _emptyColumn(context, fill);
    }
    // Each card's key, and its place. A card listed twice, as when a refresh
    // meets one just added, has a key for each: the list loses one of two
    // cards that share a key.
    final places = <Key, int>{};
    for (final (i, item) in column.items.indexed) {
      final key = ValueKey(widget.itemKey(item));
      places[places.containsKey(key) ? ValueKey((key, i)) : key] = i;
    }
    final keys = [...places.keys];
    return ListView.separated(
      padding: const EdgeInsetsDirectional.fromSTEB(_inset, 0, _inset, _inset),
      itemCount: column.items.length,
      separatorBuilder: (_, _) => const Gap(AdminSpacing.md),
      itemBuilder: (context, i) => _card(context, index, i, keys[i]),
      // A card keeps its focus and its open menu as others come and go above
      // it.
      findItemIndexCallback: (key) => places[key],
      scrollCacheExtent: column.id == _reaching ? _everyCard : null,
    );
  }

  /// More than any column is long.
  static const _everyCard = ScrollCacheExtent.pixels(1e7);

  /// Moves the card at [place] a column to the [left], or to the right, if
  /// there is one: the way the arrow points, whichever way the columns run.
  void _step(_Place place, {required bool left}) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    if (_itemAt(place) case (final index, final item)?) {
      final to = left == rtl ? index + 1 : index - 1;
      if (to < 0 || to >= widget.columns.length) return;
      _move(item, place, widget.columns[to].id);
    }
  }

  /// Asks for the move of [item] from [from] to the column [to], and has the
  /// board [follow] it there.
  void _move(T item, _Place from, String to, {bool follow = true}) {
    _asked = follow
        ? {
            (column: to, card: from.card),
            from,
            // The saves of several moves may fail together.
            ..._asked.where((asked) => asked.card == from.card),
          }
        : const {};
    _moving = follow ? from.card : null;
    _shown = from;
    widget.onMove?.call(item, from.column, to);
  }

  /// The card [at] places down the column [index].
  Widget _card(BuildContext context, int index, int at, Key key) {
    final column = widget.columns[index];
    final item = column.items[at];
    final card = widget.cardBuilder(context, item);
    final onCardTap = (widget.canOpen?.call(item) ?? true)
        ? widget.onCardTap
        : null;
    final place = (column: column.id, card: widget.itemKey(item));
    final open = onCardTap == null ? null : () => onCardTap(item);
    final uri = open == null ? null : widget.cardUri?.call(item);

    if (widget.onMove == null) {
      // A read-only board: a card that opens is a control, a Tab stop that
      // shows the hand; any other is content.
      if (open == null) return KeyedSubtree(key: key, child: card);
      return Tappable(
        key: key,
        onTap: open,
        uri: uri,
        focusRadius: context.radii.radiusLarge,
        child: card,
      );
    }

    return _MovableCard(
      key: key,
      board: this,
      place: place,
      index: at,
      onOpen: open,
      uri: uri,
      moves: [
        for (final (i, other) in widget.columns.indexed)
          if (i != index)
            (
              context.adminL10n.collection.moveTo(other.title),
              ({required follow}) =>
                  _move(item, place, other.id, follow: follow),
            ),
      ],
      menuRevealed: _coarse,
      child: _HeldDraggable<_KanbanDrag<T>>(
        data: _KanbanDrag(item, place),
        dragAnchorStrategy: _takeHold,
        onPickUp: (start, at) => _pickUp(start, place, at),
        feedback: _feedback(context, card),
        child: _drag?.place == place
            ? Opacity(opacity: 0.35, child: card)
            : card,
      ),
    );
  }

  /// The card under the pointer while it is dragged, as wide as it lay in
  /// its column, and held where it was taken.
  Widget _feedback(BuildContext context, Widget card) {
    final colors = context.colors;
    final dark = colors.brightness == Brightness.dark;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final lifted = Material(
      type: MaterialType.transparency,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(context.radii.radiusLarge),
          boxShadow: [
            BoxShadow(
              // token-literal: the lifted card's shadow
              color: colors.shadow.withValues(alpha: dark ? 0.5 : 0.18),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: card,
      ),
    );
    // Built once the card is picked up, when its grip is known.
    return Builder(
      // Tipped toward the reading direction, mirrored right to left, and
      // around the pointer, which stays on the point it took.
      builder: (_) => Transform.rotate(
        angle: rtl ? -0.02 : 0.02,
        // Physical: the grip is measured from the left.
        alignment: Alignment.topLeft,
        origin: _grip.at,
        child: SizedBox(width: _grip.width, child: lifted),
      ),
    );
  }

  Widget _emptyColumn(BuildContext context, Color fill) {
    final c = context.colors;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AdminSpacing.xl),
        child: Text(
          _drag != null
              ? context.adminL10n.collection.dropHere
              : context.adminL10n.collection.noItems,
          style: context.type.caption.copyWith(
            color: c.readableOn(
              c.foregroundMuted,
              surfaces: [c.background, fill],
            ),
          ),
        ),
      ),
    );
  }
}

/// The drag payload — the card plus the place it left, so the target can ignore
/// same-column drops and report the transition.
class const _KanbanDrag<T>(final T item, final _Place from);

/// Where a card is: the [KanbanColumn.id] it lies in, and its
/// [KanbanBoard.itemKey].
typedef _Place = ({String column, Object card});

/// Marks what is painted for the column [id] of [board], for a hit test to
/// find.
class const _ColumnMark(final Object board, final String id);

/// A card's [Draggable], whose drag goes through the board: [onPickUp] is
/// called as it starts, with what starts it, and returns the drag that the
/// pointer then moves.
class const _HeldDraggable<D extends Object>({
  required super.data,
  required super.dragAnchorStrategy,
  required super.feedback,
  required super.child,
  required final Drag? Function(ValueGetter<Drag?> start, Offset at) onPickUp,
}) extends Draggable<D> {
  @override
  MultiDragGestureRecognizer createRecognizer(
    GestureMultiDragStartCallback onStart,
  ) => super.createRecognizer((at) => onPickUp(() => onStart(at), at));
}

/// The drag of the card that lay at [place], held by the board: it ends
/// once, when the pointer lets go or before, and says so by [onEnd] however
/// it ends.
///
/// A [Draggable] does not always say so: it tells a card that is still
/// there, and a refresh or a scroll can take the card out of its column
/// while it is dragged.
class _CardDrag(
  final Drag _drag,
  final _Place place,

  /// Where the pointer is, on the screen.
  var Offset at, {

  /// The id of the column at a place on the screen.
  required final String? Function(Offset at) columnAt,
  required final VoidCallback onEnd,
}) extends Drag {
  /// The column that was under the pointer when the drag last looked.
  String? over;

  bool _ended = false;

  @override
  void update(DragUpdateDetails details) {
    if (_ended) return;
    // Not its position, which is still the press's in a drag's first step.
    at += details.delta;
    over = columnAt(at);
    _drag.update(details);
  }

  /// Finds the column under the pointer again, the pointer having stayed.
  void look() =>
      update(DragUpdateDetails(globalPosition: at, delta: Offset.zero));

  @override
  void end(DragEndDetails details) => _finish(() => _drag.end(details));

  /// Lets the card go where it lay, with nothing moved.
  @override
  void cancel() => _finish(_drag.cancel);

  void _finish(VoidCallback finish) {
    if (_ended) return;
    _ended = true;
    try {
      finish();
    } finally {
      onEnd();
    }
  }
}

/// A card of a board that moves its cards: a Tab stop that Enter opens
/// where [onOpen] is set, that Alt+← / Alt+→ move a column over, and that
/// carries a ⋯ menu of [moves] in its top end corner.
class const _MovableCard({
  super.key,

  /// The board, which keeps the keyboard on the card.
  required final _KanbanBoardState<Object?> board,
  required final _Place place,

  /// How many cards are above it in its column.
  required final int index,

  /// Opens the card; null for one that does not open.
  required final VoidCallback? onOpen,

  /// The page [onOpen] opens.
  required final Uri? uri,

  /// The moves to the other columns, each with its name: "Move to Done". The
  /// board scrolls after the card where it is to follow.
  required final List<(String, void Function({required bool follow}))> moves,

  /// Keeps the menu up without hover or focus, as for a finger.
  required final bool menuRevealed,

  /// The card, draggable.
  required final Widget child,
}) extends StatefulWidget {
  /// Physical: the arrow key's own way.
  static const leftKey = SingleActivator(
    LogicalKeyboardKey.arrowLeft,
    alt: true,
  );

  /// Physical: the arrow key's own way.
  static const rightKey = SingleActivator(
    LogicalKeyboardKey.arrowRight,
    alt: true,
  );

  @override
  State<_MovableCard> createState() => _MovableCardState();
}

class _MovableCardState extends State<_MovableCard> {
  /// The card's Tab stop, whether or not it opens.
  final _focus = FocusNode(debugLabel: 'kanban card');

  bool _hover = false;

  /// Focus is on the card or on its menu.
  bool _focusWithin = false;

  /// Whether a pointer is letting go of the ⋯, which is when it opens the
  /// menu.
  bool _tapping = false;

  /// Whether a pointer opened the menu. The page then stays where it is as
  /// the card moves, as it does after a drop: the next thing to press is
  /// there.
  bool _openedByPointer = false;

  @override
  void initState() {
    super.initState();
    // The card's own semantics and its ring carry the focus.
    _focus.addListener(_onFocus);
    widget.board._cardBuilt(this);
  }

  @override
  void dispose() {
    widget.board._cardGone(this);
    _focus.dispose();
    super.dispose();
  }

  void _onFocus() => setState(() {});

  void _onFocusWithin(bool focused) {
    setState(() => _focusWithin = focused);
    if (focused) widget.board._cardFocused(widget.place);
  }

  void _step({required bool left}) =>
      widget.board._step(widget.place, left: left);

  void takeKeyboard() => _focus.requestFocus();

  /// Scrolls the card into view, and what is around it as far as the edge of
  /// its column.
  void reveal() {
    final card = context.findRenderObject()! as RenderBox;
    card.showOnScreen(
      rect: (Offset.zero & card.size).inflate(_KanbanBoardState._inset + 1),
    );
  }

  @override
  Widget build(BuildContext context) {
    final radius = context.radii.radiusLarge;
    final actions = {
      for (final (label, move) in widget.moves)
        CustomSemanticsAction(label: label): () => move(follow: true),
    };

    final Widget tile;
    if (widget.onOpen case final open?) {
      // A Tab stop that Enter opens. A card that opens is a control and
      // shows the hand, movable or not.
      tile = Tappable(
        onTap: open,
        uri: widget.uri,
        focusNode: _focus,
        focusRadius: radius,
        child: Semantics(customSemanticsActions: actions, child: widget.child),
      );
    } else {
      // Nothing to open: a Tab stop to move the card from, under the open
      // hand that says it can be moved.
      final focused = _focus.hasPrimaryFocus;
      tile = Focus(
        focusNode: _focus,
        includeSemantics: false,
        child: Semantics(
          container: true,
          focusable: true,
          focused: focused,
          onFocus: defaultTargetPlatform != TargetPlatform.iOS
              ? _focus.requestFocus
              : null,
          customSemanticsActions: actions,
          child: FocusRing(
            focused: focused,
            radius: radius,
            child: MouseRegion(
              cursor: SystemMouseCursors.grab,
              child: widget.child,
            ),
          ),
        ),
      );
    }

    return CallbackShortcuts(
      bindings: {
        _MovableCard.leftKey: () => _step(left: true),
        _MovableCard.rightKey: () => _step(left: false),
      },
      child: MouseRegion(
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: Focus(
          canRequestFocus: false,
          skipTraversal: true,
          includeSemantics: false,
          onFocusChange: _onFocusWithin,
          child: Stack(
            children: [
              tile,
              if (widget.moves.isNotEmpty)
                PositionedDirectional(
                  top: AdminSpacing.sm,
                  end: AdminSpacing.sm,
                  child: _menu(context),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// The ⋯ over the card's top end corner, on a chip of its own so that it
  /// reads over whatever the card draws there. Hidden, it keeps its place
  /// in the Tab order, where focus shows it, and takes no pointer. A screen
  /// reader is not read it then, as its press would do nothing: the card's
  /// own "Move to …" actions move it.
  Widget _menu(BuildContext context) {
    final colors = context.colors;
    return Menu(
      align: PopoverAlign.end,
      onOpenChanged: (open) {
        if (open) _openedByPointer = _tapping;
      },
      entries: [
        for (final (label, move) in widget.moves)
          MenuItem(label, onSelect: () => move(follow: !_openedByPointer)),
      ],
      builder: (context, menu) {
        final shown =
            widget.menuRevealed || _hover || _focusWithin || menu.isOpen;
        return IgnorePointer(
          ignoring: !shown,
          child: ExcludeSemantics(
            excluding: !shown,
            child: AnimatedOpacity(
              opacity: shown ? 1 : 0,
              duration: context.motion.fast,
              curve: context.motion.standard,
              // Read for as long as it takes the pointer, its fade in too.
              alwaysIncludeSemantics: true,
              child: Listener(
                onPointerUp: (_) {
                  _tapping = true;
                  scheduleMicrotask(() => _tapping = false);
                },
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(
                      context.radii.button(ControlSize.small),
                    ),
                    border: Border.all(color: colors.border),
                  ),
                  child: IconAction(
                    context.icons.more,
                    label: context.adminL10n.collection.moveCard,
                    size: IconActionSize.small,
                    expanded: menu.isOpen,
                    onPressed: menu.toggle,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
