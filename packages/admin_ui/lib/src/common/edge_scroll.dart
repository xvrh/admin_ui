import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Scrolls what lies under a dragged thing while the pointer is held near
/// its edge, so that a drag reaches a place out of sight.
///
/// It goes faster the nearer the pointer is to the edge, starts gently
/// wherever the pointer came in, and stops as the pointer leaves the edge or
/// there is nothing left to scroll. A thing picked up beside an edge scrolls
/// nothing until it is moved toward that edge: most are on their way
/// elsewhere. The owner says where the pointer is with [follow], through the
/// whole drag, and [stop]s with it.
class EdgeScroller {
  /// What the pointer at a place on the screen can scroll now, each along
  /// its own axis. Asked again at every step.
  final Iterable<ScrollableState> Function(Offset pointer) scrollablesAt;

  /// Called after each step that moved something.
  final VoidCallback? onScrolled;

  /// How near an edge the pointer has to be.
  static const _band = 48.0;

  /// The speed at the edge itself, in pixels a second.
  static const _fastest = 875.0;

  /// How long it takes to reach the speed of the place the pointer is at.
  static const _easing = 0.4;

  /// The longest step made in one frame, in seconds: a page that was busy
  /// for longer does not leap.
  static const _longestStep = 0.05;

  /// How far the pointer has to come toward an edge first.
  static const _approach = 8.0;

  late final Ticker _ticker;
  Offset? _pointer;

  /// All of where the pointer has been.
  Rect? _been;
  Duration _last = Duration.zero;

  /// For how many seconds each scrollable has been moving.
  Map<ScrollPosition, double> _moving = {};

  EdgeScroller({
    required TickerProvider vsync,
    required this.scrollablesAt,
    this.onScrolled,
  }) {
    _ticker = vsync.createTicker(_step);
  }

  /// The pointer is at [pointer], a place on the screen. To be called again
  /// when it moves or when what is under it may have changed.
  void follow(Offset pointer) {
    _pointer = pointer;
    final here = pointer & Size.zero;
    _been = _been?.expandToInclude(here) ?? here;
    if (_ticker.isActive || _pulls(pointer).isEmpty) return;
    _last = Duration.zero;
    _ticker.start();
  }

  /// The drag is over.
  void stop() {
    _pointer = _been = null;
    _rest();
  }

  void _rest() {
    _moving = {};
    _ticker.stop();
  }

  void dispose() => _ticker.dispose();

  void _step(Duration elapsed) {
    final seconds = math.min(
      (elapsed - _last).inMicroseconds / Duration.microsecondsPerSecond,
      _longestStep,
    );
    _last = elapsed;
    final pointer = _pointer;
    final pulls = pointer == null ? const <Never>[] : _pulls(pointer);
    if (pulls.isEmpty) return _rest();

    var moved = false;
    final moving = <ScrollPosition, double>{};
    for (final (position, pull) in pulls) {
      final since = (_moving[position] ?? 0) + seconds;
      moving[position] = since;
      final speed = _fastest * pull * math.min(1, since / _easing);
      final to = (position.pixels + speed * seconds).clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      );
      if (to == position.pixels) continue;
      position.jumpTo(to);
      moved = true;
    }
    _moving = moving;
    if (moved) onScrolled?.call();
  }

  /// How hard the pointer pulls on each scrollable that can still go its
  /// way: up to 1 toward its end, up to -1 toward its start.
  List<(ScrollPosition, double)> _pulls(Offset pointer) => [
    for (final scrollable in scrollablesAt(pointer))
      if (_pullOn(scrollable, pointer) case final pull when pull != 0)
        (scrollable.position, pull),
  ];

  double _pullOn(ScrollableState scrollable, Offset pointer) {
    final box = scrollable.context.findRenderObject();
    final position = scrollable.position;
    if (box is! RenderBox || !box.hasSize || !position.hasContentDimensions) {
      return 0;
    }
    final local = box.globalToLocal(pointer);
    final been = _been ?? pointer & Size.zero;
    // Where the pointer is, how far there is to go, and how far it has come
    // toward the one edge and toward the other.
    final (at, extent, back, on) = switch (position.axis) {
      Axis.horizontal => (
        local.dx,
        box.size.width,
        been.right - pointer.dx,
        pointer.dx - been.left,
      ),
      Axis.vertical => (
        local.dy,
        box.size.height,
        been.bottom - pointer.dy,
        pointer.dy - been.top,
      ),
    };
    // Something small keeps a middle that does not scroll.
    final near = math.min(_band, extent / 3);
    var pull = 0.0;
    if (at < near && back >= _approach) {
      pull = math.max(0.0, at / near) - 1;
    } else if (at > extent - near && on >= _approach) {
      pull = 1 - math.max(0.0, (extent - at) / near);
    }
    // The start of a row that reads right to left is on the right.
    if (axisDirectionIsReversed(position.axisDirection)) pull = -pull;
    final done = pull < 0
        ? position.pixels <= position.minScrollExtent
        : position.pixels >= position.maxScrollExtent;
    return done ? 0 : pull;
  }
}
