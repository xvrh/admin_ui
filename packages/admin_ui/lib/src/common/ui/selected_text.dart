import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// What is selected in [selectables], as it stands on the screen: a line
/// break between two lines, a tab between two columns, a space between two
/// texts side by side, and nothing between two that touch. Null where nothing
/// is selected.
///
/// Flutter puts the texts end to end, so two rows of a table came out as one
/// word. Text that is not drawn, such as that of a page kept behind the one
/// shown, is left out. A [SelectionContainer] that joins its own texts keeps
/// its say. A row of [SelectedCell]s is one line, whatever is in its cells.
///
/// Flutter hands a line's texts from left to right: under
/// [TextDirection.rtl], a line is read from the right.
@internal
SelectedContent? joinSelected(
  List<Selectable> selectables,
  TextDirection direction,
) {
  if (selectables.every((s) => s.getSelectedContent() == null)) return null;
  final pieces = [...selectables.expand(_piecesOf)];
  final lines = <List<String>>[];
  _Piece? last;
  for (final piece in pieces) {
    // Copied alone, a cell keeps its lines.
    final text = piece.cell != null && pieces.length > 1
        ? piece.text.replaceAll(_breaks, ' ')
        : piece.text;
    final gap = last == null ? null : _between(last, piece);
    if (gap == null) {
      lines.add([text]);
    } else {
      lines.last
        ..add(gap)
        ..add(text);
    }
    last = piece;
  }
  final joined = StringBuffer();
  for (final (i, line) in lines.indexed) {
    final text = (direction == .rtl ? line.reversed : line).join();
    joined.write(text);
    if (i < lines.length - 1 && !text.endsWith('\n')) joined.write('\n');
  }
  return SelectedContent(plainText: joined.toString());
}

/// What would start a line or a column inside a cell.
final _breaks = RegExp(r'\s*[\n\t]\s*');

/// A cell of a table, whose text is copied as one: a row is a line, with a
/// tab for each column from one cell to the next, so an empty cell between
/// them keeps its column. A row that has scrolled away is still one, and a
/// drag inside a cell selects nothing beside it.
///
/// Does nothing where text is not selected.
@internal
class const SelectedCell({
  super.key,

  /// What the cells of a row have in common, and no other cell of the page.
  required final Object row,

  required final int column,
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<SelectedCell> createState() => _SelectedCellState();
}

class _SelectedCellState extends State<SelectedCell> {
  final _texts = _CellTexts();

  @override
  void dispose() {
    _texts.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (SelectionContainer.maybeOf(context) == null) return widget.child;
    _texts
      ..row = widget.row
      ..column = widget.column
      ..direction = Directionality.of(context);
    return SelectionContainer(delegate: _texts, child: widget.child);
  }
}

class _CellTexts extends StaticSelectionContainerDelegate {
  Object? row;
  int column = 0;
  TextDirection direction = .ltr;

  @override
  SelectedContent? getSelectedContent() => joinSelected(selectables, direction);

  /// Flutter places a drag by the lines of text: the second line of a cell is
  /// below the one line of the cells beside it, whose text was selected with
  /// it. Here a drag is in one cell, and past the whole of those before it.
  @override
  SelectionResult handleSelectionEdgeUpdate(SelectionEdgeUpdateEvent event) {
    final transform = getTransformTo(null);
    // A row that has scrolled away is nowhere.
    if (transform.entry(3, 3) == 0) {
      return super.handleSelectionEdgeUpdate(event);
    }
    final cell = MatrixUtils.transformRect(
      transform,
      Offset.zero & containerSize,
    );
    // Past the end of a scroll view, Flutter gives it an infinite position,
    // which is no number once it has gone through two.
    final at = event.globalPosition.isFinite
        ? SelectionUtils.getResultBasedOnRect(cell, event.globalPosition)
        : SelectionResult.next;
    if (at == .end) {
      final inside = super.handleSelectionEdgeUpdate(event);
      return inside == .pending ? inside : at;
    }
    final position = at == .next
        ? cell.bottomRight + const Offset(1, 1)
        : cell.topLeft - const Offset(1, 1);
    super.handleSelectionEdgeUpdate(
      event.type == .endEdgeUpdate
          ? SelectionEdgeUpdateEvent.forEnd(
              globalPosition: position,
              granularity: event.granularity,
            )
          : SelectionEdgeUpdateEvent.forStart(
              globalPosition: position,
              granularity: event.granularity,
            ),
    );
    return at;
  }
}

/// A selected text and where it stands.
class const _Piece(
  final String text, {
  required final Selectable selectable,

  /// Null for a [Selectable] that does not tell.
  required final RenderObject? render,

  /// The text's own box, in [render]'s coordinates: narrower than the slot
  /// it was laid out in.
  required final Rect box,

  /// The cell this is the text of.
  final _CellTexts? cell,
}) {
  /// [box] in the coordinates of [ancestor], or null where the text has no
  /// place: a list keeps a selected row that has scrolled away, and lays it
  /// out nowhere.
  Rect? boxIn(RenderObject? ancestor) {
    final transform = selectable.getTransformTo(ancestor);
    if (transform.entry(3, 3) == 0) return null;
    final placed = MatrixUtils.transformRect(transform, box);
    return placed.isFinite ? placed : null;
  }
}

Iterable<_Piece> _piecesOf(Selectable selectable) sync* {
  final text = selectable.getSelectedContent()?.plainText;
  if (text == null || text.isEmpty) return;
  final Object self = selectable;
  if (self is State<SelectionContainer>) {
    if (!Visibility.of(self.context)) return;
    final render = self.context.findRenderObject();
    // A [Text]: one piece, whatever widgets are among its words.
    if (render is RenderParagraph) {
      if (!isDrawn(render)) return;
      yield _Piece(
        text,
        selectable: selectable,
        render: render,
        box: _around(textBoxesOf(render)) ?? Offset.zero & render.size,
      );
      return;
    }
    // A scroll view, or another container that puts its texts end to end:
    // its texts are joined as the area's own.
    if (self.widget.delegate case MultiSelectableSelectionContainerDelegate(
      selectables: final inside,
    )) {
      if (self.widget.delegate case final _CellTexts cell) {
        final box = self.context.findRenderObject()! as RenderBox;
        if (!isDrawn(box)) return;
        yield _Piece(
          text,
          selectable: selectable,
          render: box,
          box: Offset.zero & box.size,
          cell: cell,
        );
        return;
      }
      final endToEnd = inside
          .map((s) => s.getSelectedContent()?.plainText ?? '')
          .join();
      if (text == endToEnd) {
        yield* inside.expand(_piecesOf);
        return;
      }
    }
  }
  final render = switch (self) {
    State(:final context) => context.findRenderObject(),
    RenderObject() => self,
    _ => null,
  };
  if (render != null && !isDrawn(render)) return;
  yield _Piece(
    text,
    selectable: selectable,
    render: render,
    box: _around(selectable.boundingBoxes) ?? Rect.zero,
  );
}

/// The boxes [paragraph]'s text is drawn in, one or more to a line, each as
/// tall as the line.
@internal
List<Rect> textBoxesOf(RenderParagraph paragraph) => [
  for (final box in paragraph.getBoxesForSelection(
    TextSelection(
      baseOffset: 0,
      extentOffset: paragraph.text
          .toPlainText(includeSemanticsLabels: false)
          .length,
    ),
    boxHeightStyle: .max,
  ))
    box.toRect(),
];

Rect? _around(List<Rect> boxes) => boxes.isEmpty
    ? null
    : boxes.reduce((around, box) => around.expandToInclude(box));

/// Whether nothing around [render] keeps it from being drawn: an [Offstage],
/// an [Opacity] of 0. A row that has scrolled out of its list counts as
/// drawn, as it was when it was selected, unless [kept] is false: what a list
/// or a tab view only keeps alive then does not.
@internal
bool isDrawn(RenderObject render, {bool kept = true}) {
  var child = render;
  for (var at = render.parent; at != null; at = at.parent) {
    if ((!kept || at is RenderProxyBox || at is RenderProxySliver) &&
        !at.paintsChild(child)) {
      return false;
    }
    child = at;
  }
  return true;
}

/// What stands between [a] and [b], the text that follows it: null for a
/// line break.
String? _between(_Piece a, _Piece b) {
  if ((a.cell, b.cell) case (final from?, final to?)) {
    return from.row == to.row ? '\t' * (to.column - from.column).abs() : null;
  }
  if (a.text.endsWith('\n')) return null;
  final around = _commonAncestor(a.render, b.render);
  final from = a.boxIn(around);
  final to = b.boxIn(around);
  if (from == null || to == null) return null;

  final shared = math.min(from.bottom, to.bottom) - math.max(from.top, to.top);
  if (shared < math.min(from.height, to.height) / 2) return null;

  // Text boxes that touch can stand a rounding apart, or over each other.
  final gap = to.left - from.right;
  if (gap < -1) return null;
  if (gap > _widestSpace) return '\t';
  final spaced =
      gap <= 1 ||
      a.text.trimRight().length < a.text.length ||
      b.text.trimLeft().length < b.text.length;
  return spaced ? '' : ' ';
}

/// How far apart two texts of one phrase stand at most. The cells of a
/// table are further apart in every theme.
const _widestSpace = 12.0;

RenderObject? _commonAncestor(RenderObject? a, RenderObject? b) {
  while (a != null && b != null && a != b) {
    if (a.depth > b.depth) {
      a = a.parent;
    } else if (b.depth > a.depth) {
      b = b.parent;
    } else {
      a = a.parent;
      b = b.parent;
    }
  }
  return a == b ? a : null;
}
