/// @docImport 'menu.dart';
/// @docImport 'popover_menu.dart';
/// @docImport 'text_selection_area.dart';
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../theme/overlay_style.dart';
import '../../theme/tokens.dart';
import '../motion.dart';
import 'chrome_theme.dart';
import 'hidden_html.dart';
import 'touch_target_adjustment.dart';

/// Which side of the anchor the popover opens on.
///
/// [start] and [end] follow the text direction, as [PopoverAlign]'s do: in
/// a right-to-left app [start] is the anchor's right and [end] its left.
enum PopoverSide { bottom, top, start, end }

/// Where the popover lines up along the side it opens on.
///
/// Above or below the anchor, it is the horizontal edge lined up with the
/// anchor's: the leading one for [start] (the left in a left-to-right app),
/// the trailing one for [end], and the middles for [center]. Beside the
/// anchor, on [PopoverSide.start] or [PopoverSide.end], it runs down the
/// anchor instead: [start] lines up the tops, [end] the bottoms and [center]
/// the middles.
enum PopoverAlign { start, center, end }

/// Controls a single [Popover]; handed to the anchor builder so a trigger can
/// open/close it and reflect its open state.
abstract class PopoverController {
  void open();

  /// Opens the popover at [rect], in global coordinates, instead of at its
  /// anchor: it places itself around [rect] as around an anchor of that size,
  /// flipping and shifting from it and pointing its arrow at it, as Floating
  /// UI's virtual elements do. For a popover that belongs to something no
  /// widget stands for, such as a text caret or a selection, and for a menu
  /// opened where the pointer was, a rect of no size. [rect] moves with the
  /// anchor, as the anchor's own rect would: give the popover an anchor that
  /// scrolls with what [rect] marks. A later [open] or [toggle] opens it at
  /// the anchor again.
  void openAt(Rect rect);

  /// Closes the popover. Focus inside it goes back to what held it before, at
  /// once: a dialog opened next, or a control given focus, keeps it.
  void close();
  void toggle();

  /// Whether the popover is open. It is closed from the moment it is asked
  /// to close, though a theme whose popovers leave with a move keeps it on
  /// screen, inert, until that has played.
  bool get isOpen;

  /// Width of the anchor, available once the popover is laid out — lets content
  /// size to its trigger without a [LayoutBuilder]. Null before first layout.
  double? get anchorWidth;
}

/// Where an open [Popover] ended up: the [side] it opened on once flipped,
/// its [align], and where its arrow stands. Read through
/// [Popover.placementOf].
@immutable
class const PopoverPlacement({
  /// The side of the anchor the popover is on: the one it was given, or the
  /// opposite one where it flipped for room.
  required final PopoverSide side,
  required final PopoverAlign align,

  /// The middle of the arrow along the popover's edge that faces the anchor,
  /// from that edge's top or left end, in either text direction. It is
  /// across from the anchor's middle, or from the point the popover opened
  /// at, but kept clear of the popover's rounded corners. Null when the
  /// popover has no arrow.
  final double? arrowOffset,
}) {
  @override
  bool operator ==(Object other) =>
      other is PopoverPlacement &&
      other.side == side &&
      other.align == align &&
      other.arrowOffset == arrowOffset;

  @override
  int get hashCode => Object.hash(side, align, arrowOffset);

  @override
  String toString() =>
      'PopoverPlacement(${side.name}, ${align.name}'
      '${arrowOffset == null ? '' : ', arrow at $arrowOffset'})';
}

/// An anchored, dismissible popover.
///
/// A thin wrapper over [RawMenuAnchor]: the framework handles the overlay and
/// outside taps; we own positioning, dismissal and the content. Content is
/// rendered as-is — the primitive supplies no surface of its own.
///
/// Its text is not the page's to select, and shows no text cursor: around
/// some worth copying, put a [TextSelectionArea].
///
/// **Placement.** The popover opens on [side] of the anchor, lined up by
/// [align] and shifted by [alignOffset], and flips to the opposite side when
/// it does not fit and that side has more room. It is then clamped into the
/// viewport with an 8px margin, on both axes, but never parted from its
/// anchor: an anchor scrolled out of view takes the popover with it rather
/// than leave it floating over other content (Radix's "partial" sticky).
/// Content that can scroll caps its size at [availableSizeOf] (a
/// [PopoverMenuSurface] with `fitAvailableHeight`), so a long list scrolls
/// on the side it fits instead of covering its trigger, unless the trigger
/// leaves less than the surface's `leastHeight` on either side; content that
/// cannot shrink, like a calendar, keeps its size and is clamped.
/// [placementOf] tells the content where it ended up, and [showArrow] points
/// it at the anchor. [PopoverController.openAt] opens it around a rect of the
/// caller's instead, such as a text caret, with the same placement.
///
/// Once open, the popover keeps the side it opened on while only its
/// content changes size, as a search list does while it loads, fills and
/// filters: content that grows past the room there is capped to it and
/// scrolls, and content that shrinks stays, rather than jump across the
/// anchor at each change. It decides the side again when the anchor or the
/// viewport moves, and when it opens again.
///
/// **Scrolling.** While it is open, Page Up and Page Down, pressed in the
/// popover or on its trigger, scroll its content where there is more of it
/// to show, not the page: the rest of content that only reads is within a
/// keyboard's reach.
///
/// **Dismissal.** Escape closes the top-most open popover wherever focus is —
/// in it, on its trigger, or elsewhere on the page after a pointer open — and
/// returns focus to the trigger; a layer opened above the popover (a dialog)
/// keeps its own Escape. With [closeOnFocusOut], focus moving on past the
/// popover closes it too. So does the nearest scroll view scrolling, except
/// for the scroll its anchor makes revealing itself, as a text field does
/// when it takes focus at the edge of one: the popover follows its anchor
/// through that.
///
/// **Nesting.** A popover whose anchor sits in another's content, such as a
/// submenu, belongs to the same group: a tap in either is inside both, it
/// closes with its parent, and it answers Escape first, handing focus back
/// to its own anchor. Focus moving into it is still inside the parent, for
/// the parent's [closeOnFocusOut].
///
/// **Motion.** The theme's `overlayStyle.popoverMotion` says how the content
/// arrives and leaves: fading, growing out of the point on its edge that
/// faces the anchor, and sliding away from the anchor into place. With none
/// it is there, and gone, at once, as it is under reduced motion. A popover
/// asked to close is closed at once to its controller, its trigger and
/// [onOpenChanged]; where the motion plays an exit, the content stays on
/// screen until it has, taking no pointer, no focus and no part in
/// semantics, and opening it again in that time brings it back from where
/// it had got to. Escape pressed on its trigger in that time is taken and
/// does nothing: the menu anchor under it still counts it open.
class const Popover({
  super.key,
  required final Widget Function(
    BuildContext context,
    PopoverController controller,
  )
  anchor,
  required final Widget Function(
    BuildContext context,
    PopoverController controller,
  )
  content,
  final PopoverSide side = PopoverSide.bottom,
  final PopoverAlign align = PopoverAlign.start,

  /// Shifts the popover along its [align] axis, away from the edge it lines
  /// up, as Radix's `alignOffset`: toward the end for [PopoverAlign.start]
  /// and [PopoverAlign.center], toward the start for [PopoverAlign.end].
  /// Above or below the anchor, start and end follow the text direction, so
  /// the shift mirrors in a right-to-left app; beside it, start is the top.
  final double alignOffset = 0,

  /// Gap between the anchor and the popover; with [showArrow], between the
  /// anchor and the arrow's tip.
  final double gap = 6,

  /// Whether the popover points at its anchor with an arrow, sized by the
  /// theme's `context.overlayStyle`. A [PopoverMenuSurface] draws it, on its
  /// edge that faces the anchor; the popover stands off by the arrow's
  /// height to make room for it. Other content can read [placementOf] to
  /// draw its own.
  final bool showArrow = false,

  /// Whether opening moves focus into the popover when nothing else holds it.
  /// Interactive content wants this; a read-only tip should pass false to
  /// keep the caller's focus.
  final bool autofocus = true,

  /// Whether focus leaving the open popover — Tab past its last field, a
  /// shortcut focusing a field elsewhere — closes it. Focus returning to the
  /// anchor, falling back to an enclosing scope or leaving the app keeps it
  /// open. [Menu] turns this on.
  final bool closeOnFocusOut = false,

  /// Called as the popover opens (true) and closes (false), whatever did it:
  /// the controller, Escape, a tap outside, focus leaving.
  final ValueChanged<bool>? onOpenChanged,
}) extends StatefulWidget {
  /// The room the open popover around [context] has to grow into without
  /// covering its anchor, as Radix's `--radix-popper-available-width` and
  /// `-height`. Along the axis it opens on, it is the room between the
  /// anchor and the viewport margin on the side it is on. Until it has
  /// chosen that side, as it opens or once its anchor or the viewport has
  /// moved, it is the room on the side it opens toward, or on the far side
  /// when that has more (a popover capped to it flips there when the near
  /// side is short). Across that axis, it is the viewport less its margins.
  /// A widget that reads it is built again when it changes. Null outside a
  /// popover.
  static Size? availableSizeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<_PopoverScope>()
      ?.availableSize;

  /// The height of [availableSizeOf]: for a popover above or below its
  /// anchor, the most it can take without covering it.
  static double? availableHeightOf(BuildContext context) =>
      availableSizeOf(context)?.height;

  /// Where the open popover around [context] ended up: the side it opened
  /// on once flipped, and where its arrow stands. The popover sets it as it
  /// lays out, and its listeners hear of a change once that frame is done,
  /// since a widget cannot rebuild in the middle of one: a widget rebuilding
  /// on it shows the change a frame later. A painter can read it as it
  /// paints, which is after the layout that set it. Null outside a popover.
  static ValueListenable<PopoverPlacement>? placementOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_PopoverScope>()?.state._placement;

  /// Whether the open popover around [context] was opened from the keyboard —
  /// Enter, Space or an arrow key on its trigger — rather than by a pointer or
  /// programmatically. Content moves focus to its first (or selected) item
  /// only then, as a menu does; after a pointer open it leaves focus on the
  /// surface itself.
  static bool openedByKeyboard(BuildContext context) =>
      context
          .getInheritedWidgetOfExactType<_PopoverScope>()
          ?.state
          ._openedByKeyboard ??
      false;

  /// Closes the open popover around [context] and returns focus to its
  /// trigger, as Escape does — for content that closes itself, such as a
  /// listbox on a pick. Does nothing outside a popover.
  static void dismiss(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_PopoverScope>()?.state._dismiss();

  /// Whether a popover whose trigger sits inside [context] is open. Its
  /// content lives in the overlay, so a [TapRegion] around the trigger takes
  /// a tap in it for a tap outside; this tells the two apart.
  static bool isOpenWithin(BuildContext context) =>
      _PopoverState._stack.any((popover) {
        if (!popover.mounted) return false;
        var within = false;
        popover.context.visitAncestorElements((element) {
          within = identical(element, context);
          return !within;
        });
        return within;
      });

  @override
  State<Popover> createState() => _PopoverState();
}

/// What the popover around [context] was asked for, for the surface that
/// draws its arrow and caps its width: the [PopoverSide] it opens on and
/// whether it shows an arrow. Null outside a popover.
@internal
({PopoverSide side, bool showArrow})? popoverRequestOf(BuildContext context) {
  final popover = context
      .getInheritedWidgetOfExactType<_PopoverScope>()
      ?.state
      .widget;
  if (popover == null) return null;
  return (side: popover.side, showArrow: popover.showArrow);
}

/// The height an open popover around [context] can take by covering its
/// anchor: the viewport's, less its margins. Null outside a popover.
@internal
double? popoverScreenHeightOf(BuildContext context) =>
    context.dependOnInheritedWidgetOfExactType<_PopoverScope>()?.screenHeight;

/// Whether [context] is in the content of an open popover that [under] is
/// not in: one over what [under] is in.
@internal
bool isInPopoverOver(BuildContext context, BuildContext under) {
  _PopoverState? around(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_PopoverScope>()?.state;
  final over = around(context);
  if (over == null) return false;
  for (
    var popover = around(under);
    popover != null;
    popover = around(popover.context)
  ) {
    if (popover == over) return false;
  }
  return true;
}

class _PopoverState extends State<Popover> implements PopoverController {
  /// Open popovers, oldest first; the last one answers a stray Escape.
  static final _stack = <_PopoverState>[];

  final _menu = MenuController();
  final _anchorNode = FocusNode(
    debugLabel: 'Popover anchor',
    canRequestFocus: false,
    skipTraversal: true,
  );
  final _contentNode = FocusNode(debugLabel: 'Popover', skipTraversal: true);
  late final _placement = _PlacementNotifier(_requested);
  final _kept = _KeptSide();
  bool _isOpen = false;

  /// Whether the popover is playing its exit: closed to everything that
  /// asks, and still on screen.
  bool _leaving = false;

  /// Hides the overlay once the exit has played.
  VoidCallback? _hide;
  bool _openedByKeyboard = false;
  bool _focusWasInside = false;
  double? _anchorWidth;

  /// The nearest scroll view's position: the menu anchor under the popover
  /// closes it as that starts or stops scrolling.
  ScrollPosition? _scroll;

  /// Whether the anchor is asking to be revealed, and [_scroll] while the
  /// scroll that reveal started is moving; see [_revealAnchor].
  bool _revealing = false;
  ScrollPosition? _revealScroll;

  PopoverPlacement get _requested =>
      PopoverPlacement(side: widget.side, align: widget.align);

  @override
  bool get isOpen => _isOpen;

  @override
  double? get anchorWidth => _anchorWidth;

  @override
  void open() => _openAround(null);

  @override
  void openAt(Rect rect) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return open();
    _openAround(
      Rect.fromPoints(
        box.globalToLocal(rect.topLeft),
        box.globalToLocal(rect.bottomRight),
      ),
    );
  }

  @override
  void close() {
    _giveFocusBack();
    _menu.close();
  }

  // By [_isOpen], not the menu's: a popover that is leaving is still shown,
  // and toggling it opens it again.
  @override
  void toggle() => _isOpen ? close() : open();

  /// Where [openAt] put the popover, in the anchor's coordinates; null at
  /// the anchor itself.
  Rect? _at;

  void _openAround(Rect? at) {
    if (_isOpen) {
      if (at != _at) setState(() => _at = at);
    } else {
      _at = at;
    }
    _menu.open();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scroll = Scrollable.maybeOf(context)?.position;
  }

  @override
  void didUpdateWidget(Popover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_isOpen && widget.closeOnFocusOut != oldWidget.closeOnFocusOut) {
      if (widget.closeOnFocusOut) {
        FocusManager.instance.addListener(_onFocusChanged);
      } else {
        FocusManager.instance.removeListener(_onFocusChanged);
      }
    }
  }

  @override
  void dispose() {
    // A popover torn down while open gets no onClose.
    _untrack();
    _anchorNode.dispose();
    _contentNode.dispose();
    _placement.dispose();
    _kept.dispose();
    super.dispose();
  }

  void _onOpen() {
    // Read while the activating key is still down: the content builds a
    // frame later, when it may already be up.
    _openedByKeyboard = HardwareKeyboard.instance.logicalKeysPressed.any(
      (key) => !_modifiers.contains(key),
    );
    _focusWasInside = false;
    // A reveal that stopped while the popover was closed told it nothing.
    if (_revealScroll?.isScrollingNotifier.value != true) _revealScroll = null;
    _placement.value = _requested;
    _kept.forget();
    _hide = null;
    _track();
    setState(() {
      _isOpen = true;
      _leaving = false;
    });
    widget.onOpenChanged?.call(true);
  }

  /// Asked to close. Where the theme's popover motion plays an exit, the
  /// popover is closed from here on to everything that asks (its
  /// controller, its trigger, focus) and stays on screen until
  /// [_PopoverArrival] has played it; otherwise it is hidden at once.
  void _onCloseRequested(VoidCallback hideOverlay) {
    if (!mounted || !_menu.isOpen) return hideOverlay();
    // The anchor's own reveal setting the page moving.
    if (_revealing) return;
    final revealed = _revealScroll;
    _revealScroll = null;
    // That scroll stopping. Anything asking while it still moves (Escape, a
    // tap outside) is not it, and closes the popover.
    if (revealed != null &&
        identical(revealed, _scroll) &&
        !revealed.isScrollingNotifier.value) {
      return;
    }
    if (_leaving) return;
    final look = context.overlayStyle.popoverMotion;
    if (look == null ||
        !look.leaves ||
        !TickerMode.valuesOf(context).enabled ||
        motionDuration(context, look.durationIn(context.motion)) ==
            Duration.zero) {
      return hideOverlay();
    }
    _hide = hideOverlay;
    _untrack();
    setState(() {
      _isOpen = false;
      _leaving = true;
    });
    widget.onOpenChanged?.call(false);
  }

  /// The exit has played: hide the overlay, which ends in [_onClose].
  void _onLeft() {
    final hide = _hide;
    _hide = null;
    hide?.call();
  }

  /// The overlay is hidden: after an exit, at once where there is none, or
  /// without being asked (its parent closed, or it is reopened elsewhere).
  void _onClose() {
    final wasOpen = _isOpen;
    _hide = null;
    _untrack();
    setState(() {
      _isOpen = false;
      _leaving = false;
    });
    if (wasOpen) widget.onOpenChanged?.call(false);
  }

  /// Reveals the anchor, as a text field in it reveals itself with some
  /// room around it when it takes focus at the edge of a scroll view. The
  /// scroll that sets moving is the anchor's own: as it starts and as it
  /// stops, it does not close the popover, which follows its anchor. A
  /// click that focused the field and opened the list would otherwise close
  /// it again.
  void _revealAnchor(VoidCallback reveal) {
    final scroll = _scroll;
    final wasScrolling = scroll?.isScrollingNotifier.value ?? false;
    _revealing = true;
    try {
      reveal();
    } finally {
      _revealing = false;
    }
    if (scroll != null && !wasScrolling && scroll.isScrollingNotifier.value) {
      _revealScroll = scroll;
    }
  }

  void _track() {
    if (_stack.contains(this)) return;
    if (_stack.isEmpty) {
      FocusManager.instance.addEarlyKeyEventHandler(_onEarlyKey);
    }
    _stack.add(this);
    if (widget.closeOnFocusOut) {
      FocusManager.instance.addListener(_onFocusChanged);
    }
  }

  void _untrack() {
    if (!_stack.remove(this)) return;
    if (_stack.isEmpty) {
      FocusManager.instance.removeEarlyKeyEventHandler(_onEarlyKey);
    }
    FocusManager.instance.removeListener(_onFocusChanged);
  }

  /// Escape reaches the top-most open popover before the focus tree does,
  /// unless focus is inside it (its content, and anything nested there,
  /// answers first) or in a layer above its anchor, such as a dialog opened
  /// from it.
  static KeyEventResult _onEarlyKey(KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape ||
        _stack.isEmpty) {
      return KeyEventResult.ignored;
    }
    final top = _stack.last;
    if (!top.mounted || top._contentNode.hasFocus) {
      return KeyEventResult.ignored;
    }
    final layer = FocusManager.instance.primaryFocus?.nearestScope;
    if (layer != null && !top._anchorNode.ancestors.contains(layer)) {
      return KeyEventResult.ignored;
    }
    top._dismiss();
    return KeyEventResult.handled;
  }

  void _dismiss() {
    close();
    _focusTrigger();
  }

  /// A tap outside closes the popover. Focus inside it goes back to the
  /// trigger, as Escape takes it there: left to the focus tree, it fell back
  /// on whatever held it before the popover opened, such as another control
  /// beside the trigger. A control the tap lands on still takes it after.
  void _closeFromOutside() {
    final inside = _contentNode.hasFocus;
    close();
    if (inside) _focusTrigger();
  }

  /// Gives focus inside the content back to what held it before. Left to the
  /// focus tree, it went back only as the content left it, in the next frame:
  /// a dialog that opened in that frame had taken it by then, and lost it.
  void _giveFocusBack() {
    if (!_contentNode.hasFocus) return;
    // As the content stops taking focus, Flutter looks past all of it, the
    // submenus of a menu included.
    _contentNode
      ..descendantsAreFocusable = false
      ..descendantsAreFocusable = true;
  }

  /// The trigger itself, not a control nested in it (a clear ×).
  void _focusTrigger() {
    final nodes = _anchorNode.traversalDescendants.toList();
    nodes
        .where((node) => !node.ancestors.any(nodes.contains))
        .firstOrNull
        ?.requestFocus();
  }

  void _onFocusChanged() {
    if (!_isOpen) return;
    if (_contentNode.hasFocus) {
      _focusWasInside = true;
      return;
    }
    final primary = FocusManager.instance.primaryFocus;
    if (!_focusWasInside ||
        primary == null ||
        _anchorNode.hasFocus ||
        _contentNode.ancestors.contains(primary)) {
      return;
    }
    final lifecycle = SchedulerBinding.instance.lifecycleState;
    if (lifecycle != null && lifecycle != AppLifecycleState.resumed) return;
    close();
  }

  late final _scrollContent = _ScrollContentAction(this);

  @override
  Widget build(BuildContext context) => Actions(
    // Around the anchor and the content, which is in the overlay but under
    // this one. Closed, a scroll key is the page's as if it were not here.
    actions: {if (_isOpen) ScrollIntent: _scrollContent},
    child: _anchored(context),
  );

  Widget _anchored(BuildContext context) {
    return RawMenuAnchor(
      controller: _menu,
      onOpen: _onOpen,
      onClose: _onClose,
      onCloseRequested: _onCloseRequested,
      builder: (context, controller, child) => Focus(
        focusNode: _anchorNode,
        includeSemantics: false,
        child: _AnchorReveal(
          onReveal: _revealAnchor,
          child: widget.anchor(context, this),
        ),
      ),
      overlayBuilder: (context, info) {
        _anchorWidth = info.anchorRect.width;
        final anchor = switch (_at) {
          final at? => at.shift(info.anchorRect.topLeft),
          null => info.anchorRect,
        };
        // An anchor laid out where nothing paints it, such as in a list's
        // cache extent, can measure no finite rect: the content is then
        // laid out as at the viewport's corner but not shown.
        final placeable = anchor.isFinite;
        final arrow = widget.showArrow ? context.overlayStyle : null;
        final layout = _PopoverLayout(
          anchor: placeable ? anchor : Rect.zero,
          side: widget.side,
          align: widget.align,
          gap: widget.gap,
          alignOffset: widget.alignOffset,
          arrowHeight: arrow?.arrowHeight ?? 0,
          arrowPadding: arrow == null
              ? 0
              : context.radii.radiusMenu + arrow.arrowWidth / 2,
          textDirection: Directionality.of(context),
          placement: _placement,
          kept: _kept,
        );
        // The room changes once the layout has chosen a side: only the
        // widgets that read it are built again.
        return ListenableBuilder(
          listenable: _kept,
          builder: (context, child) => _PopoverScope(
            state: this,
            availableSize: layout.availableSize(info.overlaySize),
            screenHeight: math.max(
              0,
              info.overlaySize.height - 2 * _popoverMargin,
            ),
            child: child!,
          ),
          child: CustomSingleChildLayout(
            delegate: layout,
            child: _PopoverArrival(
              leaving: _leaving,
              onLeft: _onLeft,
              placement: _placement,
              child: CallbackShortcuts(
                bindings: {
                  const SingleActivator(LogicalKeyboardKey.escape): _dismiss,
                },
                // Tab goes through the content in one go: reading order
                // would mix it, row by row, with the page beside it.
                child: FocusTraversalGroup(
                  child: Focus(
                    focusNode: _contentNode,
                    autofocus: widget.autofocus,
                    // A bare RawMenuAnchor's own handler only closes child
                    // submenus, so we close on taps outside the group
                    // ourselves.
                    child: TapRegion(
                      groupId: info.tapRegionGroupId,
                      onTapOutside: (_) => _closeFromOutside(),
                      child: Offstage(
                        offstage: !placeable,
                        // Same shim as the modals: a popover can open over a
                        // web platform view (an embedded iframe, say), which
                        // would otherwise take the clicks meant for its items.
                        child: PressShield(
                          // A drag on the page never reaches the content,
                          // which is over it, nor one on the content the
                          // page: its text is no part of the page's.
                          child: SelectionContainer.disabled(
                            // The content is built in the palette of what
                            // stands on a popover, whose `surface` is the
                            // popover's fill: whatever it reads above its own
                            // surface is read there too.
                            child: Builder(
                              builder: (context) {
                                final page = context.colors;
                                return ChromeTheme(
                                  palette: page.withSurface(
                                    page.popoverSurface,
                                  ),
                                  // A finger's near miss reaches the content's
                                  // small controls, as on the page under it.
                                  child: TouchTargetAdjustment(
                                    child: Builder(
                                      builder: (context) =>
                                          widget.content(context, this),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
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

/// A key that scrolls, such as Page Down, pressed in an open popover or on
/// its anchor: it scrolls the popover's content where that has more to show.
/// Left to the framework it scrolled the page under it, which closes the
/// popover, so what did not fit was out of a keyboard's reach.
class _ScrollContentAction(final _PopoverState popover) extends ScrollAction {
  @override
  bool isEnabled(ScrollIntent intent, [BuildContext? context]) =>
      _target(intent, context) != null || super.isEnabled(intent, context);

  @override
  void invoke(ScrollIntent intent, [BuildContext? context]) =>
      super.invoke(intent, _target(intent, context) ?? context);

  /// A context in the scroll view the key is for: the one around the focus,
  /// if it is the popover's, else the first in the content with more to
  /// show. Null leaves the key to the framework.
  BuildContext? _target(ScrollIntent intent, BuildContext? context) {
    final axis = axisDirectionToAxis(intent.direction);
    if (context != null) {
      final around = Scrollable.maybeOf(context, axis: axis);
      final owner = around?.context.findAncestorStateOfType<_PopoverState>();
      if (owner == popover) return around!.notificationContext;
    }
    ScrollableState? found;
    void visit(Element element) {
      if (found != null) return;
      if (element is StatefulElement) {
        final state = element.state;
        if (state is ScrollableState &&
            axisDirectionToAxis(state.axisDirection) == axis &&
            state.position.hasContentDimensions &&
            state.position.maxScrollExtent > state.position.minScrollExtent) {
          found = state;
          return;
        }
      }
      element.visitChildren(visit);
    }

    popover._contentNode.context?.visitChildElements(visit);
    return found?.notificationContext;
  }
}

/// Hands [onReveal] each reveal asked for inside a popover's anchor
/// ([RenderObject.showOnScreen]), to make.
class const _AnchorReveal({
  required final ValueChanged<VoidCallback> onReveal,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderAnchorReveal createRenderObject(BuildContext context) =>
      _RenderAnchorReveal(onReveal);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderAnchorReveal renderObject,
  ) {
    renderObject.onReveal = onReveal;
  }
}

class _RenderAnchorReveal(var ValueChanged<VoidCallback> onReveal)
    extends RenderProxyBox {
  @override
  void showOnScreen({
    RenderObject? descendant,
    Rect? rect,
    Duration duration = Duration.zero,
    // token-literal: the framework's default, passed on as it came
    Curve curve = Curves.ease,
  }) {
    onReveal(
      () => super.showOnScreen(
        descendant: descendant,
        rect: rect,
        duration: duration,
        curve: curve,
      ),
    );
  }
}

/// Plays the theme's `overlayStyle.popoverMotion` on a popover's content:
/// in as the content is first built, and back once it is [leaving], after
/// which it calls [onLeft]. A content that is leaving takes no pointer and
/// no focus and is left out of semantics.
///
/// The content fades, and moves as [_popoverMotionTransform] says.
///
/// The widgets it builds are the same with a motion and without, and at
/// rest they change nothing, so a theme changing under an open popover
/// keeps the content's state.
class const _PopoverArrival({
  required final bool leaving,
  required final VoidCallback onLeft,
  required final _PlacementNotifier placement,
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<_PopoverArrival> createState() => _PopoverArrivalState();
}

class _PopoverArrivalState extends State<_PopoverArrival>
    with SingleTickerProviderStateMixin {
  /// Null until something moves: a popover that is there at once never
  /// asks for a ticker.
  AnimationController? _controller;
  CurvedAnimation? _curved;

  AdminOverlayMotion? _look;
  Duration _duration = Duration.zero;
  late Curve _enter;
  late Curve _exit;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final look = context.overlayStyle.popoverMotion;
    final motion = context.motion;
    // A ticker that is muted (the anchor's page is hidden) would never
    // finish the move.
    final ticking = TickerMode.valuesOf(context).enabled;
    _look = look;
    _duration = look == null || !ticking
        ? Duration.zero
        : motionDuration(context, look.durationIn(motion));
    _enter = look?.curve ?? motion.enter;
    _exit = look?.reverseCurve ?? motion.exit;
    _curved
      ?..curve = _enter
      // Flipped: see [AdminMotion.exit].
      ..reverseCurve = _exit.flipped;
    if (!_started) {
      _started = true;
      if (_duration > Duration.zero && !widget.leaving) _animation(0).forward();
    } else if (_duration > Duration.zero) {
      _controller?.duration = _duration;
    } else if (widget.leaving) {
      // Motion was reduced, or the ticker muted, under a popover on its
      // way out.
      _left();
    } else {
      _controller?.value = 1;
    }
  }

  @override
  void didUpdateWidget(_PopoverArrival oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.leaving == oldWidget.leaving) return;
    if (!widget.leaving) {
      // Opened again on its way out: back in from where it had got to.
      _controller?.forward();
    } else if (_duration > Duration.zero) {
      _animation(1).reverse();
    } else {
      _left();
    }
  }

  @override
  void dispose() {
    _curved?.dispose();
    _controller?.dispose();
    super.dispose();
  }

  /// The controller, made at [value] the first time it is needed.
  AnimationController _animation(double value) {
    if (_controller case final controller?) return controller;
    final controller = AnimationController(
      vsync: this,
      value: value,
      duration: _duration,
    )..addStatusListener(_onStatus);
    _controller = controller;
    _curved = CurvedAnimation(
      parent: controller,
      curve: _enter,
      // Flipped: see [AdminMotion.exit].
      reverseCurve: _exit.flipped,
    );
    return controller;
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.dismissed && widget.leaving) _left();
  }

  /// Tells the popover its exit has played. That hides the overlay, which
  /// cannot be done in the middle of a build: a popover asked to close in
  /// the frame it opened is already where its exit ends.
  void _left() {
    final scheduler = SchedulerBinding.instance;
    if (scheduler.schedulerPhase != SchedulerPhase.persistentCallbacks) {
      widget.onLeft();
      return;
    }
    scheduler.addPostFrameCallback((_) {
      if (mounted && widget.leaving) widget.onLeft();
    }, debugLabel: 'Popover.left');
  }

  @override
  Widget build(BuildContext context) {
    final Animation<double> animation = _curved ?? kAlwaysCompleteAnimation;
    final leaving = widget.leaving;
    // The move is outermost, so a tap lands on the content where it is
    // drawn, not where it will come to rest.
    return _PopoverMoved(
      animation: animation,
      placement: widget.placement,
      look: _look,
      textDirection: Directionality.of(context),
      child: FadeTransition(
        opacity: animation,
        child: IgnorePointer(
          ignoring: leaving,
          child: ExcludeFocus(
            excluding: leaving,
            child: ExcludeSemantics(excluding: leaving, child: widget.child),
          ),
        ),
      ),
    );
  }
}

/// Draws a popover's content where its motion has it, [animation] of the
/// way into place.
///
/// Where it moves from depends on the side the popover ended on and where
/// its arrow stands, which its layout decides after this widget is built:
/// the transform is worked out as it paints, from [placement], so a popover
/// that flips is right in its first frame.
class const _PopoverMoved({
  required final Animation<double> animation,
  required final _PlacementNotifier placement,
  required final AdminOverlayMotion? look,
  required final TextDirection textDirection,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderPopoverMoved createRenderObject(BuildContext context) =>
      _RenderPopoverMoved(animation, placement, look, textDirection);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderPopoverMoved renderObject,
  ) {
    renderObject
      ..animation = animation
      ..placement = placement
      ..look = look
      ..textDirection = textDirection;
  }
}

class _RenderPopoverMoved(
  var Animation<double> _animation,
  var _PlacementNotifier _placement,
  var AdminOverlayMotion? _look,
  var TextDirection _textDirection,
) extends RenderProxyBox {
  set animation(Animation<double> value) {
    if (identical(value, _animation)) return;
    if (attached) _animation.removeListener(_moved);
    _animation = value;
    if (attached) value.addListener(_moved);
    _moved();
  }

  set placement(_PlacementNotifier value) {
    if (identical(value, _placement)) return;
    if (attached) _placement.repaint.removeListener(_moved);
    _placement = value;
    if (attached) value.repaint.addListener(_moved);
    _moved();
  }

  set look(AdminOverlayMotion? value) {
    if (value == _look) return;
    _look = value;
    _moved();
  }

  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    _moved();
  }

  void _moved() {
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _animation.addListener(_moved);
    _placement.repaint.addListener(_moved);
  }

  @override
  void detach() {
    _animation.removeListener(_moved);
    _placement.repaint.removeListener(_moved);
    super.detach();
  }

  /// Null at rest, where nothing is transformed.
  Matrix4? get _transform => _popoverMotionTransform(
    _look,
    _animation.value,
    _placement.value,
    _textDirection,
    size,
  );

  // Not by its own box, as [RenderTransform]: the content is hit where it
  // is drawn.
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      hitTestChildren(result, position: position);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintTransform(
        transform: _transform,
        position: position,
        hitTest: (result, position) =>
            super.hitTestChildren(result, position: position),
      );

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null) return;
    final transform = _transform;
    final shift = transform == null
        ? Offset.zero
        : MatrixUtils.getAsTranslation(transform);
    if (shift != null) {
      super.paint(context, offset + shift);
      layer = null;
      return;
    }
    layer = context.pushTransform(
      needsCompositing,
      offset,
      transform!,
      super.paint,
      oldLayer: layer is TransformLayer ? layer as TransformLayer? : null,
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (_transform case final moved?) transform.multiply(moved);
  }
}

/// Where a popover's content of [size] is drawn [t] of the way into place
/// (1 at rest) under [look], for the placement it ended on; null where it
/// is in place.
///
/// It grows from the motion's scale out of the point on its edge that faces
/// the anchor: the arrow's, or else the end that [PopoverPlacement.align]
/// lines up. It unfolds from the motion's stretch from its top edge, or from
/// its bottom edge above the anchor. And it starts the motion's slide
/// toward the anchor from its place.
Matrix4? _popoverMotionTransform(
  AdminOverlayMotion? look,
  double t,
  PopoverPlacement placed,
  TextDirection textDirection,
  Size size,
) {
  if (look == null || !look.moves || t == 1) return null;
  final ltr = textDirection == TextDirection.ltr;
  final toward = _directionOf(placed.side, textDirection);
  final arrow = placed.arrowOffset;
  // The point it grows out of.
  final Offset origin;
  if (axisDirectionToAxis(toward) == Axis.vertical) {
    final x =
        arrow ??
        switch (placed.align) {
          PopoverAlign.start => ltr ? 0.0 : size.width,
          PopoverAlign.center => size.width / 2,
          PopoverAlign.end => ltr ? size.width : 0.0,
        };
    origin = Offset(x, toward == AxisDirection.down ? 0 : size.height);
  } else {
    final y =
        arrow ??
        switch (placed.align) {
          PopoverAlign.start => 0.0,
          PopoverAlign.center => size.height / 2,
          PopoverAlign.end => size.height,
        };
    origin = Offset(toward == AxisDirection.right ? 0 : size.width, y);
  }
  final away = look.slide * (1 - t);
  final slide = switch (toward) {
    AxisDirection.down => Offset(0, -away),
    AxisDirection.up => Offset(0, away),
    AxisDirection.right => Offset(-away, 0),
    AxisDirection.left => Offset(away, 0),
  };
  final scale = look.scale + (1 - look.scale) * t;
  final stretch = look.stretch + (1 - look.stretch) * t;
  // The edge its height unfolds from.
  final edge = toward == AxisDirection.up ? size.height : 0.0;
  // A point (x, y) of the content is stretched about that edge, scaled
  // about the origin, then slid:
  //   x' = slide.dx + origin.dx + scale * (x - origin.dx)
  //   y' = slide.dy + origin.dy
  //        + scale * (edge + stretch * (y - edge) - origin.dy)
  return Matrix4.identity()
    ..setEntry(0, 0, scale)
    ..setEntry(1, 1, scale * stretch)
    ..setEntry(0, 3, slide.dx + origin.dx * (1 - scale))
    ..setEntry(
      1,
      3,
      slide.dy + origin.dy + scale * (edge * (1 - stretch) - origin.dy),
    );
}

final _modifiers = {
  LogicalKeyboardKey.shiftLeft,
  LogicalKeyboardKey.shiftRight,
  LogicalKeyboardKey.controlLeft,
  LogicalKeyboardKey.controlRight,
  LogicalKeyboardKey.altLeft,
  LogicalKeyboardKey.altRight,
  LogicalKeyboardKey.metaLeft,
  LogicalKeyboardKey.metaRight,
  LogicalKeyboardKey.capsLock,
  LogicalKeyboardKey.fn,
};

class const _PopoverScope({
  required final _PopoverState state,
  required final Size availableSize,
  required final double screenHeight,
  required super.child,
}) extends InheritedWidget {
  @override
  bool updateShouldNotify(_PopoverScope old) =>
      old.state != state ||
      old.availableSize != availableSize ||
      old.screenHeight != screenHeight;
}

/// Lays the content out with [placePopover], on the side [kept] holds for
/// this layout if any, and publishes where it went to [placement].
class _PopoverLayout({
  required final Rect anchor,
  required final PopoverSide side,
  required final PopoverAlign align,
  required final double gap,
  required final double alignOffset,
  required final double arrowHeight,
  required final double arrowPadding,
  required final TextDirection textDirection,
  required final _PlacementNotifier placement,
  required final _KeptSide kept,
}) extends SingleChildLayoutDelegate {
  /// Everything the side is chosen from but the content's size.
  Object _layoutIn(Size viewport) =>
      (anchor, viewport, side, gap + arrowHeight, textDirection);

  Size availableSize(Size viewport) {
    final kept = this.kept.sideFor(_layoutIn(viewport));
    return _availableSize(
      anchor: anchor,
      viewport: viewport,
      side: kept ?? side,
      flip: kept == null,
      gap: gap + arrowHeight,
      textDirection: textDirection,
      margin: _popoverMargin,
    );
  }

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final layout = _layoutIn(size);
    final kept = this.kept.sideFor(layout);
    final placed = placePopover(
      anchor: anchor,
      child: childSize,
      viewport: size,
      side: kept ?? side,
      flip: kept == null,
      align: align,
      gap: gap,
      alignOffset: alignOffset,
      arrowHeight: arrowHeight,
      arrowPadding: arrowPadding,
      textDirection: textDirection,
    );
    this.kept.keep(layout, placed.placement.side);
    placement.value = placed.placement;
    return placed.offset;
  }

  @override
  bool shouldRelayout(_PopoverLayout old) =>
      old.anchor != anchor ||
      old.side != side ||
      old.align != align ||
      old.gap != gap ||
      old.alignOffset != alignOffset ||
      old.arrowHeight != arrowHeight ||
      old.arrowPadding != arrowPadding ||
      old.textDirection != textDirection ||
      old.placement != placement ||
      old.kept != kept;
}

/// Tells its listeners of a change once the frame it was made in is done:
/// a widget cannot rebuild while one is being built or laid out.
mixin _NotifiesAfterFrame on ChangeNotifier {
  bool _pending = false;
  bool _disposed = false;

  String get _debugLabel;

  void _changed() {
    final scheduler = SchedulerBinding.instance;
    if (scheduler.schedulerPhase != SchedulerPhase.persistentCallbacks) {
      notifyListeners();
      return;
    }
    if (_pending) return;
    _pending = true;
    scheduler.addPostFrameCallback((_) {
      _pending = false;
      if (!_disposed) notifyListeners();
    }, debugLabel: _debugLabel);
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// [Popover.placementOf]'s listenable, which the popover's layout sets.
///
/// A change made while a frame is being built or laid out reaches the
/// listeners once it is done. [PopoverArrowPainter] repaints on [repaint]
/// instead, which hears of it at once, so the arrow moves in the frame that
/// moved the popover.
class _PlacementNotifier(var PopoverPlacement _value)
    extends ChangeNotifier
    with _NotifiesAfterFrame
    implements ValueListenable<PopoverPlacement> {
  /// Bumped as soon as [value] changes, during layout too.
  final repaint = ValueNotifier(0);

  @override
  String get _debugLabel => 'Popover.placementOf';

  @override
  PopoverPlacement get value => _value;

  set value(PopoverPlacement value) {
    if (value == _value) return;
    _value = value;
    repaint.value++;
    _changed();
  }

  @override
  void dispose() {
    repaint.dispose();
    super.dispose();
  }
}

/// The side an open popover's layout chose, and the layout it chose it in:
/// everything that places the popover but its content's size.
///
/// While that layout holds, the popover stays on that side whatever its
/// content's size, so content that grows or shrinks does not flip it across
/// the anchor; [Popover.availableSizeOf] is then the room on that side.
/// Listeners hear of a new choice once the frame that made it is done.
class _KeptSide extends ChangeNotifier with _NotifiesAfterFrame {
  Object? _layout;
  PopoverSide? _side;

  @override
  String get _debugLabel => 'Popover.keptSide';

  /// The side chosen in [layout], or null where none has been yet.
  PopoverSide? sideFor(Object layout) => layout == _layout ? _side : null;

  void keep(Object layout, PopoverSide side) {
    if (layout == _layout && side == _side) return;
    _layout = layout;
    _side = side;
    _changed();
  }

  /// Lets the next layout choose again, as the popover opens.
  void forget() {
    _layout = null;
    _side = null;
  }
}

/// The margin a popover keeps from the viewport's edges.
const _popoverMargin = 8.0;

/// Where [placePopover] put a popover: its top-left corner in the viewport,
/// and the placement it resolved.
@internal
typedef PopoverPlacementResult = ({Offset offset, PopoverPlacement placement});

/// Places a popover of size [child] beside [anchor] in [viewport]: the
/// placement [Popover] lays its content out with, and a tooltip its chip.
///
/// The popover opens on [side] of the anchor, lined up by [align] and
/// shifted by [alignOffset] (see [Popover.alignOffset]), [gap] plus
/// [arrowHeight] off it. It keeps [side] when it fits there, and otherwise
/// flips to the opposite side only when that has more room; with [flip]
/// false, it keeps [side] whatever the room. It is then kept
/// [margin] inside the viewport on both axes, but never parted from the
/// anchor: at most flush with its far edge, so an anchor scrolled out of view
/// takes the popover with it.
///
/// With an [arrowHeight], the placement's [PopoverPlacement.arrowOffset] is
/// across from the anchor's middle, and at least [arrowPadding] from either
/// end of the edge — the popover's corner radius plus half the arrow's width,
/// so the arrow never runs into a rounded corner.
@internal
PopoverPlacementResult placePopover({
  required Rect anchor,
  required Size child,
  required Size viewport,
  required PopoverSide side,
  bool flip = true,
  required PopoverAlign align,
  required double gap,
  double alignOffset = 0,
  double arrowHeight = 0,
  double arrowPadding = 0,
  required TextDirection textDirection,
  double margin = _popoverMargin,
}) {
  final ltr = textDirection == TextDirection.ltr;
  final offAnchor = gap + arrowHeight;
  double room(AxisDirection toward) =>
      _room(anchor, viewport, toward, offAnchor, margin);

  var toward = _directionOf(side, textDirection);
  final vertical = axisDirectionToAxis(toward) == Axis.vertical;
  final preferred = room(toward);
  if (flip &&
      (vertical ? child.height : child.width) > preferred &&
      room(flipAxisDirection(toward)) > preferred) {
    toward = flipAxisDirection(toward);
  }

  // Away from the edge lined up: toward the end, or the start for `end`.
  var shift = align == PopoverAlign.end ? -alignOffset : alignOffset;
  double dx, dy;
  if (vertical) {
    if (!ltr) shift = -shift;
    final leading = (align == PopoverAlign.start) == ltr;
    dx =
        (align == PopoverAlign.center
            ? anchor.center.dx - child.width / 2
            : leading
            ? anchor.left
            : anchor.right - child.width) +
        shift;
    dy = toward == AxisDirection.down
        ? anchor.bottom + offAnchor
        : anchor.top - offAnchor - child.height;
  } else {
    dy =
        switch (align) {
          PopoverAlign.start => anchor.top,
          PopoverAlign.center => anchor.center.dy - child.height / 2,
          PopoverAlign.end => anchor.bottom - child.height,
        } +
        shift;
    dx = toward == AxisDirection.right
        ? anchor.right + offAnchor
        : anchor.left - offAnchor - child.width;
  }

  dx = _clampInto(dx, viewport.width, child.width, margin);
  dy = _clampInto(dy, viewport.height, child.height, margin);
  // At most flush with the anchor's far edge, so the clamp never parts
  // them; a no-op while the anchor is at least partly on screen.
  if (vertical) {
    dx = dx.clamp(anchor.left - child.width, anchor.right);
    dy = dy.clamp(
      anchor.top - offAnchor - child.height,
      anchor.bottom + offAnchor,
    );
  } else {
    dx = dx.clamp(
      anchor.left - offAnchor - child.width,
      anchor.right + offAnchor,
    );
    dy = dy.clamp(anchor.top - child.height, anchor.bottom);
  }

  double? arrowOffset;
  if (arrowHeight > 0) {
    final (target, edge) = vertical
        ? (anchor.center.dx - dx, child.width)
        : (anchor.center.dy - dy, child.height);
    arrowOffset = edge < 2 * arrowPadding
        ? edge / 2
        : target.clamp(arrowPadding, edge - arrowPadding);
  }
  return (
    offset: Offset(dx, dy),
    placement: PopoverPlacement(
      side: _sideOf(toward, textDirection),
      align: align,
      arrowOffset: arrowOffset,
    ),
  );
}

/// The physical direction [side] opens toward from the anchor.
AxisDirection _directionOf(PopoverSide side, TextDirection textDirection) {
  final ltr = textDirection == TextDirection.ltr;
  return switch (side) {
    PopoverSide.bottom => AxisDirection.down,
    PopoverSide.top => AxisDirection.up,
    PopoverSide.start => ltr ? AxisDirection.left : AxisDirection.right,
    PopoverSide.end => ltr ? AxisDirection.right : AxisDirection.left,
  };
}

/// The [PopoverSide] that opens toward [direction].
PopoverSide _sideOf(AxisDirection direction, TextDirection textDirection) {
  final ltr = textDirection == TextDirection.ltr;
  return switch (direction) {
    AxisDirection.down => PopoverSide.bottom,
    AxisDirection.up => PopoverSide.top,
    AxisDirection.left => ltr ? PopoverSide.start : PopoverSide.end,
    AxisDirection.right => ltr ? PopoverSide.end : PopoverSide.start,
  };
}

/// Room between [anchor], [gap] off it, and the viewport's [margin] toward
/// [direction].
double _room(
  Rect anchor,
  Size viewport,
  AxisDirection direction,
  double gap,
  double margin,
) => math.max(0, switch (direction) {
  AxisDirection.down => viewport.height - anchor.bottom - gap - margin,
  AxisDirection.up => anchor.top - gap - margin,
  AxisDirection.left => anchor.left - gap - margin,
  AxisDirection.right => viewport.width - anchor.right - gap - margin,
});

/// [Popover.availableSizeOf]: along [side]'s axis, the larger of the two
/// sides' room — the popover keeps [side] when it fits there and otherwise
/// flips only toward more room, so this is the room of whichever side it
/// ends up on whenever a cap to it binds — or, with [flip] false, [side]'s
/// room alone; and across it, the viewport less its margins.
Size _availableSize({
  required Rect anchor,
  required Size viewport,
  required PopoverSide side,
  bool flip = true,
  required double gap,
  required TextDirection textDirection,
  required double margin,
}) {
  final toward = _directionOf(side, textDirection);
  final room = _room(anchor, viewport, toward, gap, margin);
  final along = flip
      ? math.max(
          room,
          _room(anchor, viewport, flipAxisDirection(toward), gap, margin),
        )
      : room;
  return axisDirectionToAxis(toward) == Axis.vertical
      ? Size(math.max(0, viewport.width - 2 * margin), along)
      : Size(along, math.max(0, viewport.height - 2 * margin));
}

double _clampInto(
  double value,
  double extent,
  double childExtent,
  double margin,
) {
  final max = extent - childExtent - margin;
  if (max < margin) return margin;
  return value.clamp(margin, max);
}

/// Paints a popover's arrow: a triangle standing on the edge of the painted
/// box that faces the anchor, pointing out at it.
///
/// The triangle's base reaches [hairline] into the box, so the box's own
/// border is hidden under it; it is filled with [fill], the box's colour,
/// and only its two slanted edges are stroked, in [border]. Given as the
/// `foregroundPainter` of a [CustomPaint] around the box, it paints over the
/// box's border and outside its bounds.
///
/// Where it stands comes from [placement], [Popover.placementOf]'s, which
/// also repaints it in the frame the popover moves, or else from a fixed
/// [side] and [offset] (see [PopoverPlacement.side] and
/// [PopoverPlacement.arrowOffset]). A [shadow] is drawn outside the box
/// only.
@internal
class PopoverArrowPainter extends CustomPainter {
  final ValueListenable<PopoverPlacement>? placement;
  final PopoverSide? side;
  final double? offset;
  final TextDirection textDirection;
  final double width;
  final double height;
  final Color fill;
  final Color border;
  final double hairline;
  final List<BoxShadow> shadow;

  PopoverArrowPainter({
    this.placement,
    this.side,
    this.offset,
    required this.textDirection,
    required this.width,
    required this.height,
    required this.fill,
    required this.border,
    this.hairline = 1,
    this.shadow = const [],
  }) : assert(
         placement != null || side != null,
         'Give the arrow a placement, or a side and an offset',
       ),
       super(
         repaint: placement is _PlacementNotifier
             ? placement.repaint
             : placement,
       );

  @override
  void paint(Canvas canvas, Size size) {
    final placed = placement?.value;
    final side = placed?.side ?? this.side!;
    final at = placed == null ? offset : placed.arrowOffset;
    if (at == null || width <= 0 || height <= 0) return;

    final toward = _directionOf(side, textDirection);
    // A point [along] the edge that faces the anchor, [out] beyond it.
    Offset point(double along, double out) => switch (toward) {
      AxisDirection.down => Offset(along, -out),
      AxisDirection.up => Offset(along, size.height + out),
      AxisDirection.right => Offset(-out, along),
      AxisDirection.left => Offset(size.width + out, along),
    };
    final half = width / 2;
    final corners = [
      point(at - half, -hairline),
      point(at - half, 0),
      point(at, height),
      point(at + half, 0),
      point(at + half, -hairline),
    ];
    final body = Path()..addPolygon(corners, true);

    if (shadow.isNotEmpty) {
      final box = Offset.zero & size;
      canvas
        ..save()
        ..clipPath(
          Path()
            ..fillType = PathFillType.evenOdd
            ..addRect(box.inflate(height + 64))
            ..addRect(box),
        );
      for (final s in shadow) {
        canvas.drawPath(
          body.shift(s.offset),
          Paint()
            ..color = s.color
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, s.blurSigma),
        );
      }
      canvas.restore();
    }
    canvas.drawPath(body, Paint()..color = fill);
    if (hairline > 0) {
      canvas.drawPath(
        Path()..addPolygon(corners.sublist(1, 4), false),
        Paint()
          ..color = border
          ..style = PaintingStyle.stroke
          ..strokeWidth = hairline,
      );
    }
  }

  @override
  bool shouldRepaint(PopoverArrowPainter old) =>
      old.placement != placement ||
      old.side != side ||
      old.offset != offset ||
      old.textDirection != textDirection ||
      old.width != width ||
      old.height != height ||
      old.fill != fill ||
      old.border != border ||
      old.hairline != hairline ||
      !listEquals(old.shadow, shadow);
}
