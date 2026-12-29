import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'enter_keeps_focus.dart';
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
/// Enter held down in the field submits it once. In a field of several lines
/// where it is one more line, each repeat is another.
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

  /// Builds the field, with the `selectAllOnFocus` to give it: null for the
  /// platform's own.
  required final Widget Function(BuildContext context, bool? selectAllOnFocus)
  builder,

  /// Called once the keyboard has gone from the field to something else on
  /// its page, or to nothing, for a field that takes in what was typed as it
  /// is left. What opens over the field does not leave it.
  final VoidCallback? onLeft,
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

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    _tabbed =
        event is! KeyUpEvent && event.logicalKey == LogicalKeyboardKey.tab;
    return event is KeyRepeatEvent && _enterSubmits
        ? dropHeldEnter(node, event)
        : KeyEventResult.ignored;
  }

  /// Whether the keyboard is in a text that Enter submits, and does not give one
  /// more line.
  bool get _enterSubmits {
    final text = FocusManager.instance.primaryFocus?.context
        ?.findAncestorWidgetOfExactType<EditableText>();
    if (text == null) return false;
    // Flutter's own when the text names none.
    final action =
        text.textInputAction ??
        (text.keyboardType == TextInputType.multiline
            ? TextInputAction.newline
            : TextInputAction.done);
    return text.maxLines == 1 || action != TextInputAction.newline;
  }

  void _onFocusChange(bool focused) {
    if (focused) {
      FocusManager.instance.removeListener(_follow);
      _cover(false);
    } else if (_tabbed) {
      _tabbed = false;
      widget.onLeft?.call();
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
    _cover(over);
    if (over) return;
    FocusManager.instance.removeListener(_follow);
    widget.onLeft?.call();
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
      child: widget.builder(context, _covered ? false : null),
    ),
  );
}
