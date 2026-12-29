import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// The selection across the lines of a view that builds only those near what
/// is in sight, a log or a document, and the view's own once it is of every
/// line.
///
/// Flutter's selection is that of the lines that are built. Select-all took
/// them alone, a line scrolled to later was not selected, and a copy held a few
/// dozen lines of a log of thousands with nothing to say so. Flutter also keeps
/// a line it has selected built, wherever the reader scrolls: each one passed
/// would slow the next, and with one out of view select-all throws.
///
/// So once all is selected none of the lines is for Flutter, which lets the
/// list drop them as ever: each draws itself as selected, by
/// [WholeSelectionLine], and the view reports, and copies, the whole. That
/// takes in a line whose text Flutter leaves out of every selection, as one
/// that a click folds.
///
/// It goes in a [SelectionContainer] between the view's `TextSelectionArea` and
/// its list, with its [key].
@internal
class WholeSelection extends StaticSelectionContainerDelegate {
  /// Keeps the container as the area builds what is around it anew, as when a
  /// view is dragged to another place in a list: a second container would take
  /// this selection before the first one leaves it, and it would have none.
  final key = GlobalKey();

  /// How many lines are built.
  int _built = 0;

  int _length = 0;
  String Function() _text = () => '';

  /// Whether every line is selected.
  ValueListenable<bool> get whole => _whole;
  final _whole = ValueNotifier(false);

  /// Takes how many lines the view has as it is built, in what may be another
  /// size, and what a copy of them all holds.
  void update({required int length, required String Function() text}) {
    _length = length;
    _text = text;
    if (!_whole.value) return;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (_whole.value) layoutDidChange();
    });
  }

  /// Lets go of a selection whose lines have all gone, and their list with
  /// them.
  void forget() => _whole.value = false;

  /// Forgets where a selection was dragged once the list has gone, or the next
  /// one would show it at the same place.
  @override
  void remove(Selectable selectable) {
    super.remove(selectable);
    if (selectables.isEmpty) clearInternalSelectionState();
  }

  @override
  void dispose() {
    // False for the callback of an [update] in this very frame.
    _whole
      ..value = false
      ..dispose();
    super.dispose();
  }

  @override
  SelectionResult dispatchSelectionEvent(SelectionEvent event) {
    if (event is SelectAllSelectionEvent) {
      _whole.value = true;
      super.dispatchSelectionEvent(const ClearSelectionEvent());
      return .none;
    }
    if (_whole.value) {
      switch (event) {
        // The second is a tap or a mouse's drag on a phone, which starts a new
        // selection with no word that this one goes.
        case ClearSelectionEvent() ||
            SelectionEdgeUpdateEvent(type: .startEdgeUpdate):
          _whole.value = false;
          // Where no line is one that Flutter selects, nothing else would say
          // that there is no selection left to copy.
          super.dispatchSelectionEvent(const ClearSelectionEvent());
        // A right-click on macOS, whose word is selected already.
        case SelectWordSelectionEvent():
          return .end;
        // Shift with a click or an arrow, which moves an edge of the
        // selection. Flutter moves it between the lines that are built, so
        // with more of them the whole stays selected. So it does where none is
        // one that Flutter selects.
        default:
          if (_built < _length || selectables.isEmpty) return .end;
          _whole.value = false;
          // The clear of select-all missed a list whose lines had all gone in
          // that frame, and Flutter's selects all of a cleared one only.
          super.dispatchSelectionEvent(const ClearSelectionEvent());
          super.dispatchSelectionEvent(const SelectAllSelectionEvent());
      }
    }
    // Kept, the edges of a drag over nothing that Flutter selects would be
    // those of a selection in the texts that come there.
    if (selectables.isEmpty && event is SelectionEdgeUpdateEvent) return .none;
    return super.dispatchSelectionEvent(event);
  }

  /// Says it has text to select where the list has none for Flutter: when each
  /// line in sight is one that a click folds, for select-all to come here, and
  /// in the frame after a burst or a scroll past every line that was built, as
  /// Flutter throws at a text that leaves its area as the area lets go of a
  /// selection.
  @override
  SelectionGeometry get value => super.value.copyWith(hasContent: true);

  @override
  SelectionGeometry getSelectionGeometry() {
    if (!_whole.value) {
      final lines = super.getSelectionGeometry();
      // The place of a click is no selection while its line is out of view, or
      // Flutter throws there at Shift with an arrow.
      return lines.status == .collapsed && lines.startSelectionPoint == null
          ? const SelectionGeometry(status: .none, hasContent: true)
          : lines;
    }
    final view = Offset.zero & containerSize;
    return SelectionGeometry(
      status: .uncollapsed,
      hasContent: true,
      selectionRects: [view],
      startSelectionPoint: SelectionPoint(
        localPosition: view.topLeft,
        lineHeight: 0,
        handleType: .left,
      ),
      endSelectionPoint: SelectionPoint(
        localPosition: view.bottomRight,
        lineHeight: 0,
        handleType: .right,
      ),
    );
  }

  @override
  SelectedContent? getSelectedContent() => _whole.value
      ? SelectedContent(plainText: _text())
      : super.getSelectedContent();
}

/// A line of the view that [selection] is the one of, or its words alone:
/// draws the texts in [child] as selected while the whole is, in the boxes and
/// the colour of Flutter's own selection.
///
/// Flutter would select a new line one frame after it is built, and would keep
/// the old length of a line whose words change in place. The second happens to
/// every line in view as a log full to its limit drops its oldest line for each
/// new one. Drawn here, a line shows as selected, and whole, in the very frame
/// that brings it.
///
/// Each line has one, which is how [selection] knows of those that are built.
@internal
class const WholeSelectionLine({
  super.key,

  /// The same one for as long as the line is in the view.
  required final WholeSelection selection,
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<WholeSelectionLine> createState() => _WholeSelectionLineState();
}

class _WholeSelectionLineState extends State<WholeSelectionLine> {
  @override
  void initState() {
    super.initState();
    widget.selection._built++;
  }

  @override
  void dispose() {
    widget.selection._built--;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _Highlight(shown: widget.selection.whole, child: widget.child);
}

class const _Highlight({
  required final ValueListenable<bool> shown,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderHighlight createRenderObject(BuildContext context) =>
      _RenderHighlight(shown, _colorOf(context));

  @override
  void updateRenderObject(BuildContext context, _RenderHighlight highlight) =>
      highlight.color = _colorOf(context);

  /// The colour a [Text] gives its own selection.
  static Color _colorOf(BuildContext context) =>
      DefaultSelectionStyle.of(context).selectionColor ??
      DefaultSelectionStyle.defaultColor;
}

class _RenderHighlight(final ValueListenable<bool> shown, var Color _color)
    extends RenderProxyBox {
  set color(Color value) {
    if (value == _color) return;
    _color = value;
    if (shown.value) markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    shown.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    shown.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (shown.value) visitChildren((child) => _draw(child, context, offset));
    super.paint(context, offset);
  }

  void _draw(RenderObject under, PaintingContext context, Offset offset) {
    if (under is! RenderParagraph) {
      return under.visitChildren((child) => _draw(child, context, offset));
    }
    final paint = Paint()..color = _color;
    final toLine = under.getTransformTo(this);
    final all = TextSelection(
      baseOffset: 0,
      extentOffset: under.text.toPlainText().length,
    );
    for (final box in under.getBoxesForSelection(all)) {
      final rect = MatrixUtils.transformRect(toLine, box.toRect());
      context.canvas.drawRect(rect.shift(offset), paint);
    }
  }
}
