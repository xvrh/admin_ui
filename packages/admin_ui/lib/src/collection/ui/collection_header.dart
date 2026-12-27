import 'package:flutter/widgets.dart';

import '../collection_controller.dart';
import 'bulk_action_bar.dart';
import 'collection_toolbar.dart';

/// The collection header that shows [toolbar] normally and swaps it for a
/// [BulkActionBar] the moment the [controller] has a selection — the drift-prone
/// `selection.isEmpty ? toolbar : bulkBar` glue every list otherwise re-rolls.
///
/// The toolbar stays laid out under the bar (hidden, out of the focus order
/// and the semantics tree), so it keeps its state and its height, which the
/// bar fills: the rows below stay where they are, and a second click on a
/// row's box unticks that row. A one-line toolbar is as tall as the bar is by
/// itself ([CollectionToolbar.heightOf]); where the toolbar wraps onto more
/// lines the bar is as tall as they are, its controls on the middle.
///
/// Deliberately thin: it owns no state and assumes nothing about the toolbar's
/// contents or the [bulkActions] — those stay the Screen's to define, and every
/// primitive ([CollectionToolbar], [BulkActionBar]) is still usable directly
/// without this. It's a convenience over composition, never a gate.
class const CollectionHeader<T>({
  super.key,
  required final CollectionController<T> controller,

  /// The no-selection header — typically a `CollectionToolbar`.
  required final Widget toolbar,

  /// Actions offered while rows are selected.
  final List<BulkAction> bulkActions = const [],

  /// Overrides the bulk bar's "{count} selected" label; see
  /// [BulkActionBar.selectedLabel].
  final String Function(int count)? selectedLabel,

  /// Overrides the bulk bar's "All {total} selected" label; see
  /// [BulkActionBar.allSelectedLabel].
  final String Function(int total)? allSelectedLabel,

  /// Selects every row matching the query, across pages. When set, the bar
  /// offers "Select all {total}" once the whole page is selected, and says
  /// so when all of them are.
  final VoidCallback? onSelectAllMatching,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(
        minHeight: CollectionToolbar.heightOf(context),
      ),
      child: ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final selected = controller.selected;
          final total = controller.total;
          final everything = total > 0 && selected.length >= total;
          final selectAll = onSelectAllMatching;
          return Stack(
            children: [
              Visibility(
                visible: selected.isEmpty,
                maintainState: true,
                maintainAnimation: true,
                maintainSize: true,
                child: toolbar,
              ),
              if (selected.isNotEmpty)
                Positioned.fill(
                  child: BulkActionBar(
                    count: selected.length,
                    onClear: controller.clearSelection,
                    selectedLabel: selectedLabel,
                    allSelectedLabel: allSelectedLabel,
                    actions: bulkActions,
                    matchingTotal: selectAll == null ? null : total,
                    allMatchingSelected: selectAll != null && everything,
                    onSelectAllMatching:
                        selectAll != null &&
                            controller.allOnPageSelected &&
                            !everything
                        ? selectAll
                        : null,
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
