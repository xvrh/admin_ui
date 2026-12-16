import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/spacing.dart';
import '../../theme/tokens.dart';
import 'tappable.dart';
import 'tip.dart';

/// One choice in a [SwatchRow].
class const SwatchOption<T>(
  final T value,
  final Color color,
  final String label, {

  /// The key of the swatch built for this option, to find it by in a test.
  final Key? key,
});

/// A row of color dots for a choice whose values *are* colors (an accent, a
/// section's background tint): the swatch shows the value better than a label
/// could.
///
/// A radio group: one Tab stop (the picked swatch, else the first); the arrow
/// keys move to the next or previous swatch and pick it, wrapping around, and
/// Home and End jump to the ends. Each swatch is announced as a radio, by its
/// [SwatchOption.label] and with its checked state, inside a group named
/// [semanticLabel].
///
/// A null [onChanged] disables the row, which leaves the Tab order.
class const SwatchRow<T>({
  super.key,
  required final List<SwatchOption<T>> options,
  required final T value,
  final ValueChanged<T>? onChanged,

  /// The group's accessible name: the question the swatches answer.
  final String? semanticLabel,
}) extends StatefulWidget {
  @override
  State<SwatchRow<T>> createState() => _SwatchRowState<T>();
}

class _SwatchRowState<T> extends State<SwatchRow<T>> {
  /// Each 18px dot sits in a 24px hit box; the gap is shaved by the 6px of
  /// padding so the dots keep their spacing.
  static const _box = 24.0;
  static const _dot = 18.0;

  final _nodes = <FocusNode>[];

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(SwatchRow<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void dispose() {
    for (final node in _nodes) {
      node.dispose();
    }
    super.dispose();
  }

  /// One focus node per swatch; only the Tab stop, the picked swatch or
  /// else the first, is in the traversal order.
  void _sync() {
    final options = widget.options;
    while (_nodes.length < options.length) {
      _nodes.add(FocusNode(debugLabel: 'Swatch ${_nodes.length}'));
    }
    while (_nodes.length > options.length) {
      _nodes.removeLast().dispose();
    }
    final picked = options.indexWhere((o) => o.value == widget.value);
    final tabStop = picked < 0 ? 0 : picked;
    for (final (i, node) in _nodes.indexed) {
      node.skipTraversal = i != tabStop;
    }
  }

  void _pick(int index) {
    final value = widget.options[index].value;
    if (value != widget.value) widget.onChanged?.call(value);
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final current = _nodes.indexWhere((n) => n.hasPrimaryFocus);
    if (current < 0) return KeyEventResult.ignored;
    final count = widget.options.length;
    final forward = Directionality.of(context) == TextDirection.ltr ? 1 : -1;
    final int target;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowRight:
        target = current + forward;
      case LogicalKeyboardKey.arrowLeft:
        target = current - forward;
      case LogicalKeyboardKey.arrowDown:
        target = current + 1;
      case LogicalKeyboardKey.arrowUp:
        target = current - 1;
      case LogicalKeyboardKey.home:
        target = 0;
      case LogicalKeyboardKey.end:
        target = count - 1;
      default:
        return KeyEventResult.ignored;
    }
    final index = target % count;
    _nodes[index].requestFocus();
    _pick(index);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final options = widget.options;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      role: SemanticsRole.radioGroup,
      label: widget.semanticLabel,
      child: Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onKeyEvent: _onKey,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < options.length; i++) ...[
              if (i > 0) const Gap(AdminSpacing.sm - (_box - _dot)),
              _swatch(context, i),
            ],
          ],
        ),
      ),
    );
  }

  Widget _swatch(BuildContext context, int index) {
    final colors = context.colors;
    final option = widget.options[index];
    final selected = option.value == widget.value;
    return Tip(
      message: option.label,
      excludeFromSemantics: true,
      // The picked swatch stays enabled: it holds the Tab stop, and a tap on
      // it changes nothing.
      child: Tappable(
        key: option.key,
        onTap: widget.onChanged == null ? null : () => _pick(index),
        semanticLabel: option.label,
        excludeSemantics: true,
        checked: selected,
        inMutuallyExclusiveGroup: true,
        focusNode: _nodes[index],
        focusRadius: _box / 2,
        child: SizedBox.square(
          dimension: _box,
          child: Center(
            child: Container(
              width: _dot,
              height: _dot,
              padding: const EdgeInsets.all(AdminSpacing.xxs),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? colors.primary : colors.border,
                  width: selected
                      ? context.stroke.indicator
                      : context.stroke.hairline,
                ),
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: option.color,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
