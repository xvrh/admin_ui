import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'popover.dart';

/// Gives the text field [builder] makes its cursor and its selection back
/// when the keyboard comes back to it from what opened over it: a dialog, a
/// sheet, a menu, a popover, another window.
///
/// On the web and the desktop a one-line field selects all of its text each
/// time it takes the keyboard, so after a dialog the next key typed would
/// replace it. Reached with Tab, or from another field, it still does, as a
/// browser's fields do.
///
/// Nothing the field shows is text of the page around it: a drag across a
/// form selects neither its hint, which stays in the tree once the field is
/// filled, nor its prefix.
///
/// Every [EditableText] of the kit that can hold one line is in one, except
/// a field that is always to be typed over.
@internal
class const KeptSelection({
  super.key,

  /// Whether the field takes the keyboard on a text the user is still typing:
  /// a search box opened by a letter typed on its button, or on a row of its
  /// menu. The cursor then stays after that text however the field is
  /// reached, for the next letter to follow it.
  final bool typing = false,

  /// Builds the field, with the `selectAllOnFocus` to give it: null for the
  /// platform's own.
  required final Widget Function(BuildContext context, bool? selectAllOnFocus)
  builder,
}) extends StatefulWidget {
  @override
  State<KeptSelection> createState() => _KeptSelectionState();
}

class _KeptSelectionState extends State<KeptSelection> {
  /// Whether all that has had the keyboard since the field lost it is over
  /// the field. The field is built with it before the keyboard is back, as
  /// Flutter decides what to select the moment it is.
  bool _covered = false;

  @override
  void dispose() {
    FocusManager.instance.removeListener(_follow);
    super.dispose();
  }

  /// Whether the last key pressed in the field is Tab, which can move the
  /// keyboard from the field into a popover open beside it, and back. The key
  /// is not asked whether it is down: one released outside the window never
  /// says so.
  bool _tabbed = false;

  KeyEventResult _onKeyEvent(FocusNode _, KeyEvent event) {
    _tabbed =
        event is! KeyUpEvent && event.logicalKey == LogicalKeyboardKey.tab;
    return KeyEventResult.ignored;
  }

  void _onFocusChange(bool focused) {
    if (focused) {
      FocusManager.instance.removeListener(_follow);
      _cover(false);
    } else if (_tabbed) {
      _tabbed = false;
    } else {
      FocusManager.instance.addListener(_follow);
      _follow();
    }
  }

  /// Once something beside the field has had the keyboard, the field is
  /// entered anew.
  void _follow() {
    final holder = FocusManager.instance.primaryFocus;
    final over = holder == null || _isOver(holder);
    if (!over) FocusManager.instance.removeListener(_follow);
    _cover(over);
  }

  /// A dialog has a focus scope of its own, and so has the window that is
  /// left; a popover's content is in the scope of the page it is on.
  bool _isOver(FocusNode holder) {
    if (holder.nearestScope !=
        FocusScope.of(context, createDependency: false)) {
      return true;
    }
    final at = holder.context;
    return at != null && isInPopoverOver(at, context);
  }

  void _cover(bool covered) {
    if (covered != _covered) setState(() => _covered = covered);
  }

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    includeSemantics: false,
    onKeyEvent: _onKeyEvent,
    onFocusChange: _onFocusChange,
    child: SelectionContainer.disabled(
      child: widget.builder(context, widget.typing || _covered ? false : null),
    ),
  );
}
