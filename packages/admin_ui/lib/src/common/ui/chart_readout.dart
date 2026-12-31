/// @docImport 'chart.dart';
library;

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
import 'chrome_theme.dart';
import 'focus_ring.dart';
import 'keyboard_focus.dart';
import 'popover.dart';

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
/// comes back or an arrow is pressed.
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

  /// The corners of the focus ring around the chart.
  required final double radius,

  /// The chart, with the painter that marks the place being read over it.
  required final Widget Function(CustomPainter marks) builder,
}) extends StatefulWidget {
  @override
  State<ChartReadout> createState() => _ChartReadoutState();
}

class _ChartReadoutState extends State<ChartReadout>
    with KeyboardFocusWatch<ChartReadout> {
  final _portal = OverlayPortalController(debugLabel: 'Chart readout');
  final _node = FocusNode(debugLabel: 'Chart');

  /// The place under the pointer or the finger.
  int? _pointed;

  /// It was a finger: the place stays read once it is lifted.
  bool _held = false;

  /// The place the keys last went to; null is the chart's last.
  int? _stop;

  /// Escape was pressed.
  bool _dismissed = false;

  /// Whether [_onEarlyKey] hears the keys.
  bool _hearsKeys = false;

  /// The place the keyboard is on, while its focus shows.
  int? get _focused {
    final last = widget.places.length - 1;
    if (last < 0 || !widget.enabled || !showsFocus) return null;
    return (_stop ?? last).clamp(0, last);
  }

  /// The place being read.
  int? get _place {
    if (!widget.enabled || _dismissed) return null;
    if (_pointed case final place? when place < widget.places.length) {
      return place;
    }
    return _focused;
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
    _hearKeys(false);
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
    _hearKeys(_place != null);
  }

  void _hearKeys(bool hears) {
    if (hears == _hearsKeys) return;
    _hearsKeys = hears;
    hears
        ? FocusManager.instance.addEarlyKeyEventHandler(_onEarlyKey)
        : FocusManager.instance.removeEarlyKeyEventHandler(_onEarlyKey);
  }

  /// Escape puts the card away wherever the focus is, and does no more, as
  /// with a tooltip: the dialog the chart is in stays open.
  KeyEventResult _onEarlyKey(KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape) {
      return KeyEventResult.ignored;
    }
    _change(() => _dismissed = true);
    return KeyEventResult.handled;
  }

  void _read(Offset position, {bool held = false}) {
    if (!widget.enabled) return;
    final size = (context.findRenderObject()! as RenderBox).size;
    final place = widget.places.at(position, size);
    if (place == _pointed && held == _held) return;
    _change(() {
      _pointed = place;
      _held = held;
    });
  }

  void _leave() {
    if (_pointed == null && !_dismissed) return;
    _change(() {
      _pointed = null;
      _held = false;
      _dismissed = false;
    });
  }

  void _goTo(int place) => _change(() {
    _stop = place;
    _pointed = null;
    _held = false;
    _dismissed = false;
  });

  @override
  void onKeyboardFocus() => _change(() {});

  void _onFocusChange(bool focused) => _change(() {
    holdsFocus = focused;
    _dismissed = false;
  });

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final last = widget.places.length - 1;
    if (event is KeyUpEvent || last < 0) return KeyEventResult.ignored;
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
    return TapRegion(
      enabled: _held,
      onTapOutside: (_) => _leave(),
      child: Focus(
        focusNode: _node,
        canRequestFocus: enabled,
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
              _read(event.localPosition);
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
                      _dismissed = false;
                      _read(press.localPosition, held: true);
                    }
                  : null,
              onLongPressMoveUpdate: enabled
                  ? (press) => _read(press.localPosition, held: true)
                  : null,
              child: OverlayPortal.overlayChildLayoutBuilder(
                controller: _portal,
                overlayChildBuilder: _card,
                child: FocusRing(
                  focused: holdsFocus,
                  radius: widget.radius,
                  child: chart,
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

  @override
  SemanticsBuilderCallback get semanticsBuilder =>
      (size) => [
        for (var i = 0; i < places.length; i++)
          CustomPainterSemantics(
            key: ValueKey(i),
            rect: places.boxOf(i, size),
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

  // What is marked moves with the chart, which is built again with it.
  @override
  bool shouldRepaint(_MarksPainter old) => place != null || old.place != null;

  @override
  bool shouldRebuildSemantics(_MarksPainter old) => true;
}

/// Puts the card beside [anchor], on [side] where it has the room and on the
/// other where it has not.
class _CardLayout({
  required final Rect anchor,
  required final PopoverSide side,
  required final PopoverAlign align,
  required final TextDirection textDirection,
}) extends SingleChildLayoutDelegate {
  static const _margin = AdminSpacing.md;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.deflate(const EdgeInsets.all(_margin)).loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) => placePopover(
    anchor: anchor,
    child: childSize,
    viewport: size,
    side: side,
    align: align,
    gap: AdminSpacing.md,
    textDirection: textDirection,
    margin: _margin,
  ).offset;

  @override
  bool shouldRelayout(_CardLayout old) =>
      old.anchor != anchor ||
      old.side != side ||
      old.align != align ||
      old.textDirection != textDirection;
}

/// The card: what is read, on the surface of a popover.
class const _ReadingCard(final ChartReading reading) extends StatelessWidget {
  /// Its widest at the normal text size. A longer name is cut.
  static const _maxWidth = 280.0;

  @override
  Widget build(BuildContext context) {
    final page = context.colors;
    return ChromeTheme(
      palette: page.withSurface(page.popoverSurface),
      child: Builder(builder: _surface),
    );
  }

  Widget _surface(BuildContext context) {
    final colors = context.colors;
    final type = context.type;
    final corners = BorderRadius.circular(context.radii.radiusMenu);
    final title = reading.title ?? '';
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.textScalerOf(context).scale(_maxWidth),
      ),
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
                    _figure(context, figure),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _figure(BuildContext context, ChartFigure figure) {
    final colors = context.colors;
    final type = context.type;
    const tabular = [FontFeature.tabularFigures()];
    final value = Text(
      figure.value,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: type.bodyStrong.copyWith(
        color: colors.foreground,
        fontFeatures: tabular,
      ),
    );
    final name = figure.name ?? '';
    if (name.isEmpty && figure.color == null) return value;
    return Row(
      children: [
        if (figure.color case final color?) ...[
          ChartSwatch(color),
          const Gap(AdminSpacing.sm),
        ],
        Expanded(
          child: Text(
            name,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: type.body.copyWith(color: colors.foregroundSecondary),
          ),
        ),
        const Gap(AdminSpacing.lg),
        value,
        if (figure.share case final share?) ...[
          const Gap(AdminSpacing.sm),
          Text(
            share,
            style: type.body.copyWith(
              color: colors.foregroundMuted,
              fontFeatures: tabular,
            ),
          ),
        ],
      ],
    );
  }
}

/// The square of colour before the name of a series or a slice.
@internal
class const ChartSwatch(final Color color, {super.key})
    extends StatelessWidget {
  /// Even, so it centres on whole pixels beside its label.
  static const _side = 8.0;

  @override
  Widget build(BuildContext context) {
    // A quarter of the swatch at most, so a rounder theme keeps a square
    // swatch rather than a dot.
    final corner = math.min(context.radii.radiusSmall, _side / 4);
    return Container(
      width: _side,
      height: _side,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(corner),
      ),
    );
  }
}
