import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'field_chrome.dart';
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
/// A field that is disabled while it has the keyboard, or taken from the page,
/// leaves it on nothing: Flutter would hand it to the control used before the
/// field, and a second Enter, or one held down, press that. Held down in the
/// field, Enter submits it once.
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

  /// Around the field.
  final _node = FocusNode(debugLabel: 'KeptSelection');

  /// What remembers which of its controls have had the keyboard: the page, or
  /// the dialog, the field is on.
  late FocusScopeNode _page;

  bool _enabled = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _page = FocusScope.of(context, createDependency: false);
    final enabled = FieldStateScope.of(context).enabled;
    // Ahead of the text field, which hands the keyboard on as it is built. A
    // dialog over the page would give it back to the field.
    if (_enabled &&
        !enabled &&
        (_page.focusedChild?.ancestors.contains(_node) ?? false)) {
      _forget();
    }
    _enabled = enabled;
  }

  /// Has the page forget which controls have had the keyboard, and leaves it on
  /// nothing if it is in the field.
  void _forget() {
    final holder = FocusManager.instance.primaryFocus;
    // Another window has it.
    if (holder == FocusManager.instance.rootScope) return;
    // A page forgets as the control that has the keyboard lets go of it, and
    // the field may be out of the page already.
    final node = FocusNode();
    final attachment = node.attach(context)..reparent(parent: _page);
    node
      ..requestFocus()
      ..unfocus();
    attachment.detach();
    node.dispose();
    if (!_node.hasFocus) holder?.requestFocus();
  }

  /// What had the keyboard in the field as it was taken from the page, which
  /// gets it back if the field was only moved.
  FocusNode? _taken;

  @override
  void deactivate() {
    // Escape gives up what the field was shown for, and a pop-up that goes
    // with its field is closed: both give the keyboard back to what had it.
    if (_node.hasFocus && !_escaped && popoverRequestOf(context) == null) {
      _taken = FocusManager.instance.primaryFocus;
      _forget();
    }
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    _taken?.requestFocus();
    _taken = null;
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_follow);
    _node.dispose();
    super.dispose();
  }

  /// Whether the last key pressed in the field is Tab, which can move the
  /// keyboard from the field into a popover open beside it, and back. The key
  /// is not asked whether it is down: one released outside the window never
  /// says so.
  bool _tabbed = false;

  /// Whether the last key pressed in the field is Escape.
  bool _escaped = false;

  KeyEventResult _onKeyEvent(FocusNode _, KeyEvent event) {
    final key = event.logicalKey;
    _tabbed = event is! KeyUpEvent && key == LogicalKeyboardKey.tab;
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    _escaped = key == LogicalKeyboardKey.escape;
    final enter =
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter;
    return enter && event is KeyRepeatEvent && _oneLine
        ? KeyEventResult.handled
        : KeyEventResult.ignored;
  }

  /// Whether the keyboard is in a text of one line. In one of many, each Enter
  /// is one more.
  bool get _oneLine =>
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<EditableText>()
          ?.maxLines ==
      1;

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
    if (holder.nearestScope != _page) return true;
    final at = holder.context;
    return at != null && isInPopoverOver(at, context);
  }

  void _cover(bool covered) {
    if (covered != _covered) setState(() => _covered = covered);
  }

  @override
  Widget build(BuildContext context) => Focus(
    focusNode: _node,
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
