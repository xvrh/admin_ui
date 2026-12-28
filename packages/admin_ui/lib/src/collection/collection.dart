import 'package:material_ui/material_ui.dart';

import '../common/ui/error_state.dart';
import '../common/ui/error_text.dart';
import '../common/ui/menu.dart';
import '../l10n/admin_ui_localizations.dart';
import '../theme/breakpoints.dart';
import '../theme/spacing.dart';
import '../theme/table_metrics.dart';
import 'collection_controller.dart';
import 'collection_position.dart';
import 'ui/collection_cards.dart';
import 'ui/collection_table.dart';
import 'ui/pager.dart';

/// How a [Collection] lays its rows out. The controller is layout-agnostic, so
/// the Screen flips this freely (typically from a sibling toolbar toggle).
enum CollectionViewMode { table, cards }

/// The connected collection: binds a [CollectionController] to the pure
/// [CollectionTable] or [CollectionCards] (per [viewMode]) plus a [Pager],
/// threading loading / error / empty and selection. The [controller] is
/// supplied by the Screen, which also owns any sibling toolbar (search,
/// filters, view switch) bound to the same controller.
///
/// Rows are identified by the controller's [CollectionController.rowKey].
/// While the query is filtered, an empty result offers "Clear filters",
/// which clears the search, the filters and the advanced query. A failed
/// load shows an [ErrorState] with the error put in words by
/// [ErrorTextScope.describe] and a Retry. The pager hides while there is
/// nothing to page through, and while a failed load shows its error: the
/// rows it would count are the ones from before the failure.
///
/// A list that gives its place to the page of a row it opened comes back
/// where it stood, with the focus on that row: the view says where it stood
/// as it goes, and the controller, which outlives it, keeps that as its
/// [CollectionController.position] for the next one to start from. A new
/// page, sort, search or filter starts the rows at the top; a refresh or
/// a realtime update keeps their place.
///
/// A table has no room on a phone. With [compactViewMode] the collection
/// lays its rows out that way, as cards for one, while its window is
/// compact, and as [viewMode] says in a wider one:
///
/// ```dart
/// Collection<Order>(
///   controller: orders,
///   columns: columns,
///   compactViewMode: CollectionViewMode.cards,
///   cardBuilder: (context, order) => OrderCard(order),
/// )
/// ```
class Collection<T> extends StatelessWidget {
  final CollectionController<T> controller;
  final List<TableColumn<T>> columns;

  /// Opens a row: a table row or, in [CollectionViewMode.cards], its card
  /// ([CollectionCards.onCardTap]). The controller's items are rows in
  /// either view.
  final void Function(T row)? onRowTap;

  /// Whether [onRowTap] opens [row], in either view; null opens every row.
  /// See [CollectionTable.canOpen] and [CollectionCards.canOpen].
  final bool Function(T row)? canOpen;

  /// The address of the page [onRowTap] opens for a row, which makes the row
  /// a link in a browser, in either view; see [CollectionTable.rowUri].
  final Uri? Function(T row)? rowUri;

  /// How a pointer starts an inline edit in [CollectionViewMode.table]; see
  /// [CollectionTable.editTrigger].
  final TableEditTrigger editTrigger;

  /// Routes selection through the controller — a leading checkbox column in
  /// [CollectionViewMode.table], a corner checkbox on cards. Shift ticks a
  /// run of rows and Ctrl+A or ⌘A the page's; Escape clears the selection, on
  /// every page. See [CollectionTable].
  final bool selectable;

  /// The row whose record is open beside the collection, by its row key, or
  /// null for none (table view only); see [CollectionTable.openRow].
  final Object? openRow;

  final List<int> pageSizes;

  /// Shows the footer's page-size select. Off by default — most lists
  /// don't need it; opt a specific entity back in when there's a reason.
  final bool showPageSize;

  /// Which layout to render. [cardBuilder] is required for
  /// [CollectionViewMode.cards].
  final CollectionViewMode viewMode;

  /// The layout that takes [viewMode]'s place while the window is compact
  /// ([AdminBreakpoint.of]: narrower than the theme's
  /// `context.breakpoints.medium`, a phone); null keeps [viewMode] at every
  /// width. The selection, the page and the query are the controller's, so
  /// they carry from one layout to the other as the window is resized.
  ///
  /// It follows the window, as the shell's sidebar and a dialog's full
  /// screen do, not the collection's own width: a table beside an open pane
  /// stays a table. For a rule of your own, leave it null and pass
  /// [viewMode] what the rule says ([AdminBreakpoint.forWidth] classifies a
  /// `LayoutBuilder`'s width).
  final CollectionViewMode? compactViewMode;

  /// Builds one card's content in [CollectionViewMode.cards]; see
  /// [CollectionCards.cardBuilder].
  final Widget Function(BuildContext context, T row)? cardBuilder;

  /// Smallest a card may get before the grid drops a column, in
  /// [CollectionViewMode.cards]; see [CollectionCards.minTileWidth].
  final double minTileWidth;

  /// Every card's height in [CollectionViewMode.cards], or null to size each
  /// row of cards to its tallest; see [CollectionCards.tileHeight].
  final double? tileHeight;

  /// The space between cards in [CollectionViewMode.cards]; see
  /// [CollectionCards.spacing].
  final double tileSpacing;

  /// The space around the grid of cards in [CollectionViewMode.cards]; see
  /// [CollectionCards.padding].
  final EdgeInsetsGeometry gridPadding;

  /// Body shown when an unfiltered load returns no rows.
  final Widget? empty;

  /// Builds the error body from the thrown error and a retry callback.
  final Widget Function(Object error, VoidCallback retry)? errorBuilder;

  /// Hides the column with this key from a header menu entry (table view only).
  /// The Screen applies it to its `ColumnLayout`.
  final void Function(String key)? onHideColumn;

  /// Pins or unpins a column from its header menu (table view only); see
  /// [CollectionTable.onPinColumn]. The Screen applies it to its
  /// `ColumnLayout`.
  final void Function(String key, bool pinned)? onPinColumn;

  /// Opens the Screen's column chooser from a header menu's "Manage
  /// columns…" (table view only); see [CollectionTable.onManageColumns].
  final VoidCallback? onManageColumns;

  /// How tightly the table packs its rows.
  final TableDensity density;

  /// Overrides the theme's table row height at [density]; see
  /// [CollectionTable.rowHeight].
  final double? rowHeight;

  /// Overrides the theme's table header height; see
  /// [CollectionTable.headerHeight].
  final double? headerHeight;

  /// Paints every other table row with the stripe fill.
  final bool striped;

  /// Whether a table back from a row's page rings the row it opened,
  /// however it was opened; see [CollectionTable.ringOnReturn].
  final bool ringOnReturn;

  /// Explicit column widths, keyed by [TableColumn.key] — typically a
  /// `ColumnLayout`'s; see [CollectionTable.columnWidths].
  final Map<String, double>? columnWidths;

  /// Enables column resizing; see [CollectionTable.onColumnResize].
  final void Function(String key, double width)? onColumnResize;

  /// Fires once a resize ends, to persist the width; see
  /// [CollectionTable.onColumnResizeEnd].
  final void Function(String key, double width)? onColumnResizeEnd;

  /// Builds a table row's context menu, opened by a right-click or a long
  /// press on the row and by Shift+F10 on its focused cell (table view
  /// only); see [CollectionTable.rowMenu].
  final List<MenuEntry> Function(T row)? rowMenu;

  /// The key of the pager's previous-page arrow, to find it by in a test.
  final Key? previousPageKey;

  /// The key of the pager's next-page arrow, to find it by in a test.
  final Key? nextPageKey;

  /// Whether the collection is as tall as its rows and its pager, up to the
  /// height it is given, rather than filling that height: for a list in a
  /// page that scrolls, which gives it none. The table keeps its header, and
  /// the pager follows the last row. See [CollectionTable.shrinkWrap] and
  /// [CollectionCards.shrinkWrap].
  final bool shrinkWrap;

  const Collection({
    super.key,
    required this.controller,
    required this.columns,
    this.onRowTap,
    this.canOpen,
    this.rowUri,
    this.editTrigger = TableEditTrigger.auto,
    this.selectable = false,
    this.openRow,
    this.pageSizes = const [10, 25, 50],
    this.showPageSize = false,
    this.viewMode = CollectionViewMode.table,
    this.compactViewMode,
    this.cardBuilder,
    this.minTileWidth = 240,
    this.tileHeight,
    this.tileSpacing = AdminSpacing.xl,
    this.gridPadding = const EdgeInsets.all(AdminSpacing.xl),
    this.empty,
    this.errorBuilder,
    this.onHideColumn,
    this.onPinColumn,
    this.onManageColumns,
    this.density = TableDensity.standard,
    this.rowHeight,
    this.headerHeight,
    this.striped = false,
    this.ringOnReturn = true,
    this.columnWidths,
    this.onColumnResize,
    this.onColumnResizeEnd,
    this.rowMenu,
    this.previousPageKey,
    this.nextPageKey,
    this.shrinkWrap = false,
  }) : assert(
         (viewMode != CollectionViewMode.cards &&
                 compactViewMode != CollectionViewMode.cards) ||
             cardBuilder != null,
         'CollectionViewMode.cards requires a cardBuilder',
       );

  /// The layout shown in [context]'s window: [compactViewMode] in a compact
  /// one, where it is given, and [viewMode] otherwise. Only a collection
  /// with a [compactViewMode] follows the window's size.
  CollectionViewMode _viewModeIn(BuildContext context) =>
      switch (compactViewMode) {
        final compact? when AdminBreakpoint.of(context).isCompact => compact,
        _ => viewMode,
      };

  void _keep(CollectionPosition position) => controller.position = position;

  @override
  Widget build(BuildContext context) {
    final viewMode = _viewModeIn(context);
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final c = controller;
        final q = c.query;
        // Which rows are asked for: a new page, sort, search or filter
        // starts at the top, where a refresh keeps the place.
        final asked = (
          q.pageIndex,
          q.pageSize,
          q.sortKey,
          q.ascending,
          q.search,
          q.filters,
          q.advanced,
        );
        final error = c.error;
        final errorBody = error == null
            ? null
            : (errorBuilder?.call(error, c.refresh) ??
                  ErrorState(
                    title: context.adminL10n.couldNotLoad,
                    message: ErrorTextScope.describe(context, error),
                    onRetry: c.refresh,
                  ));
        final filtered = c.isFiltered;
        final onClearFilters = filtered ? c.clearSearchAndFilters : null;
        final view = switch (viewMode) {
          CollectionViewMode.table => CollectionTable<T>(
            rows: c.items,
            columns: columns,
            rowKey: c.rowKey,
            sort: q.sortKey == null
                ? null
                : TableSort(q.sortKey!, ascending: q.ascending),
            onSort: c.sortBy,
            onClearSort: c.clearSort,
            onRowTap: onRowTap,
            canOpen: canOpen,
            rowUri: rowUri,
            editTrigger: editTrigger,
            selected: selectable ? c.selected : null,
            onSelectionChanged: selectable ? c.setSelected : null,
            openRow: openRow,
            onHideColumn: onHideColumn,
            onPinColumn: onPinColumn,
            onManageColumns: onManageColumns,
            density: density,
            rowHeight: rowHeight,
            headerHeight: headerHeight,
            striped: striped,
            columnWidths: columnWidths,
            onColumnResize: onColumnResize,
            onColumnResizeEnd: onColumnResizeEnd,
            rowMenu: rowMenu,
            loading: c.loading,
            empty: empty,
            filtered: filtered,
            onClearFilters: onClearFilters,
            error: errorBody,
            initialPosition: c.position,
            onLeave: _keep,
            ringOnReturn: ringOnReturn,
            scrollToTopOn: asked,
            shrinkWrap: shrinkWrap,
          ),
          CollectionViewMode.cards => CollectionCards<T>(
            rows: c.items,
            cardBuilder: cardBuilder!,
            rowKey: c.rowKey,
            onCardTap: onRowTap,
            canOpen: canOpen,
            cardUri: rowUri,
            selected: selectable ? c.selected : null,
            onSelectionChanged: selectable ? c.setSelected : null,
            loading: c.loading,
            empty: empty,
            filtered: filtered,
            onClearFilters: onClearFilters,
            error: errorBody,
            minTileWidth: minTileWidth,
            tileHeight: tileHeight,
            spacing: tileSpacing,
            padding: gridPadding,
            initialPosition: c.position,
            onLeave: _keep,
            scrollToTopOn: asked,
            shrinkWrap: shrinkWrap,
          ),
        };
        // Shrink-wrapped and given a height, the rows scroll past it.
        Widget column({required bool bounded}) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: shrinkWrap ? MainAxisSize.min : MainAxisSize.max,
          children: [
            if (!shrinkWrap)
              Expanded(child: view)
            else if (bounded)
              Flexible(child: view)
            else
              view,
            if (c.total > 0 && error == null)
              Pager(
                from: c.from,
                to: c.to,
                total: c.totalKnown ? c.total : null,
                hasPrev: c.hasPrev,
                hasNext: c.hasNext,
                onPrev: c.prevPage,
                onNext: c.nextPage,
                page: c.pageIndex + 1,
                pageCount: c.pageCount,
                onPage: (page) => c.goToPage(page - 1),
                pageSize: c.pageSize,
                pageSizes: pageSizes,
                onPageSize: showPageSize ? c.setPageSize : null,
                previousKey: previousPageKey,
                nextKey: nextPageKey,
              ),
          ],
        );
        if (!shrinkWrap) return column(bounded: true);
        return LayoutBuilder(
          builder: (context, constraints) =>
              column(bounded: constraints.hasBoundedHeight),
        );
      },
    );
  }
}
