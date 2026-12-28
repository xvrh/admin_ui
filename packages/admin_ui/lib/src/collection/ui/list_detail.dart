/// @docImport '../collection.dart';
/// @docImport '../../common/ui/split_view.dart';
library;

import 'package:material_ui/material_ui.dart';

import '../../theme/tokens.dart';
import 'return_focus.dart';

/// A list that stays in view beside the record opened from it: for records
/// of a few fields, edited one after the other, where a page each would hide
/// the list at every step.
///
/// While [detail] is null the list has the whole width. With one, the list
/// narrows to [listWidth] at the start and the detail takes the rest, so a
/// click on another row changes the detail in place. [list] is told which of
/// the two it is (`beside`), to draw itself down to what names a row:
///
/// ```dart
/// ListDetail(
///   detail: open == null ? null : OrderPage(open, onBack: _close),
///   list: (context, beside) => Collection<Order>(
///     controller: orders,
///     columns: beside ? [name] : columns,
///     openRow: open,
///     onRowTap: (order) => _open(order.id),
///   ),
/// )
/// ```
///
/// The list is one widget throughout: its scroll, its focus and what was
/// typed in its search stay as the detail comes and goes. Keep what stands
/// above its rows as tall in both, and a row stays under the pointer that
/// clicked it.
///
/// Where the two do not fit, the detail under [minDetailWidth], it covers
/// the list, as a page of its own would; `beside` is then false, and the
/// list waits behind it at its full width. So the detail always carries its
/// own way back. As it closes, the focus returns to where it was in the
/// list.
///
/// For panes the user resizes, such as two lists or a list that is never
/// alone, use a [SplitView].
class const ListDetail({
  super.key,
  required final Widget Function(BuildContext context, bool beside) list,

  /// The open record, or null while none is. Key it by its record when its
  /// state is that record's.
  required final Widget? detail,

  /// The list's width beside the detail.
  final double listWidth = 300,

  /// The narrowest the detail gets beside the list before it covers it.
  final double minDetailWidth = 560,
}) extends StatefulWidget {
  @override
  State<ListDetail> createState() => _ListDetailState();
}

class _ListDetailState extends State<ListDetail> {
  final _list = FocusNode(
    debugLabel: 'ListDetail list',
    canRequestFocus: false,
    skipTraversal: true,
  );

  /// What held the focus in the list last.
  FocusNode? _held;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_onFocusChanged);
  }

  /// Hears of every move, where the list's own node only hears of the focus
  /// coming and going: from the search box to a row, it stays in the list.
  void _onFocusChanged() {
    if (_list.hasFocus) _held = FocusManager.instance.primaryFocus;
  }

  @override
  void didUpdateWidget(ListDetail old) {
    super.didUpdateWidget(old);
    if (old.detail == null || widget.detail != null) return;
    focusOnReturn(context, () {
      if (_held case final held? when held.context?.mounted ?? false) {
        held.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_onFocusChanged);
    _list.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      final detail = widget.detail;
      final fits = width >= widget.listWidth + widget.minDetailWidth;
      final beside = detail != null && fits;
      final start = beside ? widget.listWidth : 0.0;
      return Stack(
        fit: StackFit.expand,
        children: [
          PositionedDirectional(
            start: 0,
            top: 0,
            bottom: 0,
            width: beside ? widget.listWidth : width,
            child: Visibility(
              visible: detail == null || fits,
              maintainState: true,
              child: Focus(
                focusNode: _list,
                includeSemantics: false,
                child: Builder(
                  builder: (context) => widget.list(context, beside),
                ),
              ),
            ),
          ),
          if (detail != null)
            PositionedDirectional(
              start: start,
              end: 0,
              top: 0,
              bottom: 0,
              child: DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  border: beside
                      ? BorderDirectional(
                          start: BorderSide(color: context.colors.border),
                        )
                      : null,
                ),
                child: detail,
              ),
            ),
        ],
      );
    },
  );
}
