import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/admin_ui_localizations.dart';
import '../../l10n/sections/display_messages.dart';
import '../../theme/spacing.dart';
import '../../theme/tokens.dart';
import '../drag_escape.dart';
import '../text_metrics.dart';
import 'chrome_theme.dart';
import 'focus_ring.dart';
import 'keyboard_focus.dart';
import 'popover.dart';
import 'tappable.dart' show ReadingFocusNode;

/// One figure of a [ChartReading]: a series' value, or a slice's.
@internal
class const ChartFigure(
  /// As the chart writes it, a dash where it has none.
  final String value, {

  /// The series or slice it is of; null where the chart has only one.
  final String? name,

  /// The colour [name] is drawn in.
  final Color? color,

  /// The share of the whole it is, after it: '46%'.
  final String? share,
});

/// What a chart says at one of its [ChartPlaces]: the figures there, under
/// the category or the date they are of.
@internal
class const ChartReading(
  final List<ChartFigure> figures, {

  /// Null, or empty, where the place has no name of its own.
  final String? title,
}) {
  /// All of it in one phrase, for a screen reader: 'Jun 7: Web: 12, Shop: 8'.
  String phrase(DisplayMessages messages) {
    final all = messages.joinParts([
      for (final ChartFigure(:name, :value, :share) in figures)
        switch ((name, messages.joinParts([value, ?share]))) {
          (null || '', final text) => text,
          (final name?, final text) => messages.statValue(name, text),
        },
    ]);
    return switch (title) {
      null || '' => all,
      final title => messages.statValue(title, all),
    };
  }
}

/// The places of a chart that can be read, in the order the arrow keys go
/// through them: its categories, its instants or its slices. Offsets and
/// rects are the chart's own, at the size given.
@internal
abstract class const ChartPlaces() {
  int get length;
  bool get isEmpty => length == 0;

  /// Whether the chart is a ring, clear at the corners of its box.
  bool get round => false;

  /// The place a pointer at [position] reads, null where there is none.
  int? at(Offset position, Size size);

  /// What [place] takes of the chart, for a screen reader to outline.
  Rect boxOf(int place, Size size);

  /// What the card about [place] stands beside, and where.
  Rect anchorOf(int place, Size size);
  (PopoverSide, PopoverAlign) sideOf(int place);

  ChartReading read(int place);

  /// Marks [place] over the chart.
  void mark(Canvas canvas, Size size, int place);
}

/// Reads a chart: the pointer resting on one of its [places] shows a card
/// with what it says there, and marks the place on the chart.
///
/// It shows at once, as the pointer moves from one place to the next, and goes
/// as it leaves. The chart is one Tab stop, its last place: the left and right
/// arrows read the place on that side, Home and End the first and the last.
/// A finger held down reads the place under it, and goes on as it moves; the
/// card then stays until the next touch. Escape puts it away until the pointer
/// has left and comes back, or an arrow is pressed.
///
/// The card is over the page, not in the chart, whose card or panel would cut
/// it. The pointer goes through it, and it is left out of the page's text
/// and of the semantics tree, where each place is a node of its own.
@internal
class const ChartReadout({
  super.key,
  required final ChartPlaces places,

  /// Whether pointing, holding and the keys show anything. A screen reader
  /// is told of the places all the same.
  required final bool enabled,

  /// The chart, with the painter that marks the place being read over it.
  required final Widget Function(CustomPainter marks) builder,
}) extends StatefulWidget {
  @override
  State<ChartReadout> createState() => _ChartReadoutState();
}

class _ChartReadoutState extends State<ChartReadout>
    with KeyboardFocusWatch<ChartReadout> {
  final _portal = OverlayPortalController(debugLabel: 'Chart readout');
  final _node = ReadingFocusNode(debugLabel: 'Chart');

  /// The place under the pointer or the finger.
  int? _pointed;

  /// Where the pointer was on the screen as [_pointed] was read.
  Offset _pointer = Offset.zero;

  /// It was a finger: the place stays read once it is lifted.
  bool _held = false;

  /// The place the keys last went to; null is the chart's last.
  int? _stop;

  /// Escape put away what the pointer reads, until it leaves.
  bool _pointerAway = false;

  /// Escape put away what the keyboard reads, until it reads another place or
  /// the focus moves.
  bool _keysAway = false;

  /// Escape puts the card away wherever the focus is, and does no more, as
  /// with a tooltip: the dialog the chart is in stays open.
  late final _escape = DragEscape(
    () => _change(() {
      _pointerAway = _pointed != null;
      _keysAway = holdsFocus;
    }),
  );

  /// The place the keyboard is on, while its focus shows.
  int? get _focused {
    // Before the places are counted, which sorts those of a chart over time.
    if (!widget.enabled || !showsFocus) return null;
    final last = widget.places.length - 1;
    return last < 0 ? null : (_stop ?? last).clamp(0, last);
  }

  /// The place being read.
  int? get _place {
    if (!widget.enabled || _pointerAway) return null;
    if (_pointed case final place? when place < widget.places.length) {
      return place;
    }
    return _keysAway ? null : _focused;
  }

  @override
  void didUpdateWidget(ChartReadout old) {
    super.didUpdateWidget(old);
    // Its data gone, or the readout turned off. The overlay cannot change
    // while the page is being built.
    if (_portal.isShowing != (_place != null)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _sync();
      });
    }
  }

  @override
  void dispose() {
    _escape.dispose();
    _node.dispose();
    super.dispose();
  }

  void _change(VoidCallback change) {
    setState(change);
    _sync();
  }

  /// Shows the card, or puts it away, as there is a place to read or not.
  void _sync() {
    // A chart outside any overlay is still marked, without a card.
    final shows = _place != null && Overlay.maybeOf(context) != null;
    if (shows != _portal.isShowing) shows ? _portal.show() : _portal.hide();
    _place != null ? _escape.start() : _escape.end();
  }

  /// Reads what is at [pointer], a point of the screen.
  void _read(Offset pointer, {bool held = false}) {
    if (!widget.enabled) return;
    _pointer = pointer;
    final box = context.findRenderObject()! as RenderBox;
    final place = widget.places.at(box.globalToLocal(pointer), box.size);
    if (place == _pointed && held == _held) return;
    _change(() {
      _pointed = place;
      _held = held;
    });
  }

  void _leave() {
    if (_pointed == null && !_pointerAway) return;
    _change(() {
      _pointed = null;
      _held = _pointerAway = false;
    });
  }

  void _goTo(int place) {
    _change(() {
      _stop = place;
      _pointed = null;
      _held = _pointerAway = _keysAway = false;
    });
    _reveal(place);
  }

  /// Scrolls [place] into view, along a chart wider than what it scrolls in.
  void _reveal(int place) {
    final box = context.findRenderObject()! as RenderBox;
    box.showOnScreen(rect: widget.places.anchorOf(place, box.size));
  }

  @override
  void onKeyboardFocus() => _change(() {
    // Escape shows a focus that was hidden, as any key does. With no card to
    // put away it is the page's.
    if (!_portal.isShowing &&
        HardwareKeyboard.instance.isLogicalKeyPressed(
          LogicalKeyboardKey.escape,
        )) {
      _keysAway = true;
    }
  });

  /// Goes by the chart's own focus, not that of a button in a donut's centre.
  void _onFocusChange(bool _) {
    final focused = _node.hasPrimaryFocus;
    if (focused == holdsFocus) return;
    final manager = FocusManager.instance;
    final tab = HardwareKeyboard.instance.isLogicalKeyPressed(
      LogicalKeyboardKey.tab,
    );
    _change(() {
      holdsFocus = focused;
      // Not for another window, which gives the focus back as it was.
      if (tab || !focused && manager.primaryFocus != manager.rootScope) {
        _keysAway = false;
      }
    });
    // Tab shows one end of a chart wider than its scroll view. The focus given
    // back by a dialog or a window scrolls nothing.
    if (_focused case final place? when tab) _reveal(place);
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent || !node.hasPrimaryFocus) {
      return KeyEventResult.ignored;
    }
    final last = widget.places.length - 1;
    if (last < 0) return KeyEventResult.ignored;
    // Alt and the left arrow is the browser's Back.
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isAltPressed ||
        keyboard.isControlPressed ||
        keyboard.isMetaPressed ||
        keyboard.isShiftPressed) {
      return KeyEventResult.ignored;
    }
    final at = _place ?? (_stop ?? last).clamp(0, last);
    final back = switch (Directionality.of(context)) {
      TextDirection.ltr => LogicalKeyboardKey.arrowLeft,
      TextDirection.rtl => LogicalKeyboardKey.arrowRight,
    };
    final to = switch (event.logicalKey) {
      LogicalKeyboardKey.home => 0,
      LogicalKeyboardKey.end => last,
      LogicalKeyboardKey.arrowLeft ||
      LogicalKeyboardKey.arrowRight => at + (event.logicalKey == back ? -1 : 1),
      _ => null,
    };
    if (to == null) return KeyEventResult.ignored;
    _goTo(to.clamp(0, last));
    return KeyEventResult.handled;
  }

  /// A screen reader has gone to [place].
  void _onSemanticsFocus(int place) {
    KeyboardFocus.instance.show(_node);
    _node.requestFocus();
    _goTo(place);
  }

  Widget _card(BuildContext context, OverlayChildLayoutInfo info) {
    final place = _place;
    if (place == null) return const SizedBox.shrink();
    // Scrolled sideways or given other data, the chart may have another place
    // under a pointer at rest.
    if (place == _pointed && !_held) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _pointed != null && !_held) _read(_pointer);
      });
    }
    final places = widget.places;
    final (side, align) = places.sideOf(place);
    final anchor = MatrixUtils.transformRect(
      info.childPaintTransform,
      places.anchorOf(place, info.childSize),
    );
    // Laid out where nothing paints it, such as in a list's cache extent.
    if (!anchor.isFinite) return const SizedBox.shrink();
    return IgnorePointer(
      child: ExcludeSemantics(
        // No text of the page, for a drag or a select-all to take.
        child: SelectionContainer.disabled(
          child: CustomSingleChildLayout(
            delegate: _CardLayout(
              anchor: anchor,
              chart: MatrixUtils.transformRect(
                info.childPaintTransform,
                Offset.zero & info.childSize,
              ),
              round: places.round,
              side: side,
              align: align,
              textDirection: Directionality.of(context),
            ),
            child: _ReadingCard(places.read(place)),
          ),
        ),
      ),
    );
  }

  /// How far outside a chart its focus ring ends, in any theme: clear of the
  /// names on the axes, which start at the chart's edge, and of the dot on its
  /// last point, which reaches over it.
  static const _ringReach = 10.0;

  static const _fingers = {
    PointerDeviceKind.touch,
    PointerDeviceKind.stylus,
    PointerDeviceKind.invertedStylus,
  };

  @override
  Widget build(BuildContext context) {
    final enabled = widget.enabled;
    final chart = widget.builder(
      _MarksPainter(
        places: widget.places,
        place: _place,
        focused: _focused,
        messages: context.adminL10n.display,
        textDirection: Directionality.of(context),
        // As a [Focus] does: on iOS the reader's focus is not the keyboard's.
        onFocus: enabled && defaultTargetPlatform != TargetPlatform.iOS
            ? _onSemanticsFocus
            : null,
      ),
    );
    final round = widget.places.round;
    final gap = round
        ? 0.0
        : math.max(0.0, _ringReach - FocusRing.reachOf(context));
    return TapRegion(
      enabled: _held,
      onTapOutside: (_) => _leave(),
      child: Focus(
        focusNode: _node,
        canRequestFocus: enabled && !widget.places.isEmpty,
        // Each place says whether it has the focus.
        includeSemantics: false,
        onFocusChange: _onFocusChange,
        onKeyEvent: _onKey,
        child: MouseRegion(
          // Not as it enters: a page scrolled under a still pointer would
          // open the card of every chart that passes.
          onHover: (event) {
            // A browser has a finger hover where it was lifted, and nothing
            // tells that it has left.
            if (event.kind != PointerDeviceKind.touch) {
              _read(event.position);
            }
          },
          onExit: (_) => _leave(),
          child: Listener(
            onPointerDown: (_) {
              if (_held) _leave();
            },
            child: GestureDetector(
              excludeFromSemantics: true,
              supportedDevices: _fingers,
              onLongPressStart: enabled
                  ? (press) {
                      _pointerAway = false;
                      _read(press.globalPosition, held: true);
                    }
                  : null,
              onLongPressMoveUpdate: enabled
                  ? (press) => _read(press.globalPosition, held: true)
                  : null,
              child: OverlayPortal.overlayChildLayoutBuilder(
                controller: _portal,
                overlayChildBuilder: _card,
                child: Stack(
                  fit: StackFit.passthrough,
                  clipBehavior: Clip.none,
                  children: [
                    chart,
                    Positioned(
                      left: -gap,
                      top: -gap,
                      right: -gap,
                      bottom: -gap,
                      child: IgnorePointer(
                        child: FocusRing(
                          focused: holdsFocus,
                          // More than half the side of any chart is a circle.
                          radius: round
                              ? 1000
                              : context.radii.radiusSmall + gap,
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Marks the place being read over a chart, and tells the semantics tree of
/// every place.
class const _MarksPainter({
  required final ChartPlaces places,
  required final int? place,

  /// The place the keyboard is on.
  required final int? focused,
  required final DisplayMessages messages,
  required final TextDirection textDirection,

  /// Null where the places take no focus.
  required final ValueChanged<int>? onFocus,
}) extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    if (place case final place?) places.mark(canvas, size, place);
  }

  /// The most places a screen reader is told of. Thousands of nodes take
  /// seconds to put in order, and no one listens to them all.
  static const _maxNodes = 300;

  /// Past [_maxNodes] places, evenly spread ones, the last, and the one the
  /// keyboard is on. Counted from the first: one more at the end of a live
  /// chart leaves the others' nodes, and a reader's place among them.
  @override
  SemanticsBuilderCallback get semanticsBuilder => (size) {
    final last = places.length - 1;
    final step = (places.length / _maxNodes).ceil();
    return [
      for (var i = 0; i <= last; i++)
        if (i % step == 0 || i == last || i == focused)
          // A chart as its panel opens may have no room for its plot yet.
          if (places.boxOf(i, size) case final box when !box.isEmpty)
            CustomPainterSemantics(
              key: ValueKey(i),
              rect: box,
              properties: SemanticsProperties(
                label: places.read(i).phrase(messages),
                textDirection: textDirection,
                sortKey: OrdinalSortKey(i.toDouble()),
                focused: onFocus == null ? null : i == focused,
                onFocus: switch (onFocus) {
                  final onFocus? => () => onFocus(i),
                  null => null,
                },
              ),
            ),
    ];
  };

  // What is marked moves with the chart, which is built again with it.
  @override
  bool shouldRepaint(_MarksPainter old) => place != null || old.place != null;

  @override
  bool shouldRebuildSemantics(_MarksPainter old) =>
      places != old.places ||
      focused != old.focused ||
      messages != old.messages ||
      textDirection != old.textDirection ||
      onFocus != old.onFocus;
}

/// Puts the card beside [anchor], on [side] where it has the room and on the
/// other where it has not. Where that would lay it over the place it is about,
/// it goes over or under the chart instead.
class _CardLayout({
  required final Rect anchor,

  /// The chart's box, and whether it is a ring in it.
  required final Rect chart,
  required final bool round,
  required final PopoverSide side,
  required final PopoverAlign align,
  required final TextDirection textDirection,
}) extends SingleChildLayoutDelegate {
  static const _margin = AdminSpacing.md;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.deflate(const EdgeInsets.all(_margin)).loosen();

  /// Whether [card] hides what it is about: a column of the plot, or any of
  /// the ring, whose middle holds a figure too.
  bool _hides(Rect card) {
    if (!round) return card.overlaps(anchor);
    final center = chart.center;
    final nearest = Offset(
      center.dx.clamp(card.left, card.right),
      center.dy.clamp(card.top, card.bottom),
    );
    return (nearest - center).distance < chart.shortestSide / 2;
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    Offset place(Rect anchor, PopoverSide side, PopoverAlign align) =>
        placePopover(
          anchor: anchor,
          child: childSize,
          viewport: size,
          side: side,
          align: align,
          gap: AdminSpacing.md,
          textDirection: textDirection,
          margin: _margin,
        ).offset;
    final beside = place(anchor, side, align);
    if (!_hides(beside & childSize)) return beside;
    return place(
      Rect.fromLTRB(anchor.left, chart.top, anchor.right, chart.bottom),
      // On a slice's own half of the ring. Over a plot first, where a finger
      // held on it leaves the card in sight.
      round && anchor.center.dy > chart.center.dy
          ? PopoverSide.bottom
          : PopoverSide.top,
      PopoverAlign.center,
    );
  }

  @override
  bool shouldRelayout(_CardLayout old) =>
      old.anchor != anchor ||
      old.chart != chart ||
      old.round != round ||
      old.side != side ||
      old.align != align ||
      old.textDirection != textDirection;
}

/// The card: what is read, on the surface of a popover.
class const _ReadingCard(final ChartReading reading) extends StatelessWidget {
  /// Its widest at the normal text size. A longer name is cut.
  static const _maxWidth = 280.0;

  /// The least of a name to stand before its value, at the normal text size.
  static const _minName = 64.0;

  @override
  Widget build(BuildContext context) {
    final page = context.colors;
    return ChromeTheme(
      palette: page.withSurface(page.popoverSurface),
      child: LayoutBuilder(
        builder: (context, constraints) => _surface(
          context,
          math.min(
            constraints.maxWidth,
            MediaQuery.textScalerOf(context).scale(_maxWidth),
          ),
        ),
      ),
    );
  }

  Widget _surface(BuildContext context, double maxWidth) {
    final colors = context.colors;
    final type = context.type;
    final corners = BorderRadius.circular(context.radii.radiusMenu);
    final title = reading.title ?? '';
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: corners,
          boxShadow: context.elevation.md,
        ),
        child: Material(
          color: colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: corners,
            side: context.overlayStyle.popoverEdge(colors),
          ),
          clipBehavior: Clip.antiAlias,
          // More series than the screen has room for are cut, not an error.
          child: SingleChildScrollView(
            primary: false,
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(
              horizontal: AdminSpacing.lg,
              vertical: AdminSpacing.md,
            ),
            child: IntrinsicWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (title.isNotEmpty)
                    Text(
                      title,
                      style: type.caption.copyWith(
                        color: colors.foregroundMuted,
                      ),
                    ),
                  for (final (i, figure) in reading.figures.indexed) ...[
                    if (i > 0 || title.isNotEmpty) const Gap(AdminSpacing.xs),
                    _figure(context, figure, maxWidth - 2 * AdminSpacing.lg),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The name, then the value at the end of the line, [room] wide at most.
  /// The name gives way to the value, down to a few letters: a value that
  /// leaves it no more goes under it.
  Widget _figure(BuildContext context, ChartFigure figure, double room) {
    final colors = context.colors;
    final type = context.type;
    const tabular = [FontFeature.tabularFigures()];
    final nameStyle = type.body.copyWith(color: colors.foregroundSecondary);
    final valueStyle = type.bodyStrong.copyWith(
      color: colors.foreground,
      fontFeatures: tabular,
    );
    final shareStyle = type.body.copyWith(
      color: colors.foregroundMuted,
      fontFeatures: tabular,
    );
    final ChartFigure(:value, :color, :share) = figure;
    final name = figure.name ?? '';
    final valueText = Text(
      value,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: valueStyle,
    );
    if (name.isEmpty && color == null) return valueText;

    final named = [
      if (color != null) ...[ChartSwatch(color), const Gap(AdminSpacing.sm)],
      Expanded(
        child: Text(
          name,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: nameStyle,
        ),
      ),
    ];
    final shared = [
      if (share != null) ...[
        const Gap(AdminSpacing.sm),
        Text(share, style: shareStyle),
      ],
    ];
    final left =
        room -
        (color == null ? 0 : ChartSwatch.side + AdminSpacing.sm) -
        AdminSpacing.lg -
        textWidthOf(context, value, valueStyle) -
        (share == null
            ? 0
            : AdminSpacing.sm + textWidthOf(context, share, shareStyle));
    final needed = math.min(
      MediaQuery.textScalerOf(context).scale(_minName),
      textWidthOf(context, name, nameStyle),
    );
    if (left >= needed) {
      return Row(
        children: [...named, const Gap(AdminSpacing.lg), valueText, ...shared],
      );
    }
    return Column(
      children: [
        Row(children: named),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Flexible(child: valueText),
            ...shared,
          ],
        ),
      ],
    );
  }
}

/// The square of colour before the name of a series or a slice.
@internal
class const ChartSwatch(final Color color, {super.key})
    extends StatelessWidget {
  /// Even, so it centres on whole pixels beside its label.
  static const side = 8.0;

  @override
  Widget build(BuildContext context) {
    // A quarter of the swatch at most, so a rounder theme keeps a square
    // swatch rather than a dot.
    final corner = math.min(context.radii.radiusSmall, side / 4);
    return Container(
      width: side,
      height: side,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(corner),
      ),
    );
  }
}
