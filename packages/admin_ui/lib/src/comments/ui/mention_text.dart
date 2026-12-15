/// @docImport '../../common/ui/tappable.dart';
library;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../../common/ui/text_selection_area.dart';
import '../../theme/contrast.dart';
import '../../theme/spacing.dart';
import '../../theme/tokens.dart';
import '../mentions.dart';

/// A stored comment body as the reader sees it: each `<@id>` token as
/// `@Name`, the name resolved by [nameOf] as it renders, in the theme's link
/// colour at its strong weight; the rest in [style] (the body style when
/// null). Where the link colour reads as the text's own — a neutral primary,
/// as shadcn's — each mention also sits on a chip, a wash of that colour, so
/// it stands apart in every theme.
///
/// The text can be selected and copied, mentions by their names. Under a
/// [SelectionArea] it takes part in that one, so a selection can run on
/// past it; under a tap target ([Tappable], [CursorRegion]) it is left out,
/// as every label there is; elsewhere it is a selection area of its own,
/// unless [selectable] is false.
class const MentionText(
  /// The body, mentions as tokens ([tokenizeMentions]).
  final String body, {
  super.key,

  /// A mentioned user's display name, by id.
  required final String Function(String id) nameOf,
  final TextStyle? style,
  final int? maxLines,
  final TextOverflow? overflow,

  /// Whether the text is a selection area of its own where neither a
  /// [SelectionArea] nor a tap target is above it.
  final bool selectable = true,
}) extends StatelessWidget {
  /// Under this contrast with the text around it, the link colour does not
  /// set a mention apart.
  static const _apart = 1.5;

  @override
  Widget build(BuildContext context) {
    final type = context.type;
    final colors = context.colors;
    final base = style ?? type.body;
    final ink = base.color ?? DefaultTextStyle.of(context).style.color;
    final chip = ink != null && contrastRatio(colors.primaryText, ink) < _apart;
    final mention = type
        .weighted(base, type.spec.strong)
        .copyWith(color: colors.primaryText);
    final mentions = <TextRange>[];
    var offset = 0;
    final spans = <TextSpan>[];
    for (final run in mentionRuns(body, nameOf)) {
      final isMention = run.mentionId != null;
      if (isMention) {
        mentions.add(TextRange(start: offset, end: offset + run.text.length));
      }
      spans.add(TextSpan(text: run.text, style: isMention ? mention : null));
      offset += run.text.length;
    }
    Widget text = Text.rich(
      TextSpan(style: base, children: spans),
      maxLines: maxLines,
      overflow: overflow,
    );
    if (chip && mentions.isNotEmpty) {
      text = _MentionChips(
        ranges: mentions,
        color: colors.primaryText.withValues(alpha: colors.stateLayer.selected),
        radius: context.radii.radiusSmall,
        child: text,
      );
    }
    // Any scope, live or disabled by a tap target above: the text joins it or
    // stays plain, and opens no area of its own.
    final scope = context
        .dependOnInheritedWidgetOfExactType<SelectionRegistrarScope>();
    if (!selectable || scope != null) {
      return text;
    }
    return TextSelectionArea(child: text);
  }
}

/// Paints a rounded [color] chip behind each of [ranges] of the text below
/// it, a line at a time, without moving the text.
class const _MentionChips({
  required final List<TextRange> ranges,
  required final Color color,
  required final double radius,
  required Widget super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderMentionChips createRenderObject(BuildContext context) =>
      _RenderMentionChips(ranges, color, radius);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderMentionChips renderObject,
  ) {
    renderObject
      ..ranges = ranges
      ..color = color
      ..radius = radius;
  }
}

class _RenderMentionChips(
  var List<TextRange> _ranges,
  var Color _color,
  var double _radius,
) extends RenderProxyBox {
  /// How far a chip reaches past its glyphs: a step of the spacing scale
  /// across, a hairline down, so chips on two lines of body text keep
  /// apart.
  static const _padding = EdgeInsets.symmetric(
    horizontal: AdminSpacing.xxs,
    // token-literal: under the line's leading, below the spacing scale
    vertical: 1,
  );
  set ranges(List<TextRange> value) {
    if (listEquals(value, _ranges)) return;
    _ranges = value;
    markNeedsPaint();
  }

  set color(Color value) {
    if (value == _color) return;
    _color = value;
    markNeedsPaint();
  }

  set radius(double value) {
    if (value == _radius) return;
    _radius = value;
    markNeedsPaint();
  }

  /// The paragraph under the single-child wrappers `Text` puts above it (a
  /// mouse region under a [SelectionArea]).
  RenderParagraph? get _paragraph {
    RenderObject? node = child;
    while (node is RenderObjectWithChildMixin<RenderBox>) {
      node = node.child;
    }
    return node is RenderParagraph ? node : null;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final paragraph = _paragraph;
    if (paragraph != null) {
      final transform = paragraph.getTransformTo(this);
      final paint = Paint()..color = _color;
      final radius = Radius.circular(_radius);
      for (final range in _ranges) {
        final boxes = paragraph.getBoxesForSelection(
          TextSelection(baseOffset: range.start, extentOffset: range.end),
        );
        for (final box in boxes) {
          final rect = MatrixUtils.transformRect(transform, box.toRect());
          context.canvas.drawRRect(
            RRect.fromRectAndRadius(
              _padding.inflateRect(rect).shift(offset),
              radius,
            ),
            paint,
          );
        }
      }
    }
    super.paint(context, offset);
  }
}
