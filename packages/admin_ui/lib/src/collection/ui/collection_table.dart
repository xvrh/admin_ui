/// @docImport 'list_detail.dart';
library;

import 'dart:math' as math;

import 'package:collection/collection.dart' show lowerBound;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:two_dimensional_scrollables/two_dimensional_scrollables.dart';

import '../../common/browser_link.dart';
import '../../common/browser_menu.dart';
import '../../common/pointer.dart';
import '../../common/text_metrics.dart';
import '../../common/ui/browser_link.dart';
import '../../common/ui/checkbox.dart';
import '../../common/ui/copy_button.dart';
import '../../common/ui/delayed_loading.dart';
import '../../common/ui/empty_state.dart';
import '../../common/ui/focus_ring.dart';
import '../../common/ui/icon_action.dart';
import '../../common/ui/keyboard_focus.dart';
import '../../common/ui/menu.dart';
import '../../common/ui/menu_press.dart';
import '../../common/ui/popover.dart';
import '../../common/ui/press_focus.dart';
import '../../common/ui/selected_text.dart';
import '../../common/ui/skeleton.dart';
import '../../common/ui/tappable.dart';
import '../../common/ui/text_selection_area.dart';
import '../../common/ui/tip.dart';
import '../../l10n/admin_ui_localizations.dart';
import '../../l10n/sections/collection_messages.dart';
import '../../theme/palette.dart';
import '../../theme/spacing.dart';
import '../../theme/table_metrics.dart';
import '../../theme/tokens.dart';
import '../collection_position.dart';
import '../filter.dart';
import 'return_focus.dart';
import 'row_ticks.dart';
import 'start_scroll_controller.dart';
import 'table_edit_session.dart';
import 'view_support.dart';

part 'collection_table_sliver.dart';

/// A column in a [CollectionTable].
///
/// Two kinds, distinguished by [sortKey]: an *accessor* column has a sort key
/// (it maps to a data field, so it can be sorted), a *display* column does not
/// (actions, derived widgets). The view derives sortability from this rather
/// than a separate flag.
///
/// Width is either [fixed] pixels or a [flex] share of the space left after the
/// fixed columns. Flex columns expand to fill the viewport. One whose share
/// would fall under its [minWidth] keeps that minimum, and the other flex
/// columns share what is left; only when the minimums outgrow the viewport
/// does the table scroll horizontally.
///
/// [pinned] columns freeze during horizontal scroll and must be the leading
/// columns of the list. Where together they would take more than half the
/// table's width, they scroll with the rest.
///
/// A cell comes from exactly one of [cell] and [cellBuilder].
class TableColumn<T> {
  /// Stable identifier, independent of the (localizable) [label] — the key a
  /// `ColumnLayout` and the column chooser persist. Defaults to [label].
  final String? id;
  final String label;

  /// Builds a row's cell from the row alone: the shorthand for a cell that
  /// needs nothing from its context, such as `Text(row.name)`.
  final Widget Function(T row)? cell;

  /// Builds a row's cell with the cell's context, for one that reads the
  /// theme or a scope: `context.colors`, `context.adminL10n`.
  final Widget Function(BuildContext context, T row)? cellBuilder;

  final double? fixed;
  final int flex;
  final double minWidth;

  /// Where the cells and the header sit in the column. Directional by
  /// default, so a right-to-left table puts them on the right; [numeric]
  /// overrides it. The header takes only its horizontal part, and keeps its
  /// label on its middle. In a table whose rows fit their content
  /// ([CollectionTable.rowsFitContent]), its vertical part sets the cell
  /// between the row's paddings: centred by default, or at the top for a
  /// column read from there, as a time beside a note of several lines.
  final AlignmentGeometry align;
  final FieldId? sortKey;
  final bool pinned;

  /// A column of numbers: its header and cells align to the end — the right
  /// in a left-to-right table, the left in a right-to-left one — and the
  /// default cell style sets tabular figures so decimals line up.
  final bool numeric;

  /// Whether the user can resize this column — drag its trailing edge, or
  /// Alt+←/→ on its header, the arrow past that edge widening it. A
  /// double-click on the edge, or "Reset width" in the header menu, returns it
  /// to its declared width: the table doesn't fit a column to its content, as
  /// cells are arbitrary widgets and only the rows on screen are built. Only
  /// honoured when the table has an [CollectionTable.onColumnResize] callback.
  final bool resizable;

  /// Whether the header menu may offer "Hide column" for this column. Off for an
  /// anchor/identity column that should always stay visible. Only relevant when
  /// the table has an [CollectionTable.onHideColumn] callback.
  final bool hideable;

  /// Opts this column into inline editing. Enter or F2 on the focused cell,
  /// or a double tap as [CollectionTable.editTrigger] allows, swaps the cell
  /// for `editBuilder(row, session)`. The editor keeps a draft and saves it
  /// through [EditSession.onCommit]: Enter, Tab and a tap outside commit,
  /// Escape cancels. [TableTextEditor] is the stock text and number editor,
  /// which can refuse a draft and say why.
  /// Display columns can edit too — sortability is independent.
  final Widget Function(T row, EditSession session)? editBuilder;

  const TableColumn({
    this.id,
    required this.label,
    this.cell,
    this.cellBuilder,
    this.fixed,
    this.flex = 1,
    this.minWidth = 80,
    this.align = AlignmentDirectional.centerStart,
    this.sortKey,
    this.pinned = false,
    this.numeric = false,
    this.resizable = true,
    this.hideable = true,
    this.editBuilder,
  }) : assert(
         (cell == null) != (cellBuilder == null),
         'Pass exactly one of cell or cellBuilder',
       );

  /// The persisted key — explicit [id] or the [label] as a fallback.
  String get key => id ?? label;

  /// The cell for [row], from [cellBuilder] or [cell]; [context] is the
  /// cell's.
  Widget buildCell(BuildContext context, T row) =>
      cellBuilder?.call(context, row) ?? cell!(row);

  /// This column, [pinned] or not — how a `ColumnLayout` applies the pins
  /// the user chose.
  TableColumn<T> withPinned(bool pinned) => pinned == this.pinned
      ? this
      : TableColumn<T>(
          id: id,
          label: label,
          cell: cell,
          cellBuilder: cellBuilder,
          fixed: fixed,
          flex: flex,
          minWidth: minWidth,
          align: align,
          sortKey: sortKey,
          pinned: pinned,
          numeric: numeric,
          resizable: resizable,
          hideable: hideable,
          editBuilder: editBuilder,
        );

  bool get sortable => sortKey != null;
  bool get editable => editBuilder != null;

  /// [align], or the end for a [numeric] column.
  AlignmentGeometry get _alignment =>
      numeric ? AlignmentDirectional.centerEnd : align;
}

/// How a pointer opens a [CollectionTable]'s inline editor
/// ([TableColumn.editBuilder]). Enter and F2 on the focused cell edit it
/// whatever the trigger.
///
/// A double tap rather than an edit affordance: a pencil shown on hover
/// reaches no touch screen and takes room from the value it sits beside,
/// while a double tap is how a spreadsheet opens a cell, by mouse or touch.
enum TableEditTrigger {
  /// A double tap edits while the table opens no rows
  /// ([CollectionTable.onRowTap] null). With a row tap only the keyboard
  /// edits, so a tap opens its row at once.
  auto,

  /// A double tap on an editable cell edits it, row tap or not. With
  /// [CollectionTable.onRowTap] set, a single tap on an editable cell waits
  /// out the double-tap window (`kDoubleTapTimeout`) before opening its row;
  /// a tap on any other cell opens it at once.
  doubleTap,
}

/// How a [CollectionTable] draws the row that heads a group of its rows
/// ([CollectionTable.groupOf]).
enum TableGroupStyle {
  /// The group's label in small semibold text on a muted band across the
  /// table: a heading, such as a day's over that day's entries.
  band,

  /// The group's label in small muted text, then a rule to the end of the
  /// row: a separator between two sets of rows.
  rule,
}

/// Content a [CollectionTable] shows under one of its rows, across the
/// table: see [CollectionTable.rowDetail].
@immutable
class const TableRowDetail({
  /// Builds the content, given where the table's columns lie to line it up
  /// with them ([TableColumnGeometry.span]).
  required final Widget Function(
    BuildContext context,
    TableColumnGeometry columns,
  )
  builder,

  /// The detail's background; null takes its row's.
  final Color? fill,

  /// Whether the row's accent edge ([CollectionTable.rowAccent]) runs on
  /// down the detail.
  final bool accent = true,
});

/// Where a [CollectionTable]'s columns lie across a row, for content laid
/// out under them: a row's detail ([CollectionTable.rowDetail]).
///
/// A column is named by its [TableColumn.key]. Its start is measured from
/// the detail's leading edge, the left, or the right in a right-to-left
/// table, once fixed widths, flex shares and minimums are resolved. That
/// edge is the first column's start: a table's selection column, which it
/// pins, keeps a cell of its own beside the detail. The accent edge takes
/// no room: it is drawn over the row's first pixels.
@immutable
class TableColumnGeometry {
  final Map<String, ({double start, double width})> _columns;

  /// The width of the detail: of every column together.
  final double width;

  /// The room a cell leaves between its column's edges and its content, the
  /// theme's `cellPaddingX`.
  final double cellPadding;

  /// The [columns]' start and width, by key.
  const TableColumnGeometry(
    Map<String, ({double start, double width})> columns, {
    required this.width,
    this.cellPadding = 0,
  }) : _columns = columns;

  /// The keys of the columns, in their order across the row.
  Iterable<String> get keys => _columns.keys;

  ({double start, double width}) _of(String key) =>
      _columns[key] ??
      (throw ArgumentError.value(key, 'key', 'No column has this key'));

  /// Where column [key] starts.
  double startOf(String key) => _of(key).start;

  /// How wide column [key] is.
  double widthOf(String key) => _of(key).width;

  /// Where column [key] ends.
  double endOf(String key) => startOf(key) + widthOf(key);

  /// [child] under the columns from [first] through [last], or [first]
  /// alone: set at [first]'s start and as wide as those columns together,
  /// inset by [cellPadding] on each side, as a cell's content is, unless
  /// [padded] is false. It is as tall as [child], and takes the width it is
  /// given, so a [Column] can stack spans and a [Stack] can set them side by
  /// side.
  Widget span(
    String first, {
    String? last,
    bool padded = true,
    required Widget child,
  }) {
    final start = startOf(first);
    final end = endOf(last ?? first);
    final inset = padded ? cellPadding : 0.0;
    return Align(
      alignment: AlignmentDirectional.topStart,
      heightFactor: 1,
      child: Padding(
        padding: EdgeInsetsDirectional.only(start: start + inset),
        child: SizedBox(
          width: math.max(0, end - start - 2 * inset),
          child: child,
        ),
      ),
    );
  }
}

/// The active sort: which column [key] and direction. The view is controlled —
/// it renders this and reports changes through [CollectionTable.onSort]; it never
/// reorders [CollectionTable.rows] itself.
class const TableSort(final FieldId key, {final bool ascending = true});

/// A presentational, virtualized data table built on `TableView`
/// (two_dimensional_scrollables): pinned header, optional pinned leading
/// columns, fixed + flex column widths, sortable headers, row hover and tap,
/// optional striping and row selection.
///
/// Pure View: plain [rows] in, intent out via callbacks. No fetching, no global
/// reads. Rows are one fixed height — the theme's `context.tableMetrics` at
/// [density], or [rowHeight], taller by as much as a line of text grows at a
/// large text size — so cells truncate rather than wrap. A [shrinkWrap]
/// table can instead make each row as tall as its tallest cell
/// ([rowsFitContent]). For a long list in a page that scrolls, a
/// [SliverCollectionTable] is this table as a sliver of the page, building
/// only the rows in view.
///
/// **Groups.** With [groupOf], a row heads each run of rows that share a
/// group, drawn as [groupStyle] says: a band with the group's label, or the
/// label and a rule. It is no data row: it takes no selection, tap, hover or
/// menu, and the keyboard steps over it.
///
/// **Rows of their own.** [rowAccent] draws a strip of colour on a row's
/// leading edge, [rowFill] gives it a background, and [rowDetail] opens
/// content under it, across the table, lined up with the columns.
///
/// Selection is controlled: pass [selected] + [onSelectionChanged] to turn on a
/// leading checkbox column with select-all-on-page. Rows are told apart by
/// [rowKey], so a refetch that returns fresh objects keeps its checks.
///
/// Shift and a click on a box ticks every row from the last one ticked to
/// that one, those out of sight included, or clears them when a box was
/// cleared last. Shift and a click on another box ends the run there instead,
/// and the rows it leaves go back to what they were. [onSelectionChanged] is
/// called once for all of them.
///
/// **States.** [error] takes precedence, then [loading], then [empty]. Loading
/// shows after 150ms: skeleton rows on a first load, and otherwise a top bar
/// over the current rows, dimmed and inert — taps, Enter, Space and F2 leave
/// them be, while the arrows still move. Empty and error bodies sit under
/// the real header, which keeps scrolling with its pinned columns. A
/// [filtered] table with no rows says so and offers [onClearFilters].
///
/// **Keyboard**, as a WAI-ARIA grid: the table is one Tab stop holding a
/// focused cell, header row included. Arrows move between cells, Home/End to
/// the ends of the row (with Ctrl, of the grid), PageUp/PageDown by a screen
/// of rows. On a row, Enter opens it ([onRowTap]) — or edits an editable cell,
/// or enters a cell holding a control, which keeps its own keys until Escape
/// or F2 leaves it — Space toggles its selection and F2 edits. On a header,
/// Enter or Space sorts, Alt+↓ or Shift+F10 opens the column menu and
/// Alt+←/→ resizes by 16px (8 with Shift). A click puts the keyboard on its
/// cell, and so does a drag that selects a cell's text.
///
/// Where rows are ticked, Shift+Space ticks them up to the focused one as
/// Shift and a click does, Shift+↑/↓ ticks the next row with this one, and
/// Ctrl+A or ⌘A every row of the page. Escape clears the selection, those of
/// other pages too, and with nothing ticked it is left to the dialog or the
/// panel around the table. While some text of the page is selected, Shift with
/// an arrow, Home or End selects more of it instead.
///
/// **Right to left**, under an RTL [Directionality], the table mirrors: the
/// first column and the pinned ones sit on the right, a column resizes from
/// its left edge, and ←/→ move to the cell drawn on that side — so → goes
/// back a column, and Alt+← widens one. Home and End stay the first and the
/// last column.
///
/// **Row menu.** With [rowMenu], a right-click anywhere on a row opens its
/// menu at the pointer, as a long press does under a finger, and Shift+F10
/// or the context-menu key opens it under the focused cell, on its first
/// item. On a Mac, Control and a click is a right-click too. The row is tinted
/// as a selected one while its menu is open, and Escape or a choice hands
/// focus back to the table. On the web it opens in place of the browser's own
/// menu, which still opens on the header and on a row with no menu.
///
/// A text field in a cell keeps its own menu, and so does text with a selection
/// area of its own, such as a `LogView`'s: the browser's, on the web. In a
/// field that is being typed in, that one has Paste over the line of text, and
/// is the page's in the room around it, as in any other field. A field that is
/// not being typed in has Flutter's Cut, Copy and Paste.
///
/// **Links.** With [rowUri], a row that opens is a link to its page, and a
/// browser does with it what it does with any: ⌘ or Ctrl and a click, a
/// middle click, or ⌘ or Ctrl and Enter open the page in another tab, Shift
/// and a click in another window, and a right-click brings the browser's menu
/// for a link. [onRowTap] is not called for these, and still opens the row on
/// a plain click. Over a [rowMenu], which takes the right-click, the menu
/// starts with "Open in new tab" and "Copy link". A checkbox, or a control in
/// a cell, keeps its own clicks.
///
/// **Coming back.** A table that gives its place to the page of a row it
/// opened, and is built again when that page is left, can stand where it
/// stood: [onLeave] says where that is as it goes, and [initialPosition]
/// starts the new one there — the opened row at the height it was, so rows
/// that came or went above it do not move it, and the focused cell on it,
/// ringed to say where the user came from ([ringOnReturn]).
///
/// Assistive technology reads it as a table — a row of column headers over
/// rows of cells — whose one focus target is the focused cell, so a move of
/// it is announced.
class CollectionTable<T> extends StatefulWidget {
  final List<T> rows;
  final List<TableColumn<T>> columns;
  final TableSort? sort;
  final void Function(FieldId key, bool ascending)? onSort;

  /// Opens a row. The tap is named for what the view draws: a table's
  /// `onRowTap`, a card view's or a board's `onCardTap`.
  final void Function(T row)? onRowTap;

  /// The address of the page [onRowTap] opens for a row, such as
  /// `/orders/42`, which makes the row a link in a browser; see
  /// [CollectionTable]. Null, or null for a row, is no link.
  final Uri? Function(T row)? rowUri;

  /// Whether [onRowTap] opens [row]; null opens every row. A row that does
  /// not open shows no hand and announces no open action, and Enter on it
  /// only edits a cell or enters its control. Its cells edit on a double tap
  /// as those of a table with no [onRowTap] do.
  final bool Function(T row)? canOpen;

  /// How a pointer starts an inline edit; see [TableEditTrigger]. With
  /// [onRowTap] set, [TableEditTrigger.doubleTap] lets a double tap edit a
  /// cell that a single tap still opens the row from.
  final TableEditTrigger editTrigger;

  final Set<T>? selected;
  final ValueChanged<Set<T>>? onSelectionChanged;

  /// The row whose record is open beside the table, by its [rowKey], or null
  /// for none: the one the detail of a [ListDetail] shows. It is filled as a
  /// selected row is, and announced as selected, whether or not the table
  /// has checkboxes.
  final Object? openRow;

  /// Explicit per-column pixel widths, keyed by [TableColumn.key]. A key present
  /// here overrides the column's [TableColumn.fixed]/[TableColumn.flex] sizing;
  /// keys absent fall back to declared sizing. Pair with [onColumnResize] to let
  /// the user drag column edges; the view reports each new width through it.
  final Map<String, double>? columnWidths;

  /// Fires while the user drags a resizable column's trailing edge, with the
  /// column [TableColumn.key] and its new (clamped) width. Enables resize handles.
  final void Function(String key, double width)? onColumnResize;

  /// Hides the column with this [TableColumn.key]. Enables a "Hide column" entry
  /// in each hideable column's header menu. The parent applies it (typically
  /// `ColumnLayout.withVisible(key, false)`).
  final void Function(String key)? onHideColumn;

  /// Pins (`pinned` true) or unpins the column with this [TableColumn.key].
  /// Enables a "Pin column" / "Unpin column" entry in each header menu. The
  /// parent applies it (typically `ColumnLayout.withPinned(key, pinned)`),
  /// keeping pinned columns first.
  final void Function(String key, bool pinned)? onPinColumn;

  /// Opens the parent's column chooser. Enables a "Manage columns…" entry at
  /// the end of each header menu.
  final VoidCallback? onManageColumns;

  /// Dims the rows under a top progress bar, or shows skeleton rows when
  /// there are none yet.
  final bool loading;

  /// Shown in the body (under the header) when [rows] is empty and not
  /// [loading]/[error]; defaults to "Nothing here yet".
  final Widget? empty;

  /// Shown in the body (under the header) when set, taking precedence over
  /// [loading] and [empty].
  final Widget? error;

  /// Identifies a row across rebuilds — a record id, not the row object, so a
  /// refetch that returns fresh objects keeps its selection and an open
  /// editor. Selection and inline editing compare rows by it, and are
  /// required to have it.
  ///
  /// The keyboard follows a row by it too: on a button in a cell, it stays on
  /// that record's as rows come, go and move, and goes back to the table once
  /// the record has left, so Enter never presses another record's. Without
  /// it, rows are told apart by their objects, and a refetch of fresh ones
  /// takes the keyboard from the button to its cell.
  final Object Function(T row)? rowKey;

  /// How tightly rows pack; the height comes from `context.tableMetrics`
  /// unless [rowHeight] overrides it.
  final TableDensity density;

  /// Paints every other row with `tableRowStripe`.
  final bool striped;

  /// Whether a filter or search narrows [rows]: an empty result then reads
  /// "No results" with a "Clear filters" action ([onClearFilters]) rather
  /// than [empty].
  final bool filtered;
  final VoidCallback? onClearFilters;

  /// Clears the sort. With it, clicking a sorted descending header cycles
  /// back to unsorted and the header menu offers "Clear sort".
  final VoidCallback? onClearSort;

  /// Fires once when a resize ends — a drag released, a keyboard step, a
  /// width reset — with the column key and its final width. Persist here
  /// rather than in [onColumnResize], which fires on every drag update.
  final void Function(String key, double width)? onColumnResizeEnd;

  /// Overrides the theme's row height at [density]. It is the height at the
  /// normal text size: a larger platform text size adds as much as a line of
  /// body text grows, as it does to the theme's height. Cells keep to one
  /// line and ellipsize, unless [rowsFitContent], where it is the least
  /// height of a row.
  final double? rowHeight;

  /// Overrides the theme's header height. It is the height at the normal
  /// text size, and grows with a line of the header's text as [rowHeight]
  /// grows with the body's.
  final double? headerHeight;

  /// Builds the context menu of [row]: what a right-click or a long press
  /// on the row, and Shift+F10 or the context-menu key on its focused cell,
  /// open. It is asked each time the menu opens and while it is open, so
  /// the entries can follow the record. A row it gives no entry opens no
  /// menu, and neither does a row dimmed under a reload.
  final List<MenuEntry> Function(T row)? rowMenu;

  /// Where the table starts, once it has rows: the row
  /// [CollectionPosition.opened] at [CollectionPosition.openedTop], and
  /// focused unless another control holds the focus, or else scrolled to
  /// [CollectionPosition.offset]. Read once, as the table is first built;
  /// rows that land later are scrolled to as they land.
  final CollectionPosition? initialPosition;

  /// Called as the table leaves the screen, with where it stands — for the
  /// table built in its place to start there through [initialPosition].
  final ValueChanged<CollectionPosition>? onLeave;

  /// Whether the cell [initialPosition] puts the focus back on, or the one
  /// of the [openRow] just closed, shows its ring, however the row was
  /// opened: the mark of where the user came from, until their next click.
  /// With false it shows only when the keyboard opened the row, as a browser
  /// shows focus.
  final bool ringOnReturn;

  /// What names the rows asked for — a page, a sort, a search, filters.
  /// When it changes, by `==`, the rows scroll back to the top: the place
  /// in other rows means nothing. Leave out what changes rows in place,
  /// as a refresh does, which keeps the place.
  final Object? scrollToTopOn;

  /// Whether the table is as tall as its header and rows, up to the height
  /// it is given, rather than filling that height. A table in a page that
  /// scrolls, which gives it no height, then takes its rows' and scrolls
  /// with the page; given less, it scrolls its rows under the header.
  ///
  /// An empty or failed table is its header over the empty or error body,
  /// at that body's height, and a first load shows three skeleton rows.
  /// Every row is built, as the page shows them all: for a long list in a
  /// page that scrolls, a [SliverCollectionTable] builds only the rows in
  /// view, and a table given a height of its own leaves this false.
  final bool shrinkWrap;

  /// Whether each row is as tall as its tallest cell, rather than one height
  /// for all: for cells of several lines, such as a name over a muted line,
  /// pills that wrap, or a note. Only a [shrinkWrap] table, which builds
  /// every row, can: a table that builds its rows as they scroll into view
  /// needs their heights before it builds them. A [SliverCollectionTable]
  /// measures its rows as they come into view instead.
  ///
  /// A row is never shorter than the standard one ([density], or
  /// [rowHeight]); a taller row is its tallest cell with `cellPaddingY` of
  /// the theme's `tableMetrics` above and below. Every row sets its cells as
  /// their column's [TableColumn.align] says, between those paddings:
  /// centred, as without this, unless the column is aligned to its top or
  /// its bottom, whose cells keep that padding from the row's edge. Text in
  /// a cell wraps rather than ellipsizes.
  /// A cell is laid out as in a [Column], as tall as it needs: one that
  /// fills the height it is given, as [SizedBox.expand] does, has none to
  /// fill. The header keeps its height.
  ///
  /// What it costs: every cell is built, the columns scrolled out of sight
  /// included, so a row keeps its height as the table scrolls sideways; a
  /// wide table builds more than it shows. A cell whose height changes, as
  /// one that animates its size, has the table lay its rows out again,
  /// within the frame for a change the table builds and by the next frame
  /// for one the cell makes alone. That builds no cell anew.
  final bool rowsFitContent;

  /// The group [row] belongs to, by its label, or null for none. A group's
  /// row, drawn as [groupStyle] says, heads each row whose group is not the
  /// one of the row before it. The rows stay in the order given, so list a
  /// group's rows together, and the ones with no group first: one listed
  /// after a group reads as part of it.
  ///
  /// A group's row is not a data row. Selection, [onRowTap], [rowMenu] and
  /// hover pass it by, and the keyboard steps over it. Assistive technology
  /// hears its label as a heading. It spans the table, and its label lines
  /// up with the first column after the checkboxes; where pinned columns
  /// part a row, the label stays in the part that holds that column.
  final String? Function(T row)? groupOf;

  /// How a group's row ([groupOf]) is drawn.
  final TableGroupStyle groupStyle;

  /// The colour of [row]'s accent edge, or null for none: a strip 3 pixels
  /// wide down the row's leading edge, the left, or the right in a
  /// right-to-left table. It marks a row's state at a glance, as an alert's
  /// or an unread item's.
  ///
  /// The strip is drawn over the row's first pixels, inside its first cell's
  /// padding, rather than given room of its own: the columns lie where they
  /// would without it, under their header, whichever rows have one. It
  /// stays on screen as long as the first column does.
  final Color? Function(T row)? rowAccent;

  /// [row]'s background, or null for the table's own: the surface, or the
  /// stripe of a [striped] table. A selected row shows as selected, and
  /// hover washes over any background.
  final Color? Function(T row)? rowFill;

  /// The detail open under [row], or null for none: content across the
  /// table, under the row and before the next. The app keeps which rows have
  /// theirs open, toggled by a control in the row, and rebuilds the table
  /// when that changes. Only a [shrinkWrap] table, which builds every row,
  /// or a [SliverCollectionTable] opens one, since a detail is as tall as
  /// its content.
  ///
  /// [TableRowDetail.builder] is given the columns' geometry, to line its
  /// content up with them; [TableColumnGeometry.span] sets a widget under a
  /// run of columns. The detail lies under every column, the selection
  /// column aside, so no column of a table with details is pinned: a cell
  /// cannot span pinned and scrolling columns. It scrolls sideways with the
  /// columns, and has [TableRowDetail.fill], or its row's background, and
  /// its row's accent edge unless [TableRowDetail.accent] is false. The row
  /// and its detail read as one: no rule parts them.
  ///
  /// A detail is not a data row. Its content takes its own taps; the row's
  /// tap, selection, hover and menu leave it be. The keyboard stops on it as
  /// on a row: Enter or F2 moves focus to its first control, Tab and
  /// Shift+Tab through its controls and out of the table past the last or
  /// the first, and Escape back to the table.
  ///
  /// The detail follows its row by [rowKey], which a table with details
  /// needs. What it costs: a detail is measured as the grid lays it out, and
  /// one whose content changes height has the table lay its rows out again,
  /// which builds no cell anew.
  final TableRowDetail? Function(T row)? rowDetail;

  /// Whether this is a [SliverCollectionTable]'s: a sliver of the page
  /// rather than a box.
  final bool _sliver;

  const CollectionTable({
    super.key,
    required this.rows,
    required this.columns,
    this.sort,
    this.onSort,
    this.onRowTap,
    this.rowUri,
    this.canOpen,
    this.editTrigger = TableEditTrigger.auto,
    this.selected,
    this.onSelectionChanged,
    this.openRow,
    this.columnWidths,
    this.onColumnResize,
    this.onHideColumn,
    this.onPinColumn,
    this.onManageColumns,
    this.loading = false,
    this.empty,
    this.error,
    this.rowKey,
    this.density = TableDensity.standard,
    this.striped = false,
    this.filtered = false,
    this.onClearFilters,
    this.onClearSort,
    this.onColumnResizeEnd,
    this.rowHeight,
    this.headerHeight,
    this.rowMenu,
    this.initialPosition,
    this.onLeave,
    this.ringOnReturn = true,
    this.scrollToTopOn,
    this.shrinkWrap = false,
    this.rowsFitContent = false,
    this.groupOf,
    this.groupStyle = TableGroupStyle.band,
    this.rowAccent,
    this.rowFill,
    this.rowDetail,
  }) : _sliver = false,
       assert(
         !rowsFitContent || shrinkWrap,
         'rowsFitContent needs shrinkWrap, or a SliverCollectionTable: a '
         'table that builds its rows as they scroll into view in a height of '
         'its own needs their heights before it builds them.',
       ),
       assert(
         rowDetail == null || shrinkWrap,
         'rowDetail needs shrinkWrap, or a SliverCollectionTable: a table '
         'that builds its rows as they scroll into view in a height of its '
         'own needs a detail\'s height before it builds it.',
       );

  const CollectionTable._sliver({
    super.key,
    required this.rows,
    required this.columns,
    required this.sort,
    required this.onSort,
    required this.onRowTap,
    required this.rowUri,
    required this.canOpen,
    required this.editTrigger,
    required this.selected,
    required this.onSelectionChanged,
    required this.openRow,
    required this.columnWidths,
    required this.onColumnResize,
    required this.onHideColumn,
    required this.onPinColumn,
    required this.onManageColumns,
    required this.loading,
    required this.empty,
    required this.error,
    required this.rowKey,
    required this.density,
    required this.striped,
    required this.filtered,
    required this.onClearFilters,
    required this.onClearSort,
    required this.onColumnResizeEnd,
    required this.rowHeight,
    required this.headerHeight,
    required this.rowMenu,
    required this.initialPosition,
    required this.onLeave,
    required this.ringOnReturn,
    required this.scrollToTopOn,
    required this.rowsFitContent,
    required this.groupOf,
    required this.groupStyle,
    required this.rowAccent,
    required this.rowFill,
    required this.rowDetail,
  }) : shrinkWrap = false,
       _sliver = true;

  @override
  State<CollectionTable<T>> createState() => _CollectionTableState<T>();
}

/// A [CollectionTable] that is a sliver of a page that scrolls, for a long
/// list in a [CustomScrollView] beside the page's other slivers: it builds
/// and lays out only the rows that come into view, where a shrink-wrapped
/// table builds them all.
///
/// ```dart
/// CustomScrollView(
///   slivers: [
///     const SliverToBoxAdapter(child: OrderSummary()),
///     SliverCollectionTable<Order>(
///       rows: orders,
///       columns: columns,
///       rowKey: (o) => o.id,
///       rowsFitContent: true,
///     ),
///   ],
/// )
/// ```
///
/// Its header sticks to the top of the page's viewport while its rows pass
/// under it, and leaves with the last of them. Its rows are one height, or
/// each as tall as its content with [rowsFitContent], and may be headed by
/// group rows ([groupOf]) and open a detail under them ([rowDetail]), at the
/// detail's own height.
///
/// **The page's extent.** A row's height is known once it has been laid
/// out, and kept by [rowKey] across a refresh. The rows never laid out are
/// counted at the average of the ones that were, so the page's scroll extent
/// is an estimate until every row has been seen, and a jump to any place in
/// it lays out only the rows there. The rows on screen do not move as the
/// estimate is corrected: the page's scroll offset moves with them. While
/// the page scrolls, the extent holds, so a scrollbar's thumb dragged down
/// the table keeps the rows moving at its pace, and the rows above and below
/// come back to their measured heights as the page nears either end. Once
/// the page is at rest, the thumb may move to the place the heights now
/// give, the rows do not. Rows of one height, which [rowsFitContent] leaves
/// out, need no estimate.
///
/// **A refresh.** Once the page has scrolled into the rows, the rows in
/// sight stay where they are, whatever came or went above them, known by
/// [rowKey]. A record that itself went elsewhere, as one with news in a list
/// sorted by last activity, does not take the page along. With the table's
/// top in sight, rows that come above push the others down.
///
/// Everything else is a [CollectionTable]'s: the columns and their widths,
/// sorting, selection, inline editing, the row menu, the states, and the
/// keyboard grid, whose cursor scrolls the page to a row never built.
/// Columns wider than the page scroll sideways under the pinned ones, with
/// the header, by a trackpad, the wheel with Shift, or a drag on the header
/// or a row. Assistive technology reads it as a table.
///
/// The table measures its rows for the page's width: a row's height follows
/// its width, so a page that changes width measures its rows anew.
class const SliverCollectionTable<T>({
  super.key,

  /// See [CollectionTable.rows].
  required final List<T> rows,

  /// See [CollectionTable.columns].
  required final List<TableColumn<T>> columns,

  /// See [CollectionTable.sort].
  final TableSort? sort,

  /// See [CollectionTable.onSort].
  final void Function(FieldId key, bool ascending)? onSort,

  /// See [CollectionTable.onRowTap].
  final void Function(T row)? onRowTap,

  /// See [CollectionTable.rowUri].
  final Uri? Function(T row)? rowUri,

  /// See [CollectionTable.canOpen].
  final bool Function(T row)? canOpen,

  /// See [CollectionTable.editTrigger].
  final TableEditTrigger editTrigger = TableEditTrigger.auto,

  /// See [CollectionTable.selected].
  final Set<T>? selected,

  /// See [CollectionTable.onSelectionChanged].
  final ValueChanged<Set<T>>? onSelectionChanged,

  /// See [CollectionTable.openRow].
  final Object? openRow,

  /// See [CollectionTable.columnWidths].
  final Map<String, double>? columnWidths,

  /// See [CollectionTable.onColumnResize].
  final void Function(String key, double width)? onColumnResize,

  /// See [CollectionTable.onHideColumn].
  final void Function(String key)? onHideColumn,

  /// See [CollectionTable.onPinColumn].
  final void Function(String key, bool pinned)? onPinColumn,

  /// See [CollectionTable.onManageColumns].
  final VoidCallback? onManageColumns,

  /// Dims the rows under a top progress bar on the header, or shows three
  /// skeleton rows when there are none yet. See [CollectionTable.loading].
  final bool loading = false,

  /// Shown under the header, at its own height, when [rows] is empty and
  /// not [loading] or [error]. See [CollectionTable.empty].
  final Widget? empty,

  /// Shown under the header, at its own height. See [CollectionTable.error].
  final Widget? error,

  /// See [CollectionTable.rowKey]. A sliver table also keeps its rows'
  /// heights by it, so a refresh that brings fresh objects, or moves the
  /// rows, keeps the page where it stood: give it for any list that
  /// refreshes.
  final Object Function(T row)? rowKey,

  /// See [CollectionTable.density].
  final TableDensity density = TableDensity.standard,

  /// See [CollectionTable.striped].
  final bool striped = false,

  /// See [CollectionTable.filtered].
  final bool filtered = false,

  /// See [CollectionTable.onClearFilters].
  final VoidCallback? onClearFilters,

  /// See [CollectionTable.onClearSort].
  final VoidCallback? onClearSort,

  /// See [CollectionTable.onColumnResizeEnd].
  final void Function(String key, double width)? onColumnResizeEnd,

  /// See [CollectionTable.rowHeight]: the height of every row, or with
  /// [rowsFitContent] the least height of one.
  final double? rowHeight,

  /// See [CollectionTable.headerHeight].
  final double? headerHeight,

  /// See [CollectionTable.rowMenu].
  final List<MenuEntry> Function(T row)? rowMenu,

  /// Where the page starts in the table, once it has rows: it scrolls the
  /// row [CollectionPosition.opened] to the height it was at on the page,
  /// [CollectionPosition.openedTop], and focuses it unless another control
  /// holds the focus; or else it scrolls [CollectionPosition.offset] into
  /// the rows, by their heights known or estimated, or to
  /// [CollectionPosition.pageOffset] when it had not reached them. Read
  /// once, as the table is first built.
  final CollectionPosition? initialPosition,

  /// Called as the table leaves the screen, with where the page stood in
  /// it: how far it had scrolled into the rows, or down the page when it had
  /// not reached them, and the opened row while some of it was in sight, at
  /// its height on the page. For the table built in its place to start there
  /// through [initialPosition]: the opened row lands where it was, whatever
  /// the heights of the rows above it, where an offset restored by the page
  /// lands on the row the heights known then put there.
  final ValueChanged<CollectionPosition>? onLeave,

  /// See [CollectionTable.ringOnReturn].
  final bool ringOnReturn = true,

  /// What names the rows asked for, as [CollectionTable.scrollToTopOn]:
  /// when it changes, a page scrolled past the table's top scrolls back to
  /// it.
  final Object? scrollToTopOn,

  /// Whether each row is as tall as its tallest cell, as
  /// [CollectionTable.rowsFitContent] makes them: a row is measured as it
  /// comes into view, and the rows never laid out are estimated. Without
  /// it, every row is the standard height and the extent is exact.
  ///
  /// Only the columns' cells of the rows in view are built, the ones
  /// scrolled out of sight sideways included, so a row keeps its height as
  /// the table scrolls sideways.
  final bool rowsFitContent = false,

  /// See [CollectionTable.groupOf].
  final String? Function(T row)? groupOf,

  /// See [CollectionTable.groupStyle].
  final TableGroupStyle groupStyle = TableGroupStyle.band,

  /// See [CollectionTable.rowAccent].
  final Color? Function(T row)? rowAccent,

  /// See [CollectionTable.rowFill].
  final Color? Function(T row)? rowFill,

  /// See [CollectionTable.rowDetail]: a detail is measured as it comes into
  /// view, as a row that fits its content is, whether or not the rows do.
  final TableRowDetail? Function(T row)? rowDetail,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => CollectionTable<T>._sliver(
    rows: rows,
    columns: columns,
    sort: sort,
    onSort: onSort,
    onRowTap: onRowTap,
    rowUri: rowUri,
    canOpen: canOpen,
    editTrigger: editTrigger,
    selected: selected,
    onSelectionChanged: onSelectionChanged,
    openRow: openRow,
    columnWidths: columnWidths,
    onColumnResize: onColumnResize,
    onHideColumn: onHideColumn,
    onPinColumn: onPinColumn,
    onManageColumns: onManageColumns,
    loading: loading,
    empty: empty,
    error: error,
    rowKey: rowKey,
    density: density,
    striped: striped,
    filtered: filtered,
    onClearFilters: onClearFilters,
    onClearSort: onClearSort,
    onColumnResizeEnd: onColumnResizeEnd,
    rowHeight: rowHeight,
    headerHeight: headerHeight,
    rowMenu: rowMenu,
    initialPosition: initialPosition,
    onLeave: onLeave,
    ringOnReturn: ringOnReturn,
    scrollToTopOn: scrollToTopOn,
    rowsFitContent: rowsFitContent,
    groupOf: groupOf,
    groupStyle: groupStyle,
    rowAccent: rowAccent,
    rowFill: rowFill,
    rowDetail: rowDetail,
  );
}

/// A grid position: row 0 is the header, rows 1… the data rows.
typedef _Cell = ({int row, int col});

/// The control of a body cell or a detail that holds the keyboard: the cell,
/// its record and its column, by their keys, which of its cell's controls it
/// is, of how many, and whether the cell is in sight.
typedef _HeldControl = ({
  _Cell cell,
  Object? record,
  String column,
  int at,
  int count,
  bool inSight,
});

/// What builds a table's cells and paints its rows: see
/// [_CollectionTableState._cellKit].
typedef _CellKit = ({
  Color Function(int index) fill,
  Color? Function(int index) accentOf,
  Key? Function(TableVicinity v) keyOf,
  TableViewCell Function(BuildContext context, TableVicinity v) cellAt,
});

/// The skeleton rows of a first load in a table that has no height to fill:
/// a shrink-wrapped one, or a sliver.
const _shrinkWrapSkeletonRows = 3;

/// The table's live pointer and focus state, read by the cells that paint
/// it, so hover and the moving focus repaint two rows rather than the table.
///
/// A change calls the cells it concerns alone, which watch their own row
/// ([rows]) or cell ([cells]): a table can build thousands of cells, which
/// as listeners of one notifier would each be called on every move of the
/// pointer, and searched for as each one goes.
class _Signals {
  /// The cells' callbacks, by their grid row: [hoveredRow] and [menuRow]
  /// call the rows they leave and enter.
  final rows = _Watchers<int>();

  /// The cells' callbacks, by cell: [cursor], [ring] and [active] call the
  /// cells whose focus they change.
  final cells = _Watchers<_Cell>();

  int? _hoveredRow;

  /// The data row under the pointer, as a grid row.
  int? get hoveredRow => _hoveredRow;
  set hoveredRow(int? row) {
    final was = _hoveredRow;
    if (row == was) return;
    _hoveredRow = row;
    rows
      ..notify(was)
      ..notify(row);
  }

  int? _menuRow;

  /// The data row whose context menu is open, as a grid row.
  int? get menuRow => _menuRow;
  set menuRow(int? row) {
    final was = _menuRow;
    if (row == was) return;
    _menuRow = row;
    rows
      ..notify(was)
      ..notify(row);
  }

  _Cell? _cursor;

  /// The grid's focused cell: [home] until something sets it.
  _Cell? get cursor => _cursor;
  set cursor(_Cell? cell) {
    final was = _cursor;
    if (cell == was) return;
    _cursor = cell;
    cells
      ..notify(was ?? home)
      ..notify(cell ?? home);
  }

  bool _ring = false;

  /// Whether the focused cell shows its ring: the grid holds focus and the
  /// keyboard put it there.
  bool get ring => _ring;
  set ring(bool value) {
    if (value == _ring) return;
    _ring = value;
    cells.notify(_cursor);
  }

  bool _active = false;

  /// Whether the grid itself holds focus, rather than a control in a cell.
  bool get active => _active;
  set active(bool value) {
    if (value == _active) return;
    _active = value;
    cells.notify(_cursor ?? home);
  }

  /// The column whose trailing edge is under the pointer or being dragged.
  final resizing = ValueNotifier<int?>(null);

  /// The cell focus lands on until [cursor] is set.
  _Cell home = (row: 0, col: 0);

  /// Past the pinned columns, and short of the far edge: the horizontal
  /// scroll's two edge cues.
  final edges = ValueNotifier<({bool scrolled, bool more})>((
    scrolled: false,
    more: false,
  ));

  void dispose() {
    resizing.dispose();
    edges.dispose();
  }
}

/// Callbacks by the row or the cell they watch, each added and removed in
/// constant time.
class _Watchers<K> {
  final _byKey = <K, Set<VoidCallback>>{};

  void add(K key, VoidCallback callback) => (_byKey[key] ??= {}).add(callback);

  void remove(K key, VoidCallback callback) {
    final callbacks = _byKey[key];
    if (callbacks == null || !callbacks.remove(callback)) return;
    if (callbacks.isEmpty) _byKey.remove(key);
  }

  /// Calls the callbacks watching [key].
  void notify(K? key) {
    final callbacks = key == null ? null : _byKey[key];
    if (callbacks == null) return;
    for (final callback in callbacks.toList()) {
      callback();
    }
  }
}

class _CollectionTableState<T> extends State<CollectionTable<T>> {
  final _signals = _Signals();
  final _grid = FocusNode(
    debugLabel: 'CollectionTable',
    descendantsAreTraversable: false,
  );
  final _vertical = StartScrollController();
  final _horizontal = StartScrollController();

  /// [CollectionTable.initialPosition] until there are rows to start from.
  CollectionPosition? _start;

  /// The row opened last, by its key, and whether the keyboard opened it.
  ({Object? key, bool keyboard})? _opened;

  /// Whether a pointer rather than a key last moved the focused cell: the
  /// ring then stays hidden, as `:focus-visible` would have it.
  bool _pointerFocus = false;

  /// Whether the focus comes back to a row that was opened as the grid next
  /// has it: the ring then shows although a click brought the user back.
  bool _marksReturn = false;

  /// The cell a pointer last went down on.
  _Cell? _pressed;

  /// Whether the last pointer on the table was a finger or a pen; null
  /// until one lands.
  bool? _touch;

  /// Whether the pointer is coarse — the last one was a finger or a pen, or
  /// none has landed on a touch-first platform. Nothing hovers there, so the
  /// column menus stay visible.
  bool get _coarse => _touch ?? coarsePointerByDefault;

  /// The open inline edit, by record and column.
  ({Object? row, String col})? _editing;
  EditSession? _session;

  /// The column menus, by column index, for Alt+↓.
  final _menus = <int, PopoverController>{};

  /// The body cells on screen, for entering one that holds a control.
  final _bodyCells = <_Cell, _BodyCellState>{};

  /// How many times each cell's content has been built anew for another
  /// record; see [_renewalOf].
  final _renewals = <_Cell, int>{};

  /// The row menu, which opens at a point over the grid.
  PopoverController? _rowMenu;

  /// The record the row menu is open on, by its key.
  Object? _menuKey;
  bool _menuOpen = false;

  /// Live-drag width layer, keyed by column key. Sits over
  /// [CollectionTable.columnWidths]
  /// so a resize is responsive without requiring the parent to rebuild, and
  /// persists across unrelated rebuilds when the parent is uncontrolled.
  final Map<String, double> _resized = {};

  /// The unclamped width of the column being dragged, so a drag past
  /// [TableColumn.minWidth] keeps the pointer's offset.
  double _dragWidth = 0;

  // The last layout, for the keyboard.
  List<TableColumn<T>> _cols = const [];
  List<double> _widths = const [];
  double _available = 0;
  int _pinnedCount = 0;
  double _rowHeight = 0;
  double _headerHeight = 0;

  /// Whether the rows on show are dimmed under a reload.
  bool _stale = false;

  /// The height of a group's row.
  double _groupHeight = 0;

  /// The heights of the body's rows, as the grid lays them out.
  final _extents = _RowExtents();

  /// The key of each data row as the rows were last taken in, which the
  /// app's list may have moved on from.
  List<Object?> _keys = const [];
  Map<Object?, int> _indexByKey = const {};
  Set<Object?> _selectedKeys = const {};

  /// The grid's body rows, grid row 1 first: a data row's index in
  /// [CollectionTable.rows], or null for a group's row or a detail.
  List<int?> _lines = const [];

  /// The grid row of each data row.
  List<int> _gridRows = const [];

  /// The label of each group's row, by grid row.
  Map<int, String> _groups = const {};

  /// Each open detail, by grid row, with the data row it is under.
  Map<int, ({int index, TableRowDetail detail})> _details = const {};

  /// The open details' cells, by grid row: Enter moves focus into one.
  final _detailCells = <int, _DetailCellState>{};

  /// The column the cursor was in before it stepped or was tapped onto a
  /// detail, which the keyboard takes up again on the row it steps to next.
  int _detailCol = 0;

  bool get _selectable =>
      widget.selected != null && widget.onSelectionChanged != null;

  bool get _resizable => widget.onColumnResize != null;

  /// Whether each row is as tall as its content.
  bool get _fits =>
      widget.rowsFitContent && (widget.shrinkWrap || widget._sliver);

  // ── sliver ──

  /// A sliver table's rows' heights, measured and estimated.
  final _sliverHeights = _SliverHeights();

  /// A sliver table's rows laid out, by grid row.
  final _rowBoxes = <int, _RenderTableRow>{};

  /// A sliver table's rows, as laid out last.
  final _sliverRows = _SliverRows();

  /// The data rows the grid shows: none while an error stands in.
  int get _rowCount => widget.error != null ? 0 : widget.rows.length;

  /// The grid's body rows: the data rows, the groups' rows and the
  /// details.
  int get _lineCount => _lines.length;

  /// The data row at grid row [row]: null on the header, a group's row and
  /// a detail.
  int? _indexAt(int row) =>
      row < 1 || row > _lines.length ? null : _lines[row - 1];

  /// The height of grid row [row]: the header, a group's row or a data row.
  double _extentOf(int row) => row == 0
      ? _headerHeight
      : widget._sliver
      ? _sliverHeights.estimate(row - 1)
      : _extents.extentOf(row);

  /// How far body row [row] lies below the first.
  double _topOf(int row) {
    if (widget._sliver) return _sliverHeights.offsetOf(row - 1);
    var top = 0.0;
    for (var r = 1; r < row; r++) {
      top += _extents.extentOf(r);
    }
    return top;
  }

  Object? _keyOf(T row) => widget.rowKey == null ? row : widget.rowKey!(row);

  @override
  void initState() {
    super.initState();
    _start = widget.initialPosition;
    _grid.addListener(_onGridFocus);
    _syncRows();
  }

  @override
  void deactivate() {
    widget.onLeave?.call(_position());
    super.deactivate();
  }

  @override
  void didUpdateWidget(covariant CollectionTable<T> old) {
    super.didUpdateWidget(old);
    final focused = _focusedRecord;
    _keepControl();
    _syncRows();
    _ticks.sync();
    _followRow(focused);
    if (old.openRow != null && widget.openRow == null) _onRowClosed();
    if (!identical(widget.columnWidths, old.columnWidths)) _resized.clear();
    if (widget.scrollToTopOn != old.scrollToTopOn) {
      _start = null;
      if (widget._sliver) {
        _sliverToTopAfterFrame();
      } else {
        _vertical.toTopAfterFrame();
      }
    }
    final editing = _editing;
    if (editing != null &&
        (!_indexByKey.containsKey(editing.row) ||
            !widget.columns.any((c) => c.key == editing.col))) {
      // The record left the page, or its column went: nothing to edit.
      _session?.cancel();
    }
  }

  @override
  void dispose() {
    // An edit still open is dropped, so an editor that writes as the user
    // types gets to undo it.
    final session = _session;
    _session = null;
    session?.cancel();
    _grid.removeListener(_onGridFocus);
    _grid.dispose();
    _vertical.dispose();
    _horizontal.dispose();
    _signals.dispose();
    super.dispose();
  }

  void _syncRows() {
    final rows = widget.rows;
    _keys = [for (final row in rows) _keyOf(row)];
    _indexByKey = {for (var i = 0; i < rows.length; i++) _keys[i]: i};
    _selectedKeys = {...?widget.selected?.map(_keyOf)};
    final lines = <int?>[];
    final gridRows = <int>[];
    final groups = <int, String>{};
    final details = <int, ({int index, TableRowDetail detail})>{};
    final groupOf = widget.groupOf;
    final detailOf = widget.shrinkWrap || widget._sliver
        ? widget.rowDetail
        : null;
    String? previous;
    for (var i = 0; i < _rowCount; i++) {
      final group = groupOf?.call(rows[i]);
      if (group != null && group != previous) {
        lines.add(null);
        groups[lines.length] = group;
      }
      previous = group;
      lines.add(i);
      gridRows.add(lines.length);
      final detail = detailOf?.call(rows[i]);
      if (detail != null) {
        lines.add(null);
        details[lines.length] = (index: i, detail: detail);
      }
    }
    _lines = lines;
    _gridRows = gridRows;
    _groups = groups;
    _details = details;
    if (_menuOpen) _syncMenuRow();
  }

  // ── row menu ──

  /// The row the open menu is on, wherever a sort or a refresh moved it. A
  /// record that left the page takes its menu with it.
  void _syncMenuRow() {
    var index = widget.rowMenu == null ? null : _indexByKey[_menuKey];
    if (index != null && index >= _gridRows.length) index = null;
    final row = index == null ? null : _gridRows[index];
    void apply() {
      if (!mounted || !_menuOpen) return;
      _signals.menuRow = row;
      if (row == null) _rowMenu?.close();
    }

    // The rows change in a build, where a cell cannot be told to rebuild.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => apply());
    } else {
      apply();
    }
  }

  /// The entries of the menu's record as it now stands.
  List<MenuEntry> _menuEntries(BuildContext context) {
    final index = _indexByKey[_menuKey];
    return index == null ? const [] : _entriesOf(widget.rows[index]);
  }

  /// The menu of [row]: the app's, after what a browser's own menu offers for
  /// a link, which it stands in for.
  List<MenuEntry> _entriesOf(T row) {
    final entries = widget.rowMenu?.call(row) ?? const [];
    final uri = kIsWeb ? _uriOf(row) : null;
    if (uri == null) return entries;
    final strings = context.adminL10n.collection;
    return [
      MenuItem(strings.openInNewTab, onSelect: () => openInNewTab(uri)),
      MenuItem(
        strings.copyLink,
        onSelect: () => copyText(context, '${browserAddress(uri)}'),
      ),
      if (entries.isNotEmpty) const MenuDivider(),
      ...entries,
    ];
  }

  /// Whether data row [index] has a menu to open now.
  bool _hasRowMenu(int index) =>
      _rowMenu != null &&
      widget.rowMenu != null &&
      !_stale &&
      index < _rowCount &&
      _entriesOf(widget.rows[index]).isNotEmpty;

  /// Opens the menu of data row [index] at [position], or under [cell] when
  /// the keyboard asked; false when the row has none to open.
  bool _openRowMenu(int index, {Offset? position, _Cell? cell}) {
    if (!_hasRowMenu(index)) return false;
    final menu = _rowMenu!;
    _menuKey = _keyOf(widget.rows[index]);
    if (position == null && cell != null) {
      final box = _bodyCells[cell]?.context.findRenderObject();
      if (box is RenderBox && box.attached && box.hasSize) {
        final rect = MatrixUtils.transformRect(
          box.getTransformTo(null),
          Offset.zero & box.size,
        );
        position = Directionality.of(context) == TextDirection.rtl
            ? rect.bottomRight
            : rect.bottomLeft;
      }
    }
    position == null ? menu.open() : menu.openAt(position & Size.zero);
    browserMenuReplaced();
    return true;
  }

  void _onRowMenuOpenChanged(bool open) {
    _menuOpen = open;
    if (open) {
      _syncMenuRow();
    } else {
      _signals.menuRow = null;
      _menuKey = null;
    }
  }

  bool _isSelected(T row) => _selectedKeys.contains(_keyOf(row));

  bool _isOpen(T row) =>
      widget.openRow != null && _keyOf(row) == widget.openRow;

  // ── selection ──

  bool get _allSelected =>
      widget.rows.isNotEmpty && widget.rows.every(_isSelected);
  bool get _someSelected => widget.rows.any(_isSelected) && !_allSelected;

  late final _ticks = RowTicks<T>(
    rows: () => widget.rows,
    ticked: () => widget.selected ?? const {},
    keyOf: _keyOf,
    onChanged: (rows) => widget.onSelectionChanged!(rows),
  );

  /// Shift with ↑ or ↓ on data row [index]: the keyboard goes to the next one
  /// that way, past any detail or group's row, and ticks it with this one.
  void _stepTicks(int index, int col, {required bool up}) {
    final next = index + (up ? -1 : 1);
    if (next < 0 || next >= _rowCount) return;
    _ticks.step(widget.rows[index], widget.rows[next]);
    _moveTo(_gridRows[next], col);
  }

  // ── columns and widths ──

  /// Columns actually rendered: the synthetic checkbox column (when selectable)
  /// followed by the caller's columns.
  List<TableColumn<T>> _columnsFor(AdminTableMetrics metrics) => [
    if (_selectable)
      TableColumn<T>(
        id: '\u0000select',
        label: '',
        fixed: metrics.selectionColumnWidth,
        pinned: true,
        align: Alignment.center,
        resizable: false,
        hideable: false,
        cell: (_) => const SizedBox.shrink(),
      ),
    ...widget.columns,
  ];

  bool _isSelectionColumn(int col) => _selectable && col == 0;

  /// The column a detail's content starts under: the first after the
  /// selection column, which keeps a cell of its own beside the detail.
  int get _detailColumn => _selectable && _cols.length > 1 ? 1 : 0;

  double? _overrideWidth(TableColumn<T> col) =>
      _resized[col.key] ?? widget.columnWidths?[col.key];

  /// A column is sized either by an explicit width (a resize override or its
  /// declared [TableColumn.fixed]) or by flex. An override turns a flex column
  /// into a fixed one for layout purposes.
  double? _explicitWidth(TableColumn<T> c) => _overrideWidth(c) ?? c.fixed;

  /// Whole-pixel widths, so no column boundary lands between pixels — a
  /// fractional one shows as a seam where the pinned and scrolling halves of
  /// a row meet. The leftover pixels go to the last flex column still
  /// sharing.
  ///
  /// A flex column whose share would fall under its [TableColumn.minWidth]
  /// takes that minimum out of the room, and the others share what is left.
  /// Each one held at its minimum only lowers the others' shares, so the
  /// columns short in one pass are short in the next: holding them all at
  /// once settles it.
  List<double> _layoutWidths(
    List<TableColumn<T>> cols,
    double available, {
    String? ignoreOverride,
  }) {
    double? explicit(TableColumn<T> c) =>
        (c.key == ignoreOverride ? c.fixed : _explicitWidth(c))
            ?.roundToDouble();
    final widths = [for (final c in cols) explicit(c) ?? 0.0];
    final sharing = [
      for (var i = 0; i < cols.length; i++)
        if (explicit(cols[i]) == null) i,
    ];
    if (sharing.isEmpty) return widths;
    final fixedTotal = widths.fold(0.0, (a, w) => a + w);
    var room = available.isFinite
        ? math.max(0.0, (available - fixedTotal).floorToDouble())
        : 0.0;
    double share(int i, int flexTotal) => flexTotal == 0
        ? 0.0
        : (room * cols[i].flex / flexTotal).floorToDouble();
    while (sharing.isNotEmpty) {
      final flexTotal = sharing.fold(0, (a, i) => a + cols[i].flex);
      final short = [
        for (final i in sharing)
          if (share(i, flexTotal) < cols[i].minWidth.ceilToDouble()) i,
      ];
      if (short.isEmpty) {
        var used = 0.0;
        for (final i in sharing) {
          widths[i] = share(i, flexTotal);
          used += widths[i];
        }
        if (used < room) widths[sharing.last] += room - used;
        break;
      }
      for (final i in short) {
        widths[i] = cols[i].minWidth.ceilToDouble();
        room -= widths[i];
        sharing.remove(i);
      }
    }
    return widths;
  }

  /// The width of column [index] as it stands: what the last move or key set,
  /// where the next frame has yet to lay it out.
  double _widthOf(int index) =>
      _overrideWidth(_cols[index])?.roundToDouble() ?? _widths[index];

  void _dragStart(int index) {
    _dragWidth = _widthOf(index);
    _signals.resizing.value = index;
  }

  /// A drag of [index]'s trailing edge by [delta], positive toward the end.
  void _dragUpdate(int index, double delta) {
    _dragWidth += delta;
    final col = _cols[index];
    final next = math.max(col.minWidth, _dragWidth).roundToDouble();
    if (next == _widthOf(index)) return;
    setState(() => _resized[col.key] = next);
    widget.onColumnResize!(col.key, next);
  }

  void _dragEnd(int index) {
    if (_signals.resizing.value == index) _signals.resizing.value = null;
    final col = _cols[index];
    widget.onColumnResizeEnd?.call(
      col.key,
      _overrideWidth(col) ?? _widths[index],
    );
  }

  void _resizeBy(int index, double delta) {
    final col = _cols[index];
    final next = math
        .max(col.minWidth, _widthOf(index) + delta)
        .roundToDouble();
    setState(() => _resized[col.key] = next);
    widget.onColumnResize!(col.key, next);
    widget.onColumnResizeEnd?.call(col.key, next);
  }

  /// Back to the declared width: [TableColumn.fixed], or a flex column's
  /// share of the table as it stands.
  void _resetWidth(int index) {
    final col = _cols[index];
    if (!_resizable || !col.resizable) return;
    final declared = _layoutWidths(
      _cols,
      _available,
      ignoreOverride: col.key,
    )[index];
    setState(() => _resized.remove(col.key));
    widget.onColumnResize!(col.key, declared);
    widget.onColumnResizeEnd?.call(col.key, declared);
  }

  // ── sort ──

  /// Ascending, then descending, then — with [CollectionTable.onClearSort] —
  /// unsorted.
  void _cycleSort(TableColumn<T> col) {
    final onSort = widget.onSort;
    if (!col.sortable || onSort == null) return;
    final current = widget.sort;
    if (current == null || current.key != col.sortKey) {
      onSort(col.sortKey!, true);
    } else if (current.ascending) {
      onSort(col.sortKey!, false);
    } else if (widget.onClearSort != null) {
      widget.onClearSort!();
    } else {
      onSort(col.sortKey!, true);
    }
  }

  // ── focus ──

  _Cell get _home => (row: _gridRows.isEmpty ? 0 : _gridRows.first, col: 0);

  void _onGridFocus() {
    _signals.active = _grid.hasPrimaryFocus;
    // Focus parked on the root scope went with the window or the page, and
    // comes back as it left: a click's, without a ring.
    final primary = FocusManager.instance.primaryFocus;
    final parked =
        primary == null || primary == FocusManager.instance.rootScope;
    if (!_grid.hasFocus && !parked) _pointerFocus = false;
    if (_grid.hasPrimaryFocus) {
      final cursor = _signals.cursor ??= _home;
      if (!_pointerFocus) _reveal(cursor);
    }
    _syncRing();
    _markReturn();
  }

  void _syncRing() => _signals.ring = _grid.hasPrimaryFocus && !_pointerFocus;

  /// A pointer landed on [cell]: it becomes the focused cell, with no ring.
  void _pointAt(_Cell cell) {
    _pointerFocus = true;
    _marksReturn = false;
    if (!_details.containsKey(cell.row)) _detailCol = cell.col;
    _signals.cursor = cell;
    _pressed = cell;
    focusOnPress(_grid, again: () => _pointerFocus = true);
    _syncRing();
  }

  void _onPointerDown(PointerDownEvent event) {
    final coarse = isCoarsePointer(event.kind);
    if (coarse != _coarse) setState(() => _touch = coarse);
  }

  /// The key of the record the focused cell is of, as the rows stand, and
  /// whether that cell is its detail; null for a record another shares its
  /// key with.
  ({Object? key, bool detail})? get _focusedRecord {
    final row = _signals.cursor?.row ?? 0;
    final detail = _details[row];
    final index = detail?.index ?? _indexAt(row);
    if (index == null) return null;
    final key = _keys[index];
    return _indexByKey[key] == index
        ? (key: key, detail: detail != null)
        : null;
  }

  /// Keeps the keyboard with the record whose control holds it, a button or
  /// a field in a cell or in a row's detail, as the rows change: called
  /// while the table still has them as they were. A cell keeps its place in
  /// the grid when another record comes there, and the next Enter would
  /// press that one's button.
  void _keepControl() {
    if (_session != null || !_grid.hasFocus || _grid.hasPrimaryFocus) return;
    _HeldControl? held;
    for (final MapEntry(key: cell, value: state) in _bodyCells.entries) {
      final index = _indexAt(cell.row);
      if (!state.hasFocus || index == null) continue;
      final controls = state.controls;
      held = (
        cell: cell,
        record: _keys[index],
        column: _cols[cell.col].key,
        at: controls.indexWhere((node) => node.hasPrimaryFocus),
        count: controls.length,
        inSight: _inSight(cell),
      );
    }
    for (final MapEntry(key: row, value: state) in _detailCells.entries) {
      final index = _details[row]?.index;
      if (!state.hasFocus || index == null) continue;
      final cell = (row: row, col: _detailColumn);
      held = (
        cell: cell,
        record: _keys[index],
        column: _cols[cell.col].key,
        at: -1,
        count: 0,
        inSight: _inSight(cell),
      );
    }
    if (held == null) return;
    final control = held;
    SchedulerBinding.instance.addPostFrameCallback((_) => _restore(control));
  }

  /// Puts the keyboard back on the control [held], in the cell its record is
  /// in now, or on that cell where its controls are not the same; once the
  /// record has left, on the row that took its place. A row's detail follows
  /// its record by itself, and leaves the keyboard on the row as it closes.
  void _restore(_HeldControl held) {
    if (!mounted || _session != null || _cols.isEmpty) return;
    // Settled with no ring and no scroll, which are for where it ends up.
    final pointer = _pointerFocus;
    _pointerFocus = true;
    final manager = FocusManager.instance..applyFocusChangesIfNeeded();
    if (_grid.hasFocus) _pointerFocus = pointer;
    final focused = manager.primaryFocus;
    // The root has it while the window or the page is away. A dialog the
    // control opened, or whatever else took it, keeps it.
    if (focused == null ||
        focused == manager.rootScope ||
        !_grid.hasFocus && !_grid.ancestors.contains(focused)) {
      return;
    }
    for (final MapEntry(key: row, value: state) in _detailCells.entries) {
      // The grid keeps the last row's a while after it has gone.
      final index = _details[row]?.index;
      if (state.hasFocus && index != null && _keys[index] == held.record) {
        return;
      }
    }
    final was = _indexAt(held.cell.row);
    final index = was != null && _keys[was] == held.record
        ? was
        : _indexByKey[held.record];
    final row = index == null || index >= _rowCount ? null : _gridRows[index];
    final col = _cols.indexWhere((c) => c.key == held.column);
    if (row == null || col < 0) {
      // Rows of new objects, with no key to tell them by, may be the same
      // records: a field being typed in keeps the keyboard.
      if (widget.rowKey == null &&
          _grid.hasFocus &&
          focused.context?.findAncestorStateOfType<EditableTextState>() !=
              null) {
        return;
      }
      // With no row left, the ones that come next find it where it was.
      _signals.cursor = _lineCount == 0
          ? held.cell
          : _within(row ?? held.cell.row, col < 0 ? held.cell.col : col);
    } else {
      final cell = (row: row, col: col);
      final now = _bodyCells[cell];
      if (now != null && now.hasFocus) return;
      _signals.cursor = cell;
      // A row kept while out of sight is built but not laid out, and a
      // control cannot draw its focus before it is.
      if (now != null &&
          (now.context.findRenderObject()! as RenderBox).hasSize &&
          held.at >= 0 &&
          now.controls.length == held.count &&
          now.enter(held.at)) {
        if (held.inSight) _reveal(cell);
        return;
      }
    }
    // A control the page had scrolled away from does not scroll it back.
    _takeKeyboard(quietly: !held.inSight);
  }

  /// Puts the keyboard on the focused cell, ringed and scrolled into sight
  /// unless [quietly].
  void _takeKeyboard({bool quietly = false}) {
    _pointerFocus = quietly;
    if (!_grid.hasPrimaryFocus) {
      _grid.requestFocus();
      return;
    }
    if (!quietly) _reveal(_signals.cursor ?? _home);
    _syncRing();
  }

  /// What the content of [cell] is keyed by, showing [row]: it is built anew
  /// where it would otherwise hand what it holds to another record, its open
  /// menu or a press on its button that has yet to end.
  ///
  /// The grid's cells keep their places as the rows change, and are cheaper
  /// to update than to build: only one with a control in it, or the one
  /// pressed last, is built anew. A sliver table's rows follow their
  /// records, and their cells their columns.
  Object _renewalOf(_Cell cell, T row) {
    final column = _cols[cell.col].key;
    if (widget._sliver) return column;
    final there = _bodyCells[cell];
    if (there != null &&
        widget.rowKey != null &&
        there.widget.content != (_keyOf(row), column) &&
        (cell == _pressed || there.controls.isNotEmpty)) {
      _renewals[cell] = (_renewals[cell] ?? 0) + 1;
    }
    return _renewals[cell] ?? 0;
  }

  /// Whether some of [cell], of the body, is in sight as the table was last
  /// laid out.
  bool _inSight(_Cell cell) {
    if (widget._sliver) {
      final rows = _sliverRows.render;
      if (rows == null || !rows.laidOut) return false;
      final laid = rows.laidOutRow(cell.row - 1);
      if (laid == null) return false;
      final top = laid.top - rows.hidden;
      return top > -laid.extent && top < rows.window;
    }
    if (!_vertical.hasClients) return false;
    final position = _vertical.position;
    final extent = _extentOf(cell.row);
    final top = _topOf(cell.row) - position.pixels;
    if (top <= -extent || top >= position.viewportDimension - _headerHeight) {
      return false;
    }
    // A table as tall as its rows scrolls with its page.
    final page = widget.shrinkWrap ? Scrollable.maybeOf(context) : null;
    if (page == null || page.position.axis != Axis.vertical) return true;
    final table = context.findRenderObject()! as RenderBox;
    final inPage = table.localToGlobal(
      Offset(0, _headerHeight + top),
      ancestor: page.context.findRenderObject(),
    );
    return inPage.dy > -extent && inPage.dy < page.position.viewportDimension;
  }

  /// The detail beside the list closed: whether the focus it gives back is
  /// ringed.
  void _onRowClosed() {
    _pointerFocus = !widget.ringOnReturn && !(_opened?.keyboard ?? false);
    _marksReturn = !_pointerFocus;
    _syncRing();
    // The grid may have kept the focus beside the detail.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) _markReturn();
    });
  }

  /// Shows the ring of the row the user is back on, until their next click.
  void _markReturn() {
    if (!_marksReturn || !_grid.hasPrimaryFocus || widget.openRow != null) {
      return;
    }
    _marksReturn = false;
    KeyboardFocus.instance.showUntilPress();
  }

  /// The [CollectionTable.openRow] the focused cell has been put on.
  Object? _followedOpen;

  /// Keeps the focused cell on its record, [focused], as others come and go
  /// around it: on its row, or on its detail while that is open. Where the
  /// record left, the cell stays as far down, or on the last row. A row that
  /// opens takes it, however it was opened: the keyboard goes on from there.
  /// While an error stands in for the rows there is none to put it on, and
  /// one that opens waits for them.
  void _followRow(({Object? key, bool detail})? focused) {
    final open = widget.openRow;
    if (open == null) _followedOpen = null;
    if (_rowCount == 0) return;
    final cursor = _signals.cursor;
    final opened = open != _followedOpen && _indexByKey.containsKey(open);
    if (opened) _followedOpen = open;
    final index = opened
        ? _indexByKey[open]
        : focused == null
        ? null
        : _indexByKey[focused.key];
    if (index == null) {
      if (cursor != null && cursor.row > _lineCount && _cols.isNotEmpty) {
        _signals.cursor = _within(cursor.row, cursor.col);
      }
      return;
    }
    final row = _gridRows[index];
    final col = cursor?.col ?? (_selectable ? 1 : 0);
    _signals.cursor = opened || !focused!.detail
        ? (row: row, col: col)
        : _details.containsKey(row + 1)
        ? (row: row + 1, col: col)
        // Closed, it leaves the cell where the keyboard came from.
        : (row: row, col: math.min(_detailCol, _cols.length - 1));
  }

  /// Keeps the focused cell in its column as the columns around it come and
  /// go, or in the first one after the checkboxes once its own has gone.
  void _followColumn(List<TableColumn<T>> before) {
    final cursor = _signals.cursor;
    if (cursor == null || _cols.isEmpty || cursor.col >= before.length) return;
    final key = before[cursor.col].key;
    if (cursor.col < _cols.length && _cols[cursor.col].key == key) return;
    final at = _cols.indexWhere((c) => c.key == key);
    _signals.cursor = (
      row: cursor.row,
      col: at >= 0 ? at : math.min(_selectable ? 1 : 0, _cols.length - 1),
    );
  }

  /// [row], [col] kept inside the grid as it stands, on the header, a data
  /// row or a detail, which is one cell: a group's row gives way to the data
  /// row it heads.
  _Cell _within(int row, int col) {
    final at = _stepOverGroups(row.clamp(0, _lineCount));
    return (
      row: at,
      col: _details.containsKey(at)
          ? _detailColumn
          : col.clamp(0, _cols.length - 1),
    );
  }

  /// [row], or the first row past the groups' rows there: toward the header
  /// with [up], which it stops at, and otherwise down to the row they head.
  int _stepOverGroups(int row, {bool up = false}) {
    var at = row;
    while (at > 0 && at <= _lineCount && _groups.containsKey(at)) {
      at += up ? -1 : 1;
    }
    return at > _lineCount ? row : at;
  }

  /// Moves the focused cell to [row], [col], stepping over a group's row:
  /// [up] toward the header. A detail is one cell: the keyboard keeps [col]
  /// for the row it steps to next.
  void _moveTo(int row, int col, {bool up = false}) {
    final at = _stepOverGroups(row.clamp(0, _lineCount), up: up);
    final detail = _details.containsKey(at);
    if (detail) _detailCol = col;
    final cell = (
      row: at,
      col: detail ? _detailColumn : col.clamp(0, _cols.length - 1),
    );
    _signals.cursor = cell;
    _reveal(cell);
  }

  /// Scrolls [cell] fully into view on both axes, with the group's row that
  /// heads it.
  void _reveal(_Cell cell) {
    if (cell.row > 0 && _vertical.hasClients) {
      final position = _vertical.position;
      final body = position.viewportDimension - _headerHeight;
      final rowTop = _topOf(cell.row);
      final bottom = rowTop + _extentOf(cell.row);
      // With the group's row that heads it, where both fit.
      final headed = _groups.containsKey(cell.row - 1)
          ? rowTop - _extentOf(cell.row - 1)
          : rowTop;
      final top = bottom - headed <= body ? headed : rowTop;
      var offset = position.pixels;
      if (top < offset) {
        offset = top;
      } else if (bottom > offset + body) {
        offset = bottom - body;
      }
      offset = offset.clamp(position.minScrollExtent, position.maxScrollExtent);
      if (offset != position.pixels) _vertical.jumpTo(offset);
    }
    if (cell.col >= _pinnedCount &&
        cell.col < _widths.length &&
        !_details.containsKey(cell.row) &&
        _horizontal.hasClients) {
      // Offsets from the start edge, which the scroll position measures
      // from in either direction.
      final position = _horizontal.position;
      final pinned = _widths.take(_pinnedCount).fold(0.0, (a, w) => a + w);
      final start = _widths.take(cell.col).fold(0.0, (a, w) => a + w);
      final end = start + _widths[cell.col];
      var offset = position.pixels;
      if (start - pinned < offset) {
        offset = start - pinned;
      } else if (end - position.viewportDimension > offset) {
        offset = end - position.viewportDimension;
      }
      offset = offset.clamp(position.minScrollExtent, position.maxScrollExtent);
      if (offset != position.pixels) _horizontal.jumpTo(offset);
    }
    if (widget.shrinkWrap) _revealInPage(cell);
    if (widget._sliver) _revealInSliver(cell);
  }

  /// Scrolls the page a shrink-wrapped table stands in to show [cell]'s row.
  void _revealInPage(_Cell cell) {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final scrolled = _vertical.hasClients ? _vertical.position.pixels : 0.0;
    final top = cell.row == 0
        ? 0.0
        : _headerHeight + _topOf(cell.row) - scrolled;
    box.showOnScreen(
      rect: Rect.fromLTWH(0, top, box.size.width, _extentOf(cell.row)),
    );
  }

  /// The height of one screen of the body: of the page's screen for a
  /// shrink-wrapped table its page scrolls.
  double get _pageHeight {
    if (widget._sliver) {
      final page = Scrollable.maybeOf(context)?.position;
      return page == null || !page.hasViewportDimension
          ? 10 * _rowHeight
          : page.viewportDimension - _headerHeight;
    }
    if (!_vertical.hasClients) return 10 * _rowHeight;
    var screen = _vertical.position.viewportDimension;
    if (widget.shrinkWrap && _vertical.position.maxScrollExtent == 0) {
      final page = Scrollable.maybeOf(context)?.position;
      if (page != null && page.axis == Axis.vertical) {
        screen = math.min(screen, page.viewportDimension);
      }
    }
    return screen - _headerHeight;
  }

  /// The data row a screen of rows below grid row [row], or above it with
  /// [up]: as many rows as one screen holds, and at least one. It stops at
  /// the first and the last data row.
  int _pageFrom(int row, {bool up = false}) {
    final first = _home.row;
    if (row == 0) return up ? 0 : first;
    final page = _pageHeight;
    final step = up ? -1 : 1;
    var target = row;
    var moved = 0.0;
    while (true) {
      final next = target + step;
      if (next < first || next > _lineCount) break;
      moved += _extentOf(up ? target : next);
      if (moved > page && target != row) break;
      target = next;
    }
    final landed = _stepOverGroups(target, up: up);
    return landed < first ? first : landed;
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (_cols.isEmpty) return KeyEventResult.ignored;
    if (_session case final session?) {
      // An open editor answers its own keys: one reaching the grid means
      // the editor took no focus, and Escape still has to close it.
      if (event.logicalKey != LogicalKeyboardKey.escape) {
        return KeyEventResult.ignored;
      }
      _pointerFocus = false;
      session.cancel();
      return KeyEventResult.handled;
    }
    final key = event.logicalKey;
    final keyboard = HardwareKeyboard.instance;
    final alt = keyboard.isAltPressed;
    final shift = keyboard.isShiftPressed;
    final ctrl = keyboard.isControlPressed || keyboard.isMetaPressed;
    final repeat = event is KeyRepeatEvent;
    // The arrow that points at the next column: → in a left-to-right
    // table, ← in a right-to-left one.
    final forward = Directionality.of(context) == TextDirection.rtl
        ? LogicalKeyboardKey.arrowLeft
        : LogicalKeyboardKey.arrowRight;

    if (!_grid.hasPrimaryFocus) {
      // A control inside a cell holds focus and keeps its own keys, arrows
      // included: Escape or F2 hands focus back to the cell, Tab leaves the
      // table.
      if (repeat) return KeyEventResult.ignored;
      if (key == LogicalKeyboardKey.escape || key == LogicalKeyboardKey.f2) {
        _focusGrid();
        return KeyEventResult.handled;
      }
      if (key == LogicalKeyboardKey.tab) {
        // In a detail, through its controls first.
        for (final detail in _detailCells.values) {
          if (detail.hasFocus) {
            if (detail.step(forward: !shift)) return KeyEventResult.handled;
            break;
          }
        }
        _focusGrid();
        shift ? _grid.previousFocus() : _grid.nextFocus();
        return KeyEventResult.handled;
      }
      return KeyEventResult.ignored;
    }

    // Text selected in a cell grows with Shift, as elsewhere on the page.
    if (shift && !alt && _growsText(key) && hasSelectedText(context)) {
      return KeyEventResult.ignored;
    }

    // The rows or columns may have shrunk under the focused cell.
    final cursor = _signals.cursor ?? _home;
    final at = _within(cursor.row, cursor.col);
    final lastCol = _cols.length - 1;
    final header = at.row == 0;
    // The data row, off the header and a detail: [_within] steps over a
    // group's row.
    final index = _indexAt(at.row);
    final detail = _details.containsKey(at.row);
    // A detail is one cell: up and down take up the column left before it.
    final col = detail ? _detailCol : at.col;
    // A row about to be replaced is not to be opened, picked or edited.
    final inert = _stale && !header;
    var handled = true;
    switch (key) {
      case LogicalKeyboardKey.arrowUp || LogicalKeyboardKey.arrowDown
          when shift && !alt && _selectable && index != null && !inert:
        _stepTicks(index, col, up: key == LogicalKeyboardKey.arrowUp);
      case LogicalKeyboardKey.keyA when ctrl && !alt && !shift && _selectable:
        if (!repeat && !_stale && _rowCount > 0) _ticks.setAll(true);
      case LogicalKeyboardKey.escape
          when !repeat && _selectable && widget.selected!.isNotEmpty:
        _ticks.clear();
      case LogicalKeyboardKey.arrowUp when !alt:
        _moveTo(at.row - 1, col, up: true);
      case LogicalKeyboardKey.arrowDown when alt:
        handled = header && !repeat && _openMenu(at.col);
      case LogicalKeyboardKey.arrowDown:
        _moveTo(at.row + 1, col);
      case LogicalKeyboardKey.arrowLeft || LogicalKeyboardKey.arrowRight
          when alt:
        // The arrow past the column's trailing edge widens it.
        final step = (shift ? 8 : 16) * (key == forward ? 1.0 : -1.0);
        handled = header && _resizable && _cols[at.col].resizable;
        if (handled) _resizeBy(at.col, step);
      case LogicalKeyboardKey.arrowLeft || LogicalKeyboardKey.arrowRight:
        if (!detail) _moveTo(at.row, at.col + (key == forward ? 1 : -1));
      case LogicalKeyboardKey.home:
        if (ctrl) {
          _moveTo(0, 0);
        } else if (!detail) {
          _moveTo(at.row, 0);
        }
      case LogicalKeyboardKey.end:
        if (ctrl) {
          _moveTo(_lineCount, lastCol);
        } else if (!detail) {
          _moveTo(at.row, lastCol);
        }
      case LogicalKeyboardKey.pageDown:
        _moveTo(_pageFrom(at.row), col);
      case LogicalKeyboardKey.pageUp:
        _moveTo(_pageFrom(at.row, up: true), col, up: true);
      case LogicalKeyboardKey.enter || LogicalKeyboardKey.numpadEnter
          when !repeat:
        final uri = kIsWeb && opensInNewTab && !alt && !shift && index != null
            ? _uriOf(widget.rows[index])
            : null;
        if (inert) break;
        uri == null ? _activate(at) : openInNewTab(uri);
      case LogicalKeyboardKey.space when !repeat:
        handled = inert || _space(at);
      case LogicalKeyboardKey.f2 when !repeat:
        handled =
            !header &&
            (inert ||
                (index == null
                    ? _enterDetail(at.row)
                    : _startEdit(index, at.col)));
      case LogicalKeyboardKey.f10 when shift && !repeat:
        handled = header
            ? _openMenu(at.col)
            : index != null && _openRowMenu(index, cell: at);
      case LogicalKeyboardKey.contextMenu when !repeat:
        handled = index != null && _openRowMenu(index, cell: at);
      default:
        handled = false;
    }
    if (!handled) return KeyEventResult.ignored;
    _pointerFocus = false;
    _syncRing();
    return KeyEventResult.handled;
  }

  /// Whether Shift with [key] grows a selection of text.
  static bool _growsText(LogicalKeyboardKey key) =>
      key == LogicalKeyboardKey.arrowUp ||
      key == LogicalKeyboardKey.arrowDown ||
      key == LogicalKeyboardKey.arrowLeft ||
      key == LogicalKeyboardKey.arrowRight ||
      key == LogicalKeyboardKey.home ||
      key == LogicalKeyboardKey.end;

  void _focusGrid() {
    _pointerFocus = false;
    _grid.requestFocus();
  }

  /// Assistive technology moved its focus to [cell]: the grid takes focus
  /// there, as the keyboard would put it.
  void _focusCell(_Cell cell) {
    _signals.cursor = cell;
    _focusGrid();
  }

  bool _openMenu(int col) {
    final menu = _menus[col];
    if (menu == null) return false;
    menu.open();
    return true;
  }

  /// Moves focus to the first control of the detail at grid row [row];
  /// false when it has none.
  bool _enterDetail(int row) => _detailCells[row]?.enter() ?? false;

  /// Enter on [at].
  void _activate(_Cell at) {
    if (at.row == 0) {
      _activateHeader(at.col);
      return;
    }
    final index = _indexAt(at.row);
    if (index == null) {
      _enterDetail(at.row);
      return;
    }
    final row = widget.rows[index];
    if (_isSelectionColumn(at.col)) {
      _ticks.press(row);
    } else if (_startEdit(index, at.col)) {
      return;
    } else if (_bodyCells[at]?.enter() ?? false) {
      return;
    } else if (_opens(row)) {
      _open(row, keyboard: true);
    }
  }

  void _open(T row, {required bool keyboard}) {
    _opened = (key: _keyOf(row), keyboard: keyboard);
    _marksReturn = widget.ringOnReturn || keyboard;
    widget.onRowTap!(row);
  }

  // ── coming back ──

  /// Where the table stands, as [CollectionTable.onLeave] reports it: the
  /// opened row only while some of it is in sight, since focus put back on
  /// a row scrolled away from would scroll back to it.
  CollectionPosition _position() {
    if (_start case final start?) return start;
    if (widget._sliver) return _sliverPosition();
    final offset = _vertical.lastPixels;
    final crossOffset = _horizontal.lastPixels;
    final opened = _opened;
    final index = opened == null ? null : _indexByKey[opened.key];
    if (opened != null &&
        index != null &&
        index < _rowCount &&
        _vertical.hasClients) {
      final row = _gridRows[index];
      final top = _topOf(row) - offset;
      final body = _vertical.positions.last.viewportDimension - _headerHeight;
      if (top > -_extentOf(row) && top < body) {
        return CollectionPosition(
          offset: offset,
          crossOffset: crossOffset,
          opened: opened.key,
          openedTop: top,
          openedByKeyboard: opened.keyboard,
        );
      }
    }
    return CollectionPosition(offset: offset, crossOffset: crossOffset);
  }

  /// Takes up [_start] once the first rows are in: built in this layout,
  /// the grid's scroll positions start there; the rows of a load that lands
  /// in a grid already built are scrolled to after the frame. A load that
  /// ends with no rows drops it.
  void _startFrom(BoxConstraints constraints) {
    final start = _start;
    if (start == null || (_rowCount == 0 && widget.loading)) return;
    _start = null;
    if (_rowCount == 0) return;
    final index = start.opened == null ? null : _indexByKey[start.opened];
    final maxVertical = math.max(
      0.0,
      _headerHeight + _topOf(_lineCount + 1) - constraints.maxHeight,
    );
    final maxHorizontal = math.max(
      0.0,
      _widths.fold(0.0, (a, w) => a + w) - constraints.maxWidth,
    );
    final vertical =
        (index == null
                ? start.offset
                : _topOf(_gridRows[index]) - start.openedTop)
            .clamp(0.0, maxVertical);
    final horizontal = start.crossOffset.clamp(0.0, maxHorizontal);
    if (_vertical.hasClients || _horizontal.hasClients) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (_vertical.hasClients) _vertical.jumpTo(vertical);
        if (_horizontal.hasClients) _horizontal.jumpTo(horizontal);
      });
    } else {
      _vertical.start = vertical;
      _horizontal.start = horizontal;
    }
    if (index == null) return;
    _opened = (key: start.opened, keyboard: start.openedByKeyboard);
    _pointerFocus = !widget.ringOnReturn && !start.openedByKeyboard;
    _marksReturn = !_pointerFocus;
    // After the frame: this is a layout, where a cell cannot be told to
    // rebuild.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _signals.cursor = (
        row: _gridRows[index],
        col: math.min(_selectable ? 1 : 0, _cols.length - 1),
      );
    });
    focusOnReturn(context, _grid.requestFocus);
  }

  bool _opens(T row) =>
      widget.onRowTap != null && (widget.canOpen?.call(row) ?? true);

  /// The page [row] opens, where it opens one.
  Uri? _uriOf(T row) => _opens(row) ? widget.rowUri?.call(row) : null;

  void _activateHeader(int col) {
    if (_isSelectionColumn(col)) {
      if (widget.rows.isNotEmpty) _ticks.setAll(!_allSelected);
    } else {
      _cycleSort(_cols[col]);
    }
  }

  bool _space(_Cell at) {
    if (at.row == 0) {
      _activateHeader(at.col);
      return true;
    }
    final index = _indexAt(at.row);
    if (!_selectable || index == null) return false;
    _ticks.press(widget.rows[index]);
    return true;
  }

  // ── inline editing ──

  bool _isEditable(int index, int col) =>
      index >= 0 &&
      index < _rowCount &&
      col >= 0 &&
      col < _cols.length &&
      !_isSelectionColumn(col) &&
      _cols[col].editable;

  /// Opens the editor on data row [index], column [col]; false when that
  /// cell doesn't edit.
  bool _startEdit(int index, int col) {
    if (!_isEditable(index, col)) return false;
    _session?.cancel();
    final column = _cols[col];
    late final EditSession session;
    session = EditSession(
      label: column.label,
      onEnd: (_) => _onEditEnd(session),
    );
    setState(() {
      _session = session;
      _editing = (row: _keyOf(widget.rows[index]), col: column.key);
    });
    _moveTo(_gridRows[index], col);
    return true;
  }

  void _onEditEnd(EditSession session) {
    if (!mounted || _session != session) return;
    setState(() {
      _session = null;
      _editing = null;
    });
    // The editor held focus: hand it back to its cell.
    if (_grid.hasFocus) _grid.requestFocus();
  }

  /// Tab in an editor: commit, then edit the next editable cell in reading
  /// order ([forward]) or the previous one.
  void _editTab(bool forward) {
    _pointerFocus = false;
    final at = _signals.cursor;
    final index = at == null ? null : _indexAt(at.row);
    final session = _session;
    if (index == null || session == null || !session.commit()) return;
    final width = _cols.length;
    final step = forward ? 1 : -1;
    final end = _rowCount * width;
    for (var i = index * width + at!.col + step; i >= 0 && i < end; i += step) {
      if (_startEdit(i ~/ width, i % width)) return;
    }
  }

  // ── build ──

  @override
  Widget build(BuildContext context) {
    assert(() {
      var unpinned = false;
      for (final c in widget.columns) {
        if (!c.pinned) {
          unpinned = true;
        } else if (unpinned) {
          return false;
        }
      }
      return true;
    }(), 'Pinned columns must lead: list every pinned TableColumn first.');
    assert(
      widget.rowDetail == null || !widget.columns.any((c) => c.pinned),
      'A row\'s detail spans every column, and a cell cannot span pinned and '
      'scrolling ones: a table with rowDetail pins no column.',
    );
    assert(
      widget.rowKey != null ||
          (!_selectable &&
              !widget.columns.any((c) => c.editable) &&
              widget.rowDetail == null),
      'Selection, inline editing and row details need a rowKey (under a '
      'Collection, CollectionController(rowKey:)): without one, a refetch of '
      'fresh objects drops the checks, moves an open editor and closes the '
      'details\' controls.',
    );

    final metrics = context.tableMetrics;
    final columnsBefore = _cols;
    _cols = _columnsFor(metrics);
    _followColumn(columnsBefore);
    // New groups or details may stand where the focused cell was: it moves
    // on to the row a group heads, and onto a detail as a whole.
    if (_signals.cursor case final cursor?
        when _cols.isNotEmpty &&
            (_groups.containsKey(cursor.row) ||
                _details.containsKey(cursor.row) &&
                    cursor.col != _detailColumn)) {
      if (_details.containsKey(cursor.row)) _detailCol = cursor.col;
      _signals.cursor = _within(cursor.row, cursor.col);
    }
    // Taller by as much as the text grows at a large text size.
    _rowHeight =
        (widget.rowHeight ?? metrics.rowHeight(widget.density)) +
        textGrowthOf(context, context.type.body);
    _headerHeight =
        (widget.headerHeight ?? metrics.headerHeight) +
        textGrowthOf(context, metrics.headerStyleOf(context.type));
    _groupHeight =
        (lineHeightOf(context, context.type.caption) + 2 * metrics.cellPaddingY)
            .ceilToDouble();
    if (widget._sliver) {
      return Focus(
        focusNode: _grid,
        onKeyEvent: _onKey,
        includeSemantics: false,
        child: _cols.isEmpty
            ? const SliverToBoxAdapter(child: SizedBox.shrink())
            : _sliverTable(context),
      );
    }
    if (_cols.isEmpty) return const SizedBox.shrink();

    return Focus(
      focusNode: _grid,
      onKeyEvent: _onKey,
      includeSemantics: false,
      child: Listener(
        onPointerDown: _onPointerDown,
        child: LayoutBuilder(
          builder: (context, constraints) => DelayedLoading(
            loading: widget.loading,
            builder: (context, showLoading) =>
                _body(context, constraints, showLoading),
          ),
        ),
      ),
    );
  }

  Widget _body(
    BuildContext context,
    BoxConstraints constraints,
    bool showLoading,
  ) {
    final colors = context.colors;
    final rows = widget.rows;
    _stale = showLoading && _rowCount > 0;
    _signals.home = _home;
    _available = constraints.maxWidth;
    _widths = _layoutWidths(_cols, constraints.maxWidth);
    final declaredPinned = _cols.takeWhile((c) => c.pinned).length;
    final pinnedWidth = _widths.take(declaredPinned).fold(0.0, (a, w) => a + w);
    // Frozen columns that would take most of a narrow viewport scroll away
    // with the rest instead.
    _pinnedCount = pinnedWidth > constraints.maxWidth / 2 ? 0 : declaredPinned;

    final Widget? overlay;
    if (widget.error != null) {
      overlay = widget.error!;
    } else if (rows.isEmpty && !widget.loading) {
      overlay = widget.filtered
          ? NoResultsState(onClearFilters: widget.onClearFilters)
          : (widget.empty ??
                EmptyState(title: context.adminL10n.collection.nothingHereYet));
    } else {
      overlay = null;
    }
    final skeleton =
        widget.error == null && rows.isEmpty && widget.loading && showLoading;
    final shrinkWrap = widget.shrinkWrap;
    final bodyRows = !skeleton
        ? _lineCount
        : shrinkWrap
        ? _shrinkWrapSkeletonRows
        : ((constraints.maxHeight - _headerHeight) / _rowHeight).ceil().clamp(
            1,
            50,
          );
    final fits = _fits && !skeleton;
    _extents.configure(
      header: _headerHeight,
      rows: [
        for (var row = 1; row <= bodyRows; row++)
          skeleton
              ? _rowHeight
              : _groups.containsKey(row)
              ? _groupHeight
              : fits || _details.containsKey(row)
              ? null
              : _rowHeight,
      ],
      details: skeleton
          ? const {}
          : {
              for (final MapEntry(key: row, value: detail) in _details.entries)
                row: _keys[detail.index],
            },
      minimum: _rowHeight,
      padding: context.tableMetrics.cellPaddingY,
    );
    _startFrom(constraints);
    final contentHeight = math.min(constraints.maxHeight, _extents.total);

    Widget table = _table(context, bodyRows, skeleton: skeleton, fits: fits);
    if (skeleton) table = SkeletonGroup(child: table);
    final hasRowMenu = widget.rowMenu != null;
    if (!hasRowMenu) _rowMenu = null;

    table = NotificationListener<Notification>(
      onNotification: _onScrollNotification,
      child: table,
    );
    return Stack(
      children: [
        // Shrink-wrapped, the grid is as tall as its header and rows, which
        // it measures as it lays them out, and the stack as tall as the
        // grid, or the header over the empty or error body.
        if (shrinkWrap) table else Positioned.fill(child: table),
        if (hasRowMenu)
          // The row menu's anchor lies over the grid, which keeps its
          // pointers and its keys: the menu opens at a point on it.
          Positioned.fill(
            child: Menu.region(
              entries: _menuEntries,
              returnFocus: () => _grid,
              gap: 2,
              onOpenChanged: _onRowMenuOpenChanged,
              builder: (context, controller) {
                _rowMenu = controller;
                return const SizedBox.expand();
              },
            ),
          ),
        if (overlay != null && shrinkWrap)
          Padding(
            padding: EdgeInsets.only(top: _headerHeight),
            child: _BodyOverlay(shrinkWrap: true, child: overlay),
          )
        else if (overlay != null)
          Positioned(
            top: _headerHeight,
            left: 0,
            right: 0,
            bottom: 0,
            child: _BodyOverlay(child: overlay),
          ),
        if (showLoading && _rowCount > 0)
          // Dims the rows, not the header, and keeps them from taking taps
          // until the new ones land.
          Positioned(
            top: _headerHeight,
            left: 0,
            right: 0,
            bottom: 0,
            // token-literal: the veil over stale rows
            child: ColoredBox(color: colors.surface.withValues(alpha: 0.45)),
          ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: shrinkWrap && overlay == null ? null : contentHeight,
          bottom: shrinkWrap && overlay == null ? 0 : null,
          child: _ScrollEdges(
            edges: _signals.edges,
            pinnedWidth: _pinnedCount == 0 ? 0 : pinnedWidth,
          ),
        ),
        if (showLoading)
          const Positioned(top: 0, left: 0, right: 0, child: TopProgressBar()),
      ],
    );
  }

  bool _onScrollNotification(Notification notification) {
    final metrics = switch (notification) {
      ScrollMetricsNotification(:final metrics) => metrics,
      ScrollNotification(:final metrics) => metrics,
      _ => null,
    };
    if (metrics == null || metrics.axis != Axis.horizontal) return false;
    final edges = (
      scrolled: metrics.pixels > metrics.minScrollExtent + 0.5,
      more: metrics.pixels < metrics.maxScrollExtent - 0.5,
    );
    if (edges == _signals.edges.value) return false;
    void apply() {
      if (mounted) _signals.edges.value = edges;
    }

    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => apply());
    } else {
      apply();
    }
    return false;
  }

  /// What builds a table's cells: the grid's, and a sliver table's rows'.
  /// A cell that fits its content reports its height to [sink], or, with
  /// none, to the row it lies in.
  _CellKit _cellKit(
    BuildContext context, {
    required bool skeleton,
    required bool fits,
    required _FitSink? sink,
  }) {
    final colors = context.colors;
    final rows = widget.rows;
    final widths = _widths;
    final metrics = context.tableMetrics;
    final strings = context.adminL10n.collection;

    Color fill(int index) {
      if (skeleton) {
        return widget.striped && index.isOdd
            ? colors.tableRowStripe
            : colors.surface;
      }
      final row = rows[index];
      if (_isOpen(row) || (_selectable && _isSelected(row))) {
        return colors.tableRowSelected;
      }
      return widget.rowFill?.call(row) ??
          (widget.striped && index.isOdd
              ? colors.tableRowStripe
              : colors.surface);
    }

    Color? accentOf(int index) =>
        skeleton ? null : widget.rowAccent?.call(rows[index]);

    // Where the columns lie, for the details: from the first column's
    // start, which is the detail's.
    final TableColumnGeometry? geometry;
    if (_details.isEmpty || skeleton) {
      geometry = null;
    } else {
      final columns = <String, ({double start, double width})>{};
      var start = 0.0;
      for (var c = _detailColumn; c < _cols.length; c++) {
        columns[_cols[c].key] = (start: start, width: widths[c]);
        start += widths[c];
      }
      geometry = TableColumnGeometry(
        columns,
        width: start,
        cellPadding: metrics.cellPaddingX,
      );
    }

    final editing = _editing;
    final session = _session;
    // The open editor is keyed by its session, so it keeps its state — the
    // draft, the focus — when a sort or a refresh moves its record.
    Key? keyOf(TableVicinity v) {
      if (skeleton) return null;
      // A detail follows its record too, with whatever state it holds.
      if (_details[v.row] case final detail?) {
        // The grid builds a merged cell at the first of its columns in
        // sight, which scrolling sideways moves.
        return v.column >= _detailColumn
            ? ValueKey((_DetailCell, _keyOf(rows[detail.index])))
            : null;
      }
      final index = _indexAt(v.row);
      if (session == null || editing == null || index == null) {
        return null;
      }
      final match =
          _keyOf(rows[index]) == editing.row &&
          _cols[v.column].key == editing.col;
      return match ? ObjectKey(session) : null;
    }

    // A cell's content sits as its column aligns it; in a row that fits its
    // content, it is measured, and aligned between the row's paddings.
    Widget place(TableVicinity v, AlignmentGeometry align, Widget child) => fits
        ? _FitCell(
            extents: sink,
            cell: (row: v.row, col: v.column),
            alignment: align,
            child: child,
          )
        : Align(alignment: align, child: child);

    Widget cellContent(BuildContext context, TableVicinity v) {
      if (v.row == 0) return _headerCell(context, v.column);
      final col = _cols[v.column];
      final align = col._alignment;
      final padding = EdgeInsets.symmetric(horizontal: metrics.cellPaddingX);
      if (skeleton) {
        return _SkeletonCell(
          padding: padding,
          align: align,
          check: _isSelectionColumn(v.column),
          fraction: const [0.72, 0.5, 0.84, 0.6][(v.row + v.column) % 4],
        );
      }
      final index = _indexAt(v.row)!;
      final row = rows[index];
      final key = _keyOf(row);
      final accent = v.column == 0 ? accentOf(index) : null;
      if (session != null && keyOf(v) != null) {
        final editor = _EditorCell(
          session: session,
          padding: EdgeInsets.symmetric(
            horizontal: math.max(
              AdminSpacing.xs,
              metrics.cellPaddingX - context.sizes.fieldPaddingX,
            ),
          ),
          onKeyboard: () => _pointerFocus = false,
          onTapOutside: () => _pointerFocus = true,
          onTab: _editTab,
          child: place(v, align, col.editBuilder!(row, session)),
        );
        // In a Stack with or without the edge, so the editor keeps its
        // state as the row's accent comes and goes.
        return Stack(
          fit: StackFit.expand,
          children: [
            editor,
            if (accent != null) _AccentEdge(color: accent),
          ],
        );
      }

      final selectionColumn = _isSelectionColumn(v.column);
      final selected = _selectable && _selectedKeys.contains(key);
      final Widget content;
      if (selectionColumn) {
        content = place(
          v,
          Alignment.center,
          Check(
            value: selected,
            onChanged: (_) => _ticks.press(row),
            semanticLabel: strings.selectRow(index + 1),
          ),
        );
      } else {
        final base = context.type.body;
        final parent = DefaultTextStyle.of(context);
        content = SelectedCell(
          row: (_signals, key),
          column: v.column,
          child: Padding(
            padding: padding,
            child: place(
              v,
              align,
              // Cells default to the primary body style; the Material
              // textTheme's bodyColor is the muted grey, which reads too
              // light for row text. A cell can still override it.
              // One line, as the row is: a long value ellipsizes rather
              // than wraps into a second line the row would clip. A row
              // that fits its content grows with the lines instead, whatever
              // an ancestor says.
              DefaultTextStyle(
                style: parent.style.merge(
                  col.numeric
                      ? base.copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        )
                      : base,
                ),
                textAlign: parent.textAlign,
                maxLines: fits ? null : 1,
                softWrap: fits,
                overflow: fits ? TextOverflow.clip : TextOverflow.ellipsis,
                textWidthBasis: parent.textWidthBasis,
                textHeightBehavior: parent.textHeightBehavior,
                child: col.cellBuilder == null
                    ? col.cell!(row)
                    : Builder(
                        builder: (context) => col.buildCell(context, row),
                      ),
              ),
            ),
          ),
        );
      }
      // The whole selection cell toggles the row, not only its box; the
      // box itself stays the one checkbox assistive technology sees.
      final opens = _opens(row);
      final onTap = selectionColumn
          ? () => _ticks.press(row)
          : opens
          ? () => _open(row, keyboard: false)
          : null;
      final cell = (row: v.row, col: v.column);
      return _BodyCell(
        signals: _signals,
        registry: _bodyCells,
        cell: cell,
        content: (key, col.key),
        selected: selected || _isOpen(row),
        open: _isOpen(row),
        accent: accent,
        // A row whose detail is open has no rule under it.
        ruled: !_details.containsKey(v.row + 1),
        onPointerDown: () => _pointAt(cell),
        onContextMenu: widget.rowMenu == null
            ? null
            : (position) => _openRowMenu(index, position: position),
        hasContextMenu: () => _hasRowMenu(index),
        onTap: onTap,
        uri: selectionColumn ? null : _uriOf(row),
        // With a row tap, only when asked for: the tap then waits out a
        // double.
        onDoubleTap:
            col.editable &&
                (!opens || widget.editTrigger == TableEditTrigger.doubleTap)
            ? () => _startEdit(index, v.column)
            : null,
        // The row's open action is announced once, on its first cell.
        tapSemantics: v.column == (_selectable ? 1 : 0),
        child: content,
      );
    }

    TableViewCell cellAt(BuildContext context, TableVicinity v) {
      final group = skeleton ? null : _groups[v.row];
      if (group != null) return _groupCell(v, group);
      final detail = skeleton ? null : _details[v.row];
      if (detail != null) {
        final first = _detailColumn;
        final accent = detail.detail.accent ? accentOf(detail.index) : null;
        if (v.column < first) {
          // The selection column's cell beside the detail, which the
          // table pins: it carries the edge.
          return TableViewCell(
            child: accent == null
                ? const SizedBox.shrink()
                : Stack(children: [_AccentEdge(color: accent)]),
          );
        }
        final cell = (row: v.row, col: first);
        return TableViewCell(
          columnMergeStart: first,
          columnMergeSpan: _cols.length - first,
          child: _GridCell(
            signals: _signals,
            cell: cell,
            onFocus: _focusCell,
            child: _DetailCell(
              signals: _signals,
              registry: _detailCells,
              cell: cell,
              onPointerDown: () => _pointAt(cell),
              accent: first == 0 ? accent : null,
              child: _FitCell(
                extents: sink,
                cell: cell,
                alignment: AlignmentDirectional.topStart,
                bare: true,
                child: Builder(
                  builder: (context) =>
                      detail.detail.builder(context, geometry!),
                ),
              ),
            ),
          ),
        );
      }
      final cell = (row: v.row, col: v.column);
      final index = skeleton ? null : _indexAt(v.row);
      final content = cellContent(context, v);
      return TableViewCell(
        child: _GridCell(
          signals: _signals,
          cell: cell,
          onFocus: _focusCell,
          child: index == null
              ? content
              : KeyedSubtree(
                  key: ValueKey(_renewalOf(cell, rows[index])),
                  child: content,
                ),
        ),
      );
    }

    return (fill: fill, accentOf: accentOf, keyOf: keyOf, cellAt: cellAt);
  }

  Widget _table(
    BuildContext context,
    int bodyRows, {
    required bool skeleton,
    required bool fits,
  }) {
    final colors = context.colors;
    final widths = _widths;
    final metrics = context.tableMetrics;
    final kit = _cellKit(
      context,
      skeleton: skeleton,
      fits: fits,
      sink: _extents,
    );
    final fill = kit.fill;

    return _GridView(
      verticalDetails: ScrollableDetails.vertical(controller: _vertical),
      // Reversed right to left, so the first and the pinned columns sit on
      // the right and the rest scroll in from the left.
      horizontalDetails: ScrollableDetails.horizontal(
        controller: _horizontal,
        reverse: Directionality.of(context) == TextDirection.rtl,
      ),
      delegate: _KeyedCellDelegate(
        keyOf: kit.keyOf,
        pinnedRowCount: 1,
        pinnedColumnCount: _pinnedCount,
        columnCount: _cols.length,
        rowCount: bodyRows + 1,
        columnBuilder: (i) =>
            TableSpan(extent: FixedTableSpanExtent(widths[i])),
        rowBuilder: (i) {
          if (i == 0) {
            return TableSpan(
              extent: FixedTableSpanExtent(_headerHeight),
              backgroundDecoration: TableSpanDecoration(
                color: metrics.headerFillOf(colors),
                border: TableSpanBorder(
                  trailing: BorderSide(color: metrics.headerRuleOf(colors)),
                ),
              ),
            );
          }
          final extent = _extents.spanExtent(i);
          if (!skeleton && _groups.containsKey(i)) {
            return TableSpan(
              extent: extent,
              backgroundDecoration: switch (widget.groupStyle) {
                TableGroupStyle.band => TableSpanDecoration(
                  color: colors.surfaceMuted,
                  border: TableSpanBorder(
                    trailing: BorderSide(color: metrics.rowRuleOf(colors)),
                  ),
                ),
                TableGroupStyle.rule => TableSpanDecoration(
                  color: colors.surface,
                ),
              },
            );
          }
          final detail = skeleton ? null : _details[i];
          final rule = TableSpanBorder(
            trailing: BorderSide(color: metrics.rowRuleOf(colors)),
          );
          if (detail != null) {
            return TableSpan(
              extent: extent,
              backgroundDecoration: TableSpanDecoration(
                color: detail.detail.fill ?? fill(detail.index),
                border: rule,
              ),
            );
          }
          return TableSpan(
            extent: extent,
            // Guarded: the mouse tracker can deliver a hover callback in the
            // frame after this table is disposed (a row tap navigates away).
            onEnter: skeleton
                ? null
                : (_) {
                    if (mounted) _signals.hoveredRow = i;
                  },
            onExit: skeleton
                ? null
                : (_) {
                    if (mounted && _signals.hoveredRow == i) {
                      _signals.hoveredRow = null;
                    }
                  },
            backgroundDecoration: TableSpanDecoration(
              color: fill(skeleton ? i - 1 : _indexAt(i)!),
              // A row and its open detail read as one.
              border: !skeleton && _details.containsKey(i + 1) ? null : rule,
            ),
          );
        },
        cellBuilder: kit.cellAt,
      ),
      extents: widget.shrinkWrap ? _extents : null,
      everyCell: fits,
    );
  }

  /// The cell of a group's row at [v]. The row is one cell, or two where
  /// pinned columns part it, since a cell spans one side of that edge only;
  /// the label lies in the one that holds the first column after the
  /// checkboxes, and lines up with that column's content.
  TableViewCell _groupCell(TableVicinity v, String label) {
    final count = _cols.length;
    final pinned = _pinnedCount;
    final split = pinned > 0 && pinned < count;
    final start = split && v.column >= pinned ? pinned : 0;
    final end = split && v.column < pinned ? pinned : count;
    final first = _selectable ? 1 : 0;
    final labelStart = split && pinned <= first ? pinned : 0;
    final Widget child;
    if (start == labelStart) {
      var indent = 0.0;
      for (var c = start; c < first; c++) {
        indent += _widths[c];
      }
      child = _GridCell(
        signals: _signals,
        cell: (row: v.row, col: start),
        onFocus: _focusCell,
        child: _GroupRow(
          label: label,
          style: widget.groupStyle,
          indent: indent,
        ),
      );
    } else {
      // The rest of the row: a rule runs on past the label, and nothing
      // comes before it.
      child = ExcludeSemantics(
        child: _GroupRow(
          style: widget.groupStyle,
          continues: start > labelStart,
        ),
      );
    }
    return TableViewCell(
      columnMergeStart: start,
      columnMergeSpan: end - start,
      child: child,
    );
  }

  Widget _headerCell(BuildContext context, int index) {
    final col = _cols[index];
    final metrics = context.tableMetrics;
    final strings = context.adminL10n.collection;
    void pointAt() => _pointAt((row: 0, col: index));

    if (_isSelectionColumn(index)) {
      // Partial or empty → select all; all → clear (Gmail-style).
      final toggleAll = widget.rows.isEmpty
          ? null
          : () => _ticks.setAll(!_allSelected);
      return _HeaderShell(
        signals: _signals,
        col: index,
        onPointerDown: pointAt,
        // The whole cell is the target; the box inside is the checkbox
        // assistive technology announces.
        child: CursorRegion(
          cursor: toggleAll == null
              ? MouseCursor.defer
              : SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: toggleAll,
            child: Center(
              child: Check(
                value: _allSelected,
                indeterminate: _someSelected,
                onChanged: toggleAll == null ? null : (_) => toggleAll(),
                semanticLabel: strings.selectAllOnPage,
              ),
            ),
          ),
        ),
      );
    }

    final resizable = _resizable && col.resizable;
    final canSort = col.sortable && widget.onSort != null;
    final active = col.sortable && widget.sort?.key == col.sortKey;
    final canHide = col.hideable && widget.onHideColumn != null;
    final onPin = widget.onPinColumn;
    final onManage = widget.onManageColumns;
    final columnEntries = resizable || canHide || onPin != null;
    final entries = <MenuEntry>[
      if (canSort) ...[
        MenuItem(
          strings.sortAscending,
          icon: context.icons.sortAscending,
          onSelect: () => widget.onSort!(col.sortKey!, true),
        ),
        MenuItem(
          strings.sortDescending,
          icon: context.icons.sortDescending,
          onSelect: () => widget.onSort!(col.sortKey!, false),
        ),
        if (widget.onClearSort != null)
          MenuItem(
            strings.clearSort,
            icon: context.icons.close,
            onSelect: active ? widget.onClearSort : null,
          ),
      ],
      if (canSort && columnEntries) const MenuDivider(),
      if (onPin != null)
        MenuItem(
          col.pinned ? strings.unpinColumn : strings.pinColumn,
          icon: col.pinned ? context.icons.pinned : context.icons.pin,
          onSelect: () => onPin(col.key, !col.pinned),
        ),
      if (resizable)
        MenuItem(
          strings.resetWidth,
          icon: context.icons.resetWidth,
          onSelect: _overrideWidth(col) == null
              ? null
              : () => _resetWidth(index),
        ),
      if (canHide)
        MenuItem(
          strings.hideColumn,
          icon: context.icons.hide,
          onSelect: () => widget.onHideColumn!(col.key),
        ),
      if (onManage != null) ...[
        if (canSort || columnEntries) const MenuDivider(),
        MenuItem(
          strings.manageColumns,
          icon: context.icons.columns,
          onSelect: onManage,
        ),
      ],
    ];

    _ResizeCallbacks grip(int column) => _ResizeCallbacks(
      column,
      onStart: _dragStart,
      onUpdate: _dragUpdate,
      onEnd: _dragEnd,
      onReset: _resetWidth,
    );
    // The previous column's boundary is shared with this cell, unless the
    // pinned edge parts the two.
    final previousResizable =
        _resizable &&
        index > 0 &&
        index != _pinnedCount &&
        _cols[index - 1].resizable &&
        !_isSelectionColumn(index - 1);

    return _HeaderShell(
      signals: _signals,
      col: index,
      onPointerDown: pointAt,
      trailingResize: resizable ? grip(index) : null,
      leadingResize: previousResizable ? grip(index - 1) : null,
      handleWidth: metrics.resizeHandleWidth,
      child: _HeaderCell(
        signals: _signals,
        col: index,
        label: col.label,
        // Across as its cells, and on the header's middle whatever their
        // vertical alignment.
        align: Alignment(
          col._alignment.resolve(Directionality.of(context)).x,
          0,
        ),
        sortable: col.sortable,
        active: active,
        ascending: widget.sort?.ascending ?? true,
        onSort: canSort ? () => _cycleSort(col) : null,
        menu: entries,
        coarse: _coarse,
        onMenu: (controller) {
          if (controller == null) {
            _menus.remove(index);
          } else {
            _menus[index] = controller;
          }
        },
      ),
    );
  }
}

/// Muted cell text — a date, a SKU, a secondary figure — in `foregroundMuted`
/// nudged to 4.5:1 on every fill a row can take: plain, striped and selected,
/// and each under the pointer. [style] defaults to `bodyMuted`.
TextStyle tableMutedStyle(BuildContext context, [TextStyle? style]) {
  final colors = context.colors;
  return (style ?? context.type.bodyMuted).copyWith(
    color: colors.readableOn(
      colors.foregroundMuted,
      surfaces: tableRowSurfaces(colors),
    ),
  );
}

/// The keyboard focus ring of a grid cell, drawn inside the cell so its
/// neighbours never cover it.
class const _CellRing() extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final spec = context.focus;
    final inset = spec.offset >= 0 ? spec.offset + spec.width : 0.0;
    return Positioned.fill(
      child: IgnorePointer(
        child: Padding(
          padding: EdgeInsets.all(inset),
          child: const FocusRing(focused: true, child: SizedBox.expand()),
        ),
      ),
    );
  }
}

/// Tracks whether [cell] is the grid's focused cell with its ring showing.
mixin _CursorWatch<W extends StatefulWidget> on State<W> {
  _Signals get signals;
  _Cell get cell;

  bool focused = false;

  /// The cell [watchCursor] watches, as it was then.
  (_Signals, _Cell)? _watched;

  void watchCursor() {
    final (signals, cell) = _watched = (this.signals, this.cell);
    signals.cells.add(cell, _syncCursor);
    focused = _isFocused;
  }

  void unwatchCursor() {
    if (_watched case (final signals, final cell)) {
      signals.cells.remove(cell, _syncCursor);
    }
    _watched = null;
  }

  bool get _isFocused => signals.ring && signals.cursor == cell;

  void _syncCursor() {
    final next = _isFocused;
    if (next != focused) setState(() => focused = next);
  }

  /// Watches [cell] after it changed.
  void resyncCursor() {
    unwatchCursor();
    watchCursor();
  }
}

/// A data cell: its content over the row's hover wash, under the focus ring.
/// Hover and focus are read from [signals], so only the cells whose state
/// changed rebuild — never [child].
class const _BodyCell({
  required final _Signals signals,
  required final Map<_Cell, _BodyCellState> registry,
  required final _Cell cell,

  /// The record and the column it shows, by their keys.
  required final (Object? record, String column) content,
  required final bool selected,

  /// Whether the row is the table's [CollectionTable.openRow], announced on
  /// the cell that carries [tapSemantics].
  required final bool open,

  /// The row's accent edge, drawn on the first cell.
  final Color? accent,

  /// Whether a rule lies under the row: the washes stop short of it.
  final bool ruled = true,
  required final VoidCallback onPointerDown,

  /// Opens the row's context menu at a global position: a right-click, or
  /// a finger's long press.
  required final ValueChanged<Offset>? onContextMenu,

  /// Whether the row has a menu for [onContextMenu] to open now.
  required final ValueGetter<bool> hasContextMenu,
  required final VoidCallback? onTap,
  required final VoidCallback? onDoubleTap,

  /// The page [onTap] opens.
  required final Uri? uri,
  required final bool tapSemantics,
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<_BodyCell> createState() => _BodyCellState();
}

class _BodyCellState extends State<_BodyCell> with _CursorWatch<_BodyCell> {
  /// Holds the cell's own controls; [enter] reaches them.
  final _scope = FocusNode(
    debugLabel: 'CollectionTable cell',
    canRequestFocus: false,
    skipTraversal: true,
  );

  bool _hovered = false;

  /// Whether the row's context menu is open: the row is then drawn as a
  /// selected one.
  bool _menuOpen = false;

  @override
  _Signals get signals => widget.signals;

  @override
  _Cell get cell => widget.cell;

  @override
  void initState() {
    super.initState();
    widget.registry[cell] = this;
    signals.rows.add(cell.row, _syncRow);
    _hovered = signals.hoveredRow == cell.row;
    _menuOpen = signals.menuRow == cell.row;
    watchCursor();
  }

  @override
  void didUpdateWidget(_BodyCell old) {
    super.didUpdateWidget(old);
    if (old.cell != cell) {
      if (identical(old.registry[old.cell], this)) {
        old.registry.remove(old.cell);
      }
      widget.registry[cell] = this;
      old.signals.rows.remove(old.cell.row, _syncRow);
      signals.rows.add(cell.row, _syncRow);
      _hovered = signals.hoveredRow == cell.row;
      _menuOpen = signals.menuRow == cell.row;
      resyncCursor();
    }
  }

  @override
  void dispose() {
    if (identical(widget.registry[cell], this)) widget.registry.remove(cell);
    signals.rows.remove(cell.row, _syncRow);
    unwatchCursor();
    _scope.dispose();
    super.dispose();
  }

  void _syncRow() {
    final hovered = signals.hoveredRow == cell.row;
    final menuOpen = signals.menuRow == cell.row;
    if (hovered == _hovered && menuOpen == _menuOpen) return;
    setState(() {
      _hovered = hovered;
      _menuOpen = menuOpen;
    });
  }

  /// Whether focus is on one of the cell's controls.
  bool get hasFocus => _scope.hasFocus;

  /// The cell's controls.
  List<FocusNode> get controls => [
    for (final node in _scope.descendants)
      if (node.canRequestFocus && node.context != null) node,
  ];

  /// Moves focus to the cell's first control, or the one [at] among them;
  /// false when it has none.
  bool enter([int at = 0]) {
    final controls = this.controls;
    if (at >= controls.length) return false;
    controls[at].requestFocus();
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    // A row whose menu is open reads as a selected one.
    final marked = widget.selected || _menuOpen;
    // Laid over the row's fill, short of its trailing rule.
    final rule = widget.ruled ? 1.0 : 0.0;
    final accent = widget.accent;
    Widget child = Stack(
      fit: StackFit.expand,
      children: [
        if (_menuOpen && !widget.selected)
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            bottom: rule,
            child: ColoredBox(color: colors.tableRowSelected),
          ),
        if (_hovered)
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            bottom: rule,
            child: ColoredBox(
              color: marked
                  ? colors.tableRowSelectedHover
                  : colors.tableRowHover,
            ),
          ),
        Focus(focusNode: _scope, includeSemantics: false, child: widget.child),
        if (accent != null) _AccentEdge(color: accent),
        if (focused) const _CellRing(),
      ],
    );
    if (widget.onTap != null || widget.onDoubleTap != null) {
      // A cell edited on a double tap takes no selection either (a double
      // click there would select a word instead), under the arrow, as a
      // spreadsheet's cells.
      final uri = widget.uri;
      final content = child;
      Widget detector(VoidCallback? onTap) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: uri != null || !widget.tapSemantics,
        onTap: onTap,
        onDoubleTap: widget.onDoubleTap,
        child: content,
      );
      child = CursorRegion(
        cursor: widget.onTap != null
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        child: uri == null
            ? detector(widget.onTap)
            : BrowserLink(uri: uri, onTap: widget.onTap, builder: detector),
      );
      if (uri != null && widget.tapSemantics) {
        final link = linkSemanticsOf(uri, widget.onTap);
        child = Semantics(
          container: true,
          link: true,
          linkUrl: link.url,
          identifier: link.identifier,
          onTap: link.onTap,
          child: child,
        );
      }
    }
    if (widget.onContextMenu != null) {
      child = MenuPress(
        onOpen: widget.onContextMenu,
        opens: widget.hasContextMenu,
        child: child,
      );
    }
    if (widget.tapSemantics) {
      child = Semantics(selected: widget.open ? true : null, child: child);
    }
    return Listener(onPointerDown: (_) => widget.onPointerDown(), child: child);
  }
}

/// A row's accent edge: a strip down the leading edge of the cell it is
/// laid over, which takes no pointer.
class const _AccentEdge({required final Color color}) extends StatelessWidget {
  /// As wide in every theme: a mark, not a theme's rule.
  static const _width = 3.0;

  @override
  Widget build(BuildContext context) => PositionedDirectional(
    start: 0,
    top: 0,
    bottom: 0,
    width: _width,
    child: IgnorePointer(child: ColoredBox(color: color)),
  );
}

/// A row's detail: its content, the row's accent edge and, while the
/// keyboard is on it, the focus ring around it. Its content keeps its own
/// pointers: a pointer landing on it only moves the focused cell there.
class const _DetailCell({
  required final _Signals signals,
  required final Map<int, _DetailCellState> registry,
  required final _Cell cell,
  required final VoidCallback onPointerDown,
  required final Color? accent,
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<_DetailCell> createState() => _DetailCellState();
}

class _DetailCellState extends State<_DetailCell>
    with _CursorWatch<_DetailCell> {
  /// Holds the detail's controls; [enter] reaches them.
  final _scope = FocusNode(
    debugLabel: 'CollectionTable detail',
    canRequestFocus: false,
    skipTraversal: true,
  );

  @override
  _Signals get signals => widget.signals;

  @override
  _Cell get cell => widget.cell;

  @override
  void initState() {
    super.initState();
    widget.registry[cell.row] = this;
    watchCursor();
  }

  @override
  void didUpdateWidget(_DetailCell old) {
    super.didUpdateWidget(old);
    if (old.cell != cell) {
      if (identical(old.registry[old.cell.row], this)) {
        old.registry.remove(old.cell.row);
      }
      widget.registry[cell.row] = this;
      resyncCursor();
    }
  }

  @override
  void dispose() {
    if (identical(widget.registry[cell.row], this)) {
      widget.registry.remove(cell.row);
    }
    unwatchCursor();
    _scope.dispose();
    super.dispose();
  }

  /// Whether focus is on one of the detail's controls.
  bool get hasFocus => _scope.hasFocus;

  /// The detail's controls, in the order Tab takes through them: reading
  /// order, a page's own. The grid keeps its cells' controls out of the
  /// page's traversal, so the detail orders its own.
  List<FocusNode> get _controls => ReadingOrderTraversalPolicy.sort([
    for (final node in _scope.descendants)
      if (node is! FocusScopeNode &&
          node.canRequestFocus &&
          node.context != null &&
          node.ancestors
              .takeWhile((n) => n != _scope)
              .every((n) => n.descendantsAreTraversable))
        node,
  ]).toList();

  /// Moves focus to the first control in the detail; false when it has
  /// none.
  bool enter() {
    final controls = _controls;
    if (controls.isEmpty) return false;
    _focus(controls.first, forward: true);
    return true;
  }

  /// Moves focus from the focused control to the next one, or to the one
  /// before it unless [forward]; false past the last or the first.
  bool step({required bool forward}) {
    final controls = _controls;
    var at = -1;
    for (
      var node = FocusManager.instance.primaryFocus;
      node != null && node != _scope && at < 0;
      node = node.parent
    ) {
      at = controls.indexOf(node);
    }
    if (at < 0) return false;
    final next = at + (forward ? 1 : -1);
    if (next < 0 || next >= controls.length) return false;
    _focus(controls[next], forward: forward);
    return true;
  }

  void _focus(FocusNode node, {required bool forward}) {
    node.requestFocus();
    Scrollable.ensureVisible(
      node.context!,
      alignmentPolicy: forward
          ? ScrollPositionAlignmentPolicy.keepVisibleAtEnd
          : ScrollPositionAlignmentPolicy.keepVisibleAtStart,
    );
  }

  @override
  Widget build(BuildContext context) {
    final accent = widget.accent;
    return Listener(
      onPointerDown: (_) => widget.onPointerDown(),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Focus(
            focusNode: _scope,
            includeSemantics: false,
            child: widget.child,
          ),
          if (accent != null) _AccentEdge(color: accent),
          if (focused) const _CellRing(),
        ],
      ),
    );
  }
}

/// What a group's row draws: its [label], as a heading, on its band or
/// before its rule. Without one, the rest of the row: the rule running on
/// where it [continues], or nothing.
class const _GroupRow({
  final String? label,
  required final TableGroupStyle style,

  /// Room before the label: the checkbox column, which it does not line up
  /// with.
  final double indent = 0,
  final bool continues = false,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final type = context.type;
    final padX = context.tableMetrics.cellPaddingX;
    final rule = SizedBox(
      width: double.infinity,
      height: 1,
      child: ColoredBox(color: colors.border),
    );
    final label = this.label;
    if (label == null) {
      return continues && style == TableGroupStyle.rule
          ? Center(child: rule)
          : const SizedBox.shrink();
    }
    final band = style == TableGroupStyle.band;
    final text = Semantics(
      header: true,
      child: Text(
        label,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: band
            ? type
                  .weighted(type.caption, FontWeight.w600)
                  .copyWith(
                    color: colors.readableOn(
                      colors.foregroundSecondary,
                      surfaces: [colors.surfaceMuted],
                    ),
                  )
            : tableMutedStyle(context, type.caption),
      ),
    );
    return Padding(
      padding: EdgeInsetsDirectional.only(
        start: indent + padX,
        end: band ? padX : 0,
      ),
      child: band
          ? Align(alignment: AlignmentDirectional.centerStart, child: text)
          // The label takes the room it needs, and the rule all the rest:
          // a Flexible label would hold half the row's free room.
          : LayoutBuilder(
              builder: (context, constraints) => Row(
                children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: math.max(
                        0,
                        constraints.maxWidth - AdminSpacing.md,
                      ),
                    ),
                    child: text,
                  ),
                  const Gap(AdminSpacing.md),
                  Expanded(child: rule),
                ],
              ),
            ),
    );
  }
}

/// The open editor of a cell: routes Escape to cancel, Enter to commit and
/// Tab to the next editable cell, commits on a tap outside, and focuses the
/// editor's first control as it opens.
class const _EditorCell({
  required final EditSession session,
  required final EdgeInsets padding,
  required final VoidCallback onKeyboard,
  required final VoidCallback onTapOutside,
  required final ValueChanged<bool> onTab,
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<_EditorCell> createState() => _EditorCellState();
}

class _EditorCellState extends State<_EditorCell> {
  final _scope = FocusNode(
    debugLabel: 'CollectionTable editor',
    canRequestFocus: false,
    skipTraversal: true,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      for (final node in _scope.descendants) {
        if (node.canRequestFocus) {
          node.requestFocus();
          return;
        }
      }
    });
  }

  @override
  void dispose() {
    _scope.dispose();
    super.dispose();
  }

  /// Whether focus is in a popover the editor opened — a picker's list —
  /// which answers Enter itself.
  bool get _inNestedPopover {
    final focused = FocusManager.instance.primaryFocus?.context;
    return focused != null &&
        Popover.availableHeightOf(focused) != null &&
        Popover.availableHeightOf(context) == null;
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final session = widget.session;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.escape:
        widget.onKeyboard();
        session.cancel();
        return KeyEventResult.handled;
      case LogicalKeyboardKey.enter || LogicalKeyboardKey.numpadEnter
          when !HardwareKeyboard.instance.isShiftPressed && !_inNestedPopover:
        widget.onKeyboard();
        session.commit();
        return KeyEventResult.handled;
      case LogicalKeyboardKey.tab:
        widget.onTab(!HardwareKeyboard.instance.isShiftPressed);
        return KeyEventResult.handled;
      default:
        return KeyEventResult.ignored;
    }
  }

  @override
  Widget build(BuildContext context) {
    return TapRegion(
      onTapOutside: (_) {
        // A tap in a picker the editor opened is the editor's own: the pick
        // lands on its tap-up, after this.
        if (Popover.isOpenWithin(context)) return;
        widget.onTapOutside();
        widget.session.commit();
      },
      child: Focus(
        focusNode: _scope,
        onKeyEvent: _onKey,
        includeSemantics: false,
        child: Padding(padding: widget.padding, child: widget.child),
      ),
    );
  }
}

/// A placeholder cell of a first load: a pulsing bar, or a box in the
/// checkbox column.
class const _SkeletonCell({
  required final EdgeInsets padding,
  required final AlignmentGeometry align,
  required final bool check,
  required final double fraction,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    if (check) {
      final size = context.selectionStyle.checkSize;
      return Center(
        child: Skeleton(
          width: size,
          height: size,
          borderRadius: BorderRadius.circular(context.radii.radiusCheck),
        ),
      );
    }
    return Padding(
      padding: padding,
      child: LayoutBuilder(
        builder: (context, box) => Align(
          alignment: align,
          child: Skeleton(
            width: math.min(box.maxWidth * fraction, 160),
            height: 12,
          ),
        ),
      ),
    );
  }
}

/// An empty or error body under the header: centred in the body, and
/// scrolling when the body is shorter than it. Shrink-wrapped, the body is
/// as tall as it.
class const _BodyOverlay({
  required final Widget child,
  final bool shrinkWrap = false,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: shrinkWrap ? 0 : box.maxHeight,
            maxWidth: box.maxWidth,
          ),
          child: Center(child: child),
        ),
      ),
    );
  }
}

/// The horizontal scroll's edge cues: a rule and a soft shadow off the last
/// pinned column once content scrolls under it, and a shadow at the far edge
/// while more columns lie beyond it. Both follow the text direction, as the
/// columns do.
class const _ScrollEdges({
  required final ValueListenable<({bool scrolled, bool more})> edges,
  required final double pinnedWidth,
}) extends StatelessWidget {
  static const _shadowWidth = 8.0;

  /// The colour the edges' shadows start from.
  static Color shadeOf(AdminPalette colors) =>
      // token-literal: the pinned columns' scroll shadow
      colors.shadow.withValues(
        alpha: colors.brightness == Brightness.dark ? 0.4 : 0.1,
      );

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final shade = shadeOf(colors);
    Widget shadow({required bool fromStart}) => DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: fromStart
              ? AlignmentDirectional.centerStart
              : AlignmentDirectional.centerEnd,
          end: fromStart
              ? AlignmentDirectional.centerEnd
              : AlignmentDirectional.centerStart,
          colors: [shade, shade.withValues(alpha: 0)],
        ),
      ),
    );
    return IgnorePointer(
      child: ValueListenableBuilder(
        valueListenable: edges,
        builder: (context, edges, _) => Stack(
          children: [
            if (edges.scrolled && pinnedWidth > 0) ...[
              PositionedDirectional(
                start: pinnedWidth - 1,
                top: 0,
                bottom: 0,
                width: 1,
                child: ColoredBox(color: colors.border),
              ),
              PositionedDirectional(
                start: pinnedWidth,
                top: 0,
                bottom: 0,
                width: _shadowWidth,
                child: shadow(fromStart: true),
              ),
            ],
            if (edges.more)
              PositionedDirectional(
                end: 0,
                top: 0,
                bottom: 0,
                width: _shadowWidth,
                child: shadow(fromStart: false),
              ),
          ],
        ),
      ),
    );
  }
}

/// A column-edge drag, for the column at [index].
class const _ResizeCallbacks(
  final int index, {
  required final ValueChanged<int> onStart,
  required final void Function(int index, double delta) onUpdate,
  required final ValueChanged<int> onEnd,
  required final ValueChanged<int> onReset,
});

/// What every header cell shares: the pointer landing on it, the focus ring,
/// and the resize grips that straddle its edges — the trailing half of its
/// own boundary, and the leading half of the previous column's.
class const _HeaderShell({
  required final _Signals signals,
  required final int col,
  required final VoidCallback onPointerDown,
  final _ResizeCallbacks? trailingResize,
  final _ResizeCallbacks? leadingResize,
  final double handleWidth = 8,
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<_HeaderShell> createState() => _HeaderShellState();
}

class _HeaderShellState extends State<_HeaderShell>
    with _CursorWatch<_HeaderShell> {
  @override
  _Signals get signals => widget.signals;

  @override
  _Cell get cell => (row: 0, col: widget.col);

  @override
  void initState() {
    super.initState();
    watchCursor();
  }

  @override
  void didUpdateWidget(_HeaderShell old) {
    super.didUpdateWidget(old);
    if (old.col != widget.col) resyncCursor();
  }

  @override
  void dispose() {
    unwatchCursor();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final half = widget.handleWidth / 2;
    final trailing = widget.trailingResize;
    final leading = widget.leadingResize;
    return Listener(
      onPointerDown: (_) => widget.onPointerDown(),
      child: Stack(
        fit: StackFit.expand,
        children: [
          widget.child,
          if (trailing != null)
            PositionedDirectional(
              top: 0,
              bottom: 0,
              end: 0,
              width: half,
              child: _ResizeGrip(
                signals: signals,
                callbacks: trailing,
                drawsLine: true,
              ),
            ),
          if (leading != null)
            PositionedDirectional(
              top: 0,
              bottom: 0,
              start: 0,
              width: half,
              child: _ResizeGrip(
                signals: signals,
                callbacks: leading,
                drawsLine: false,
              ),
            ),
          if (focused) const _CellRing(),
        ],
      ),
    );
  }
}

/// One half of a column boundary's hit strip: the resize cursor, drag to
/// resize, double-click to reset, and — while either half is hovered or
/// dragged — a 1px primary hairline on the boundary. A drag toward the
/// column's end widens it: rightward, or leftward right to left.
class const _ResizeGrip({
  required final _Signals signals,
  required final _ResizeCallbacks callbacks,

  /// Whether this half draws the boundary's hairline: the trailing one,
  /// on its column's last pixel — its rightmost, or leftmost right to left.
  required final bool drawsLine,
}) extends StatefulWidget {
  @override
  State<_ResizeGrip> createState() => _ResizeGripState();
}

class _ResizeGripState extends State<_ResizeGrip> {
  bool _inside = false;
  bool _dragging = false;

  ValueNotifier<int?> get _resizing => widget.signals.resizing;
  int get _index => widget.callbacks.index;

  void _release() {
    if (!_inside && !_dragging && _resizing.value == _index) {
      _resizing.value = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final callbacks = widget.callbacks;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return MouseRegion(
      cursor: SystemMouseCursors.resizeColumn,
      onEnter: (_) {
        _inside = true;
        _resizing.value = _index;
      },
      onExit: (_) {
        _inside = false;
        if (mounted) _release();
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        // From the pointer's first move, so the edge tracks it exactly.
        dragStartBehavior: DragStartBehavior.down,
        onHorizontalDragStart: (_) {
          _dragging = true;
          callbacks.onStart(_index);
        },
        onHorizontalDragUpdate: (d) =>
            callbacks.onUpdate(_index, rtl ? -d.delta.dx : d.delta.dx),
        onHorizontalDragEnd: (_) {
          _dragging = false;
          callbacks.onEnd(_index);
          _release();
        },
        onHorizontalDragCancel: () {
          _dragging = false;
          _release();
        },
        onDoubleTap: () => callbacks.onReset(_index),
        child: !widget.drawsLine
            ? null
            : ValueListenableBuilder(
                valueListenable: _resizing,
                builder: (context, resizing, _) => Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: SizedBox(
                    width: 1,
                    height: double.infinity,
                    child: resizing == _index
                        ? ColoredBox(color: context.colors.primary)
                        : null,
                  ),
                ),
              ),
      ),
    );
  }
}

/// A header cell: the whole cell sorts ([onSort]), and a discreet ⋮ opens
/// the column menu. The ⋮ floats over the cell rather than taking a slot —
/// on the start side of an end-aligned column, so its label still lines up
/// with its values — and shows on hover, while its cell has keyboard focus
/// and while open. Start and end follow the text direction.
///
/// Nothing hovers on touch ([coarse]), so there the ⋮ shows for good, in a
/// slot at the cell's trailing edge where it can't be read as the next
/// column's — as long as the whole label and a sort arrow leave room for it.
/// Where they don't, the label wins: the ⋮ floats as it would for a mouse,
/// and a long press, or the header's "Column options" action for assistive
/// technology, opens the menu. Touch shows no idle sort arrow either.
class const _HeaderCell({
  required final _Signals signals,
  required final int col,
  required final String label,
  required final AlignmentGeometry align,
  required final bool sortable,
  required final bool active,
  required final bool ascending,
  required final VoidCallback? onSort,
  required final List<MenuEntry> menu,
  required final bool coarse,
  required final ValueChanged<PopoverController?> onMenu,
}) extends StatefulWidget {
  @override
  State<_HeaderCell> createState() => _HeaderCellState();
}

class _HeaderCellState extends State<_HeaderCell>
    with _CursorWatch<_HeaderCell> {
  /// The pointers a long press on the header opens the menu for.
  static final _pressKinds = {
    ...PointerDeviceKind.values.where(isCoarsePointer),
  };

  bool _hover = false;

  /// The column menu, once built.
  PopoverController? _menu;

  @override
  _Signals get signals => widget.signals;

  @override
  _Cell get cell => (row: 0, col: widget.col);

  @override
  void initState() {
    super.initState();
    watchCursor();
    PaintingBinding.instance.systemFonts.addListener(_onFontsChanged);
  }

  /// The label is measured, so a font that loads late measures it again.
  void _onFontsChanged() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(_HeaderCell old) {
    super.didUpdateWidget(old);
    if (old.col != widget.col) {
      old.onMenu(null);
      resyncCursor();
    }
  }

  @override
  void dispose() {
    PaintingBinding.instance.systemFonts.removeListener(_onFontsChanged);
    unwatchCursor();
    widget.onMenu(null);
    super.dispose();
  }

  void _openMenu() {
    final menu = _menu;
    if (menu != null && !menu.isOpen) menu.open();
  }

  /// The label with its sort state, as read aloud: "Price, sorted
  /// ascending".
  String _sortName(CollectionMessages strings) {
    final label = widget.label;
    if (!widget.sortable) return label;
    if (!widget.active) return strings.notSorted(label);
    return widget.ascending
        ? strings.sortedAscending(label)
        : strings.sortedDescending(label);
  }

  /// Whether the label sits at the cell's end, as a number column's does:
  /// its sort arrow then goes on its inside, before it.
  bool _endAligned(TextDirection direction) {
    final x = widget.align.resolve(direction).x;
    return direction == TextDirection.rtl ? x < 0 : x > 0;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: _layout);

  Widget _layout(BuildContext context, BoxConstraints box) {
    final colors = context.colors;
    final metrics = context.tableMetrics;
    final strings = context.adminL10n.collection;
    final direction = Directionality.of(context);
    final endAligned = _endAligned(direction);
    final padX = metrics.cellPaddingX;
    final hasMenu = widget.menu.isNotEmpty;
    const size = IconActionSize.inline;
    // The glyph lines up with the cell padding; its 24px box borrows the
    // rest from the padding.
    final inset = padX - (size.box - size.glyph) / 2;

    // The theme's header ink, nudged just enough to read on its header
    // fill where that is not the surface a muted ink is tuned for.
    final idle = metrics.headerInkOf(colors);
    final base = metrics.headerStyleOf(context.type);
    // Bold text draws the label bold: in the font's own bold face, so the
    // measure below and the Text agree.
    final face = MediaQuery.boldTextOf(context)
        ? context.type.weighted(base, FontWeight.bold)
        : base;
    final style = face.copyWith(
      color: widget.active ? metrics.headerInkOf(colors, sorted: true) : idle,
    );
    // Measured as the Text below will lay it out.
    final effective = DefaultTextStyle.of(context).style.merge(style);
    final painter = TextPainter(
      text: TextSpan(text: widget.label, style: effective),
      textDirection: direction,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final natural = painter.width;
    painter.dispose();

    final room = math.max(0.0, box.maxWidth - 2 * padX);
    final arrow = metrics.sortIconGap + metrics.sortIconSize;
    // The ⋮'s slot on touch: the box, less what it borrows from the
    // padding, and a gap before it. Taken only where the label, and the
    // arrow a sort would add, leave room for it, so sorting never moves it.
    final slot = size.box - (padX - inset) + metrics.sortIconGap;
    final slotted =
        hasMenu &&
        widget.coarse &&
        natural + (widget.sortable ? arrow : 0) + slot <= room;
    final reserve = slotted ? slot : 0.0;
    // A floating ⋮ sits on an end-aligned label's start side; a slotted
    // one on the trailing edge.
    final menuAtStart = !slotted && endAligned;
    final actions = hasMenu && widget.coarse && !slotted
        ? {CustomSemanticsAction(label: strings.columnOptions): _openMenu}
        : null;

    final labelRoom = room - reserve;
    final showArrow =
        widget.sortable &&
        (widget.active || !widget.coarse && natural + arrow <= labelRoom);
    final truncated = natural + (showArrow ? arrow : 0) > labelRoom + 0.5;
    // A long press on touch opens the menu, not a tooltip, so a cut-off
    // label is named in full atop the menu instead.
    final named = truncated && hasMenu && widget.coarse;

    final content = Padding(
      padding: EdgeInsetsDirectional.only(
        start: padX + (menuAtStart ? reserve : 0),
        end: padX + (menuAtStart ? 0 : reserve),
      ),
      child: Align(
        alignment: widget.align,
        child: _label(
          context,
          style,
          idle,
          showArrow: showArrow,
          arrowFirst: endAligned,
          tip: truncated && !named,
        ),
      ),
    );
    final Widget target = GestureDetector(
      supportedDevices: _pressKinds,
      excludeFromSemantics: true,
      onLongPress: hasMenu ? _openMenu : null,
      child: widget.onSort == null
          ? Semantics(
              label: _sortName(strings),
              excludeSemantics: true,
              customSemanticsActions: actions,
              // A header is chrome, not prose: no selection from above
              // reaches its label, under the arrow.
              child: CursorRegion(
                cursor: SystemMouseCursors.basic,
                child: content,
              ),
            )
          : Tappable(
              onTap: widget.onSort,
              focusable: false,
              showFocusRing: false,
              semanticLabel: _sortName(strings),
              excludeSemantics: true,
              customSemanticsActions: actions,
              child: content,
            ),
    );

    return MouseRegion(
      onEnter: (_) {
        if (!_hover) setState(() => _hover = true);
      },
      onExit: (_) {
        if (_hover) setState(() => _hover = false);
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          target,
          if (hasMenu)
            PositionedDirectional(
              top: 0,
              bottom: 0,
              start: menuAtStart ? inset : null,
              end: menuAtStart ? null : inset,
              child: Center(
                child: _trigger(context, menuAtStart, slotted, named),
              ),
            ),
        ],
      ),
    );
  }

  /// The label and, with [showArrow], its sort arrow: after it, or before
  /// it with [arrowFirst], so an end-aligned label keeps its arrow on the
  /// inside and its edge meets the values'. A mouse's idle arrow gives way
  /// before the label truncates, and touch shows none; a label that still
  /// doesn't fit ends in an ellipsis, and with [tip] shows in full in a
  /// tooltip.
  Widget _label(
    BuildContext context,
    TextStyle style,
    Color idle, {
    required bool showArrow,
    required bool arrowFirst,
    required bool tip,
  }) {
    final colors = context.colors;
    final metrics = context.tableMetrics;
    final active = widget.active;

    Widget label = Text(
      widget.label,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
    if (tip) {
      label = Tip(
        message: widget.label,
        excludeFromSemantics: true,
        child: label,
      );
    }
    final icon = Icon(
      active
          ? (widget.ascending
                ? context.icons.sortAscending
                : context.icons.sortDescending)
          : context.icons.sortable,
      size: metrics.sortIconSize,
      color: active ? colors.primaryText : idle,
    );
    final gap = SizedBox(width: metrics.sortIconGap);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showArrow && arrowFirst) ...[icon, gap],
        Flexible(child: label),
        if (showArrow && !arrowFirst) ...[gap, icon],
      ],
    );
  }

  Widget _trigger(
    BuildContext context,
    bool atStart,
    bool slotted,
    bool named,
  ) {
    return Menu(
      side: PopoverSide.bottom,
      align: atStart ? PopoverAlign.start : PopoverAlign.end,
      minWidth: 184,
      entries: [if (named) MenuHeader(widget.label), ...widget.menu],
      builder: (context, controller) {
        widget.onMenu(controller);
        _menu = controller;
        final visible = slotted || _hover || focused || controller.isOpen;
        return IgnorePointer(
          ignoring: !visible,
          child: Opacity(
            opacity: visible ? 1 : 0,
            // Out of sight on touch, the header's action stands in for it.
            alwaysIncludeSemantics: !widget.coarse,
            // Backed by the header fill, so a long label runs under it
            // rather than through it.
            child: ColoredBox(
              color: context.tableMetrics.headerFillOf(context.colors),
              child: IconAction(
                context.icons.moreVertical,
                label: context.adminL10n.collection.columnOptionsFor(
                  widget.label,
                ),
                size: IconActionSize.inline,
                expanded: controller.isOpen,
                onPressed: controller.toggle,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A grid cell as assistive technology meets it: a cell, or a column header
/// on the header row, filed under its row by [_RenderGridViewport]. The
/// grid's focused cell — the one it starts on until it has had focus — is
/// its one focus target, so a move of the focus is announced, and focusing
/// it from a screen reader focuses the grid ([onFocus]).
class const _GridCell({
  required final _Signals signals,
  required final _Cell cell,
  required final ValueChanged<_Cell> onFocus,
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<_GridCell> createState() => _GridCellState();
}

class _GridCellState extends State<_GridCell> {
  /// Whether this is the grid's focused cell.
  bool _current = false;

  /// Whether it is, and the grid holds focus.
  bool _focused = false;

  _Signals get _signals => widget.signals;

  @override
  void initState() {
    super.initState();
    _signals.cells.add(widget.cell, _sync);
    _read();
  }

  @override
  void didUpdateWidget(_GridCell old) {
    super.didUpdateWidget(old);
    if (old.cell != widget.cell || !identical(old.signals, _signals)) {
      old.signals.cells.remove(old.cell, _sync);
      _signals.cells.add(widget.cell, _sync);
    }
    _read();
  }

  @override
  void dispose() {
    _signals.cells.remove(widget.cell, _sync);
    super.dispose();
  }

  void _read() {
    _current = (_signals.cursor ?? _signals.home) == widget.cell;
    _focused = _current && _signals.active;
  }

  void _sync() {
    final current = _current;
    final focused = _focused;
    _read();
    if (current != _current || focused != _focused) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final cell = widget.cell;
    return _CellTagger(
      tag: _CellTag(cell.row, cell.col),
      child: Semantics(
        container: true,
        role: cell.row == 0 ? SemanticsRole.columnHeader : SemanticsRole.cell,
        focusable: _current ? true : null,
        focused: _current ? _focused : null,
        onFocus: _current ? () => widget.onFocus(cell) : null,
        child: widget.child,
      ),
    );
  }
}

/// Where a grid cell sits, on its semantics node.
class _CellTag extends SemanticsTag {
  final int row;
  final int column;

  _CellTag(this.row, this.column) : super('grid cell $row,$column');

  @override
  bool operator ==(Object other) =>
      other is _CellTag && other.row == row && other.column == column;

  @override
  int get hashCode => Object.hash(row, column);
}

/// Tags the semantics node under it with [tag].
class const _CellTagger({required final _CellTag tag, required super.child})
    extends SingleChildRenderObjectWidget {
  @override
  _RenderCellTagger createRenderObject(BuildContext context) =>
      _RenderCellTagger(tag);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderCellTagger renderObject,
  ) {
    renderObject.tag = tag;
  }
}

class _RenderCellTagger(var _CellTag _tag) extends RenderProxyBox {
  set tag(_CellTag value) {
    if (value == _tag) return;
    _tag = value;
    markNeedsSemanticsUpdate();
  }

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config.addTagForChildren(_tag);
  }
}

/// A [TableView] whose cells assistive technology reads as a table: rows of
/// cells under a row of column headers.
class const _GridView({
  required super.verticalDetails,
  required super.horizontalDetails,
  required TableCellDelegateMixin super.delegate,

  /// The rows' heights, which a shrink-wrapped table's viewport takes its
  /// own height from.
  final _RowExtents? extents,

  /// Whether every cell is built, the ones out of sight included.
  final bool everyCell = false,
}) extends TwoDimensionalScrollView {
  @override
  Widget buildViewport(
    BuildContext context,
    ViewportOffset verticalOffset,
    ViewportOffset horizontalOffset,
  ) {
    return _GridViewport(
      verticalOffset: verticalOffset,
      verticalAxisDirection: verticalDetails.direction,
      horizontalOffset: horizontalOffset,
      horizontalAxisDirection: horizontalDetails.direction,
      delegate: delegate as TableCellDelegateMixin,
      mainAxis: mainAxis,
      clipBehavior: clipBehavior,
      extents: extents,
      everyCell: everyCell,
    );
  }
}

class const _GridViewport({
  required super.verticalOffset,
  required super.verticalAxisDirection,
  required super.horizontalOffset,
  required super.horizontalAxisDirection,
  required super.delegate,
  required super.mainAxis,
  super.clipBehavior,
  final _RowExtents? extents,
  final bool everyCell = false,
}) extends TableViewport {
  /// Rows that fit their content build every cell, the ones out of sight
  /// included: a row's height is its tallest cell's, wherever that cell is
  /// scrolled to.
  static const _everyCell = ScrollCacheExtent.pixels(double.maxFinite);

  @override
  RenderTwoDimensionalViewport createRenderObject(BuildContext context) {
    final viewport = _RenderGridViewport(
      horizontalOffset: horizontalOffset,
      horizontalAxisDirection: horizontalAxisDirection,
      verticalOffset: verticalOffset,
      verticalAxisDirection: verticalAxisDirection,
      mainAxis: mainAxis,
      clipBehavior: clipBehavior,
      delegate: delegate as TableCellDelegateMixin,
      childManager: context as TwoDimensionalChildManager,
      alignment: alignment,
      textDirection: Directionality.maybeOf(context),
      extents: extents,
    );
    if (everyCell) viewport.scrollCacheExtent = _everyCell;
    return viewport;
  }

  @override
  void updateRenderObject(
    BuildContext context,
    RenderTableViewport renderObject,
  ) {
    super.updateRenderObject(context, renderObject);
    (renderObject as _RenderGridViewport).extents = extents;
    if (everyCell) renderObject.scrollCacheExtent = _everyCell;
  }
}

/// The table's viewport, announced as a table: the cells' nodes, which
/// [_CellTag] places, are filed under a node per row, since a row has no
/// render object of its own.
///
/// With [extents], a shrink-wrapped table's, the viewport is as tall as
/// its rows, up to the height it is given. Where rows fit their content, it
/// lays its cells out, and again at the heights they measured until those
/// hold, keeping the cells it built.
class _RenderGridViewport({
  required super.horizontalOffset,
  required super.horizontalAxisDirection,
  required super.verticalOffset,
  required super.verticalAxisDirection,
  required super.delegate,
  required super.mainAxis,
  required super.childManager,
  super.clipBehavior,
  super.alignment,
  super.textDirection,
  var _RowExtents? _extents,
}) extends RenderTableViewport {
  set extents(_RowExtents? value) {
    if (identical(value, _extents)) return;
    final resized = (value == null) != (_extents == null);
    if (attached) _extents?.viewport = null;
    _extents = value;
    if (attached) value?.viewport = this;
    resized ? markNeedsLayoutForSizedByParentChange() : markNeedsLayout();
  }

  /// Whether the cells are being laid out, and measured, by this viewport.
  bool _laying = false;

  /// Whether the rows' heights changed since the last layout: the table
  /// then works its rows out again, as after its delegate changed, but
  /// keeps its cells rather than building them anew.
  bool _remeasure = false;

  @override
  bool get needsDelegateRebuild => super.needsDelegateRebuild || _remeasure;

  /// Lays the rows out again at their cells' new heights.
  void remeasure() {
    _remeasure = true;
    markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _extents?.viewport = this;
  }

  @override
  void detach() {
    if (identical(_extents?.viewport, this)) _extents?.viewport = null;
    super.detach();
  }

  /// Flutter's leaves the cells at their old depth when the table comes to lie
  /// deeper, and the accessibility tree is then built wrong.
  @override
  void redepthChildren() => visitChildren(redepthChild);

  @override
  bool get sizedByParent => _extents == null;

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final extents = _extents;
    if (extents == null) return super.computeDryLayout(constraints);
    assert(
      constraints.hasBoundedWidth,
      'A table whose rows fit their content needs a bounded width.',
    );
    return constraints.constrain(Size(constraints.maxWidth, extents.total));
  }

  @override
  void performLayout() {
    final extents = _extents;
    if (extents == null) {
      super.performLayout();
      return;
    }
    _laying = true;
    try {
      // A pass measures the cells at the heights the last one found; a cell
      // whose height follows its width settles in the second.
      for (var pass = 0; ; pass++) {
        performResize();
        super.performLayout();
        _remeasure = false;
        if (pass == 2 || !extents.unsettled) break;
        _remeasure = true;
      }
    } finally {
      _laying = false;
    }
  }

  final _rows = <int, SemanticsNode>{};

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config
      ..role = SemanticsRole.table
      ..isSemanticBoundary = true
      ..explicitChildNodes = true;
  }

  @override
  void clearSemantics() {
    super.clearSemantics();
    _rows.clear();
  }

  @override
  void assembleSemanticsNode(
    SemanticsNode node,
    SemanticsConfiguration config,
    Iterable<SemanticsNode> children,
  ) {
    final byRow = <int, List<(int, SemanticsNode)>>{};
    for (final child in children) {
      final tag = child.tags?.whereType<_CellTag>().firstOrNull;
      assert(tag != null, 'Every grid cell is a _GridCell.');
      if (tag == null) continue;
      (byRow[tag.row] ??= []).add((tag.column, child));
    }
    _rows.removeWhere((row, _) => !byRow.containsKey(row));
    final rows = [
      for (final row in byRow.keys.toList()..sort())
        _row(row, byRow[row]!..sort((a, b) => a.$1.compareTo(b.$1))),
    ];
    node.updateWith(config: config, childrenInInversePaintOrder: rows);
  }

  /// The node of [row], around its [cells] — in the viewport's coordinates,
  /// so the cells keep theirs.
  SemanticsNode _row(int row, List<(int, SemanticsNode)> cells) {
    Rect? bounds;
    for (final (_, cell) in cells) {
      final transform = cell.transform;
      final rect = transform == null
          ? cell.rect
          : MatrixUtils.transformRect(transform, cell.rect);
      bounds = bounds?.expandToInclude(rect) ?? rect;
    }
    return (_rows[row] ??= SemanticsNode())
      ..rect = bounds!
      ..updateWith(
        config: SemanticsConfiguration()
          ..role = SemanticsRole.row
          ..indexInParent = row,
        childrenInInversePaintOrder: [for (final (_, cell) in cells) cell],
      );
  }
}

/// Builds the table's cells, wrapping each one [keyOf] names in a keyed
/// subtree: the stock delegate wraps cells in a keep-alive that hides their
/// own keys, so a keyed cell would otherwise never follow its record.
class _KeyedCellDelegate({
  required final Key? Function(TableVicinity vicinity) keyOf,
  super.columnCount,
  super.rowCount,
  super.pinnedColumnCount,
  super.pinnedRowCount,
  required super.cellBuilder,
  required super.columnBuilder,
  required super.rowBuilder,
}) extends TableCellBuilderDelegate {
  @override
  Widget? build(BuildContext context, ChildVicinity vicinity) {
    final child = super.build(context, vicinity);
    final key = keyOf(vicinity as TableVicinity);
    return child == null || key == null
        ? child
        : KeyedSubtree(key: key, child: child);
  }
}

/// What a [_FitCell] reports its content's height to: the grid's
/// [_RowExtents], or the sliver table's row it lies in.
abstract interface class _FitSink {
  /// The room above and below a measured row's tallest cell.
  double get padding;

  void report(_RenderFitCell box, _Cell cell, double height);

  void forget(_RenderFitCell box, _Cell cell);
}

/// The heights of a table's body rows, by grid row: each one's own, or, for
/// a row that fits its content, its tallest cell's, as [_FitCell] measures
/// the cells while the grid lays them out.
class _RowExtents implements _FitSink {
  double _header = 0;

  /// Each body row's height, from grid row 1; null for a row measured.
  List<double?> _rows = const [];

  /// The record each detail opens under, by the detail's grid row. A detail
  /// is as tall as its content alone, with no [minimum] and no [padding].
  Map<int, Object?> _details = const {};

  /// The height each detail measured last, by its record: a detail scrolled
  /// out of sight has no cell to measure, and the rows under it stay where
  /// they are.
  final _detailHeights = <Object?, double>{};

  /// The least height of a measured row.
  double minimum = 0;

  @override
  double padding = 0;

  /// The height of each measured cell's content, by grid row and column,
  /// with the box that measured it.
  final _cells = <int, Map<int, (_RenderFitCell, double)>>{};

  /// The height the grid last laid each measured row out at.
  final _laidOut = <int, double>{};

  /// The viewport that lays the rows out.
  _RenderGridViewport? viewport;

  bool _relayoutScheduled = false;

  void configure({
    required double header,
    required List<double?> rows,
    Map<int, Object?> details = const {},
    required double minimum,
    required double padding,
  }) {
    _header = header;
    _rows = rows;
    _details = details;
    final open = details.values.toSet();
    _detailHeights.removeWhere((record, _) => !open.contains(record));
    this.minimum = minimum;
    this.padding = padding;
  }

  /// The height of body row [row], grid row 1 being the first.
  double extentOf(int row) {
    if (row < 1 || row > _rows.length) return minimum;
    final fixed = _rows[row - 1];
    if (fixed != null) return fixed;
    if (_details.containsKey(row)) {
      return (_detailHeights[_details[row]] ?? 0).ceilToDouble();
    }
    var tallest = 0.0;
    for (final (_, height) in _cells[row]?.values ?? const <Never>[]) {
      tallest = math.max(tallest, height);
    }
    return math.max(minimum, (tallest + 2 * padding).ceilToDouble());
  }

  /// The header's height and every row's.
  double get total {
    var total = _header;
    for (var row = 1; row <= _rows.length; row++) {
      total += extentOf(row);
    }
    return total;
  }

  /// How the grid sizes body row [row].
  TableSpanExtent spanExtent(int row) {
    final fixed = row <= _rows.length ? _rows[row - 1] : minimum;
    return fixed != null
        ? FixedTableSpanExtent(fixed)
        : _MeasuredExtent(this, row);
  }

  /// Whether a measured row is laid out at another height than its cells
  /// now ask for.
  bool get unsettled {
    for (final MapEntry(key: row, value: laidOut) in _laidOut.entries) {
      if (row <= _rows.length &&
          _rows[row - 1] == null &&
          extentOf(row) != laidOut) {
        return true;
      }
    }
    return false;
  }

  @override
  void report(_RenderFitCell box, _Cell cell, double height) {
    final row = _cells[cell.row] ??= {};
    final before = row[cell.col];
    row[cell.col] = (box, height);
    if (_details.containsKey(cell.row)) {
      _detailHeights[_details[cell.row]] = height;
    }
    if (before == null || before.$2 != height) _changed();
  }

  @override
  void forget(_RenderFitCell box, _Cell cell) {
    final row = _cells[cell.row];
    final entry = row?[cell.col];
    if (row == null || entry == null || !identical(entry.$1, box)) return;
    row.remove(cell.col);
    if (row.isEmpty) _cells.remove(cell.row);
    _changed();
  }

  /// A cell measured anew. As the viewport lays its cells out, it sees to
  /// it itself; a cell that laid itself out alone, as one whose content
  /// changed, has the viewport lay the rows out again after the frame: a
  /// cell's layout cannot ask its viewport for another.
  void _changed() {
    final viewport = this.viewport;
    if (viewport == null || viewport._laying || _relayoutScheduled) return;
    _relayoutScheduled = true;
    SchedulerBinding.instance
      ..addPostFrameCallback((_) {
        _relayoutScheduled = false;
        final viewport = this.viewport;
        if (viewport != null && viewport.attached && unsettled) {
          viewport.remeasure();
        }
      })
      ..ensureVisualUpdate();
  }
}

/// A measured row's height, as its cells ask for it; it notes the height
/// the grid lays the row out at.
class const _MeasuredExtent(final _RowExtents extents, final int row)
    extends TableSpanExtent {
  @override
  double calculateExtent(TableSpanExtentDelegate delegate) {
    final extent = extents.extentOf(row);
    extents._laidOut[row] = extent;
    return extent;
  }
}

/// A cell's content in a row that fits its content: as tall as it needs,
/// its height reported to [extents], and placed as [alignment] says between
/// the row's `padding` above and below.
class const _FitCell({
  /// Where the height goes; null for the sliver table's row the cell lies
  /// in.
  required final _FitSink? extents,
  required final _Cell cell,
  required final AlignmentGeometry alignment,

  /// Whether the content is a detail's: as wide as the row and at its top,
  /// the row being as tall as it is.
  final bool bare = false,
  required super.child,
}) extends SingleChildRenderObjectWidget {
  @override
  _RenderFitCell createRenderObject(BuildContext context) => _RenderFitCell(
    extents,
    cell,
    alignment,
    Directionality.of(context),
    bare: bare,
  );

  @override
  void updateRenderObject(BuildContext context, _RenderFitCell renderObject) {
    renderObject
      ..extents = extents
      ..cell = cell
      ..alignment = alignment
      ..textDirection = Directionality.of(context)
      ..bare = bare;
  }
}

class _RenderFitCell extends RenderShiftedBox {
  _RenderFitCell(
    this._extents,
    this._cell,
    this._alignment,
    this._textDirection, {
    required this._bare,
  }) : super(null);

  bool _bare;
  set bare(bool value) {
    if (value == _bare) return;
    _bare = value;
    markNeedsLayout();
  }

  _FitSink? _extents;
  set extents(_FitSink? value) {
    if (identical(value, _extents)) return;
    _sink?.forget(this, _cell);
    _extents = value;
    _row = value == null && attached ? _rowAbove() : null;
    markNeedsLayout();
  }

  /// The sliver table's row this cell lies in, when it has no [_extents].
  _RenderTableRow? _row;

  _FitSink? get _sink => _extents ?? _row;

  _RenderTableRow? _rowAbove() {
    for (var node = parent; node != null; node = node.parent) {
      if (node is _RenderTableRow) return node;
    }
    return null;
  }

  _Cell _cell;
  set cell(_Cell value) {
    if (value == _cell) return;
    _sink?.forget(this, _cell);
    _cell = value;
    markNeedsLayout();
  }

  AlignmentGeometry _alignment;
  set alignment(AlignmentGeometry value) {
    if (value == _alignment) return;
    _alignment = value;
    markNeedsLayout();
  }

  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  final _clip = LayerHandle<ClipRectLayer>();

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    if (_extents == null) _row = _rowAbove();
  }

  @override
  void detach() {
    _sink?.forget(this, _cell);
    _row = null;
    super.detach();
  }

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    size = constraints.biggest;
    final child = this.child;
    final sink = _sink;
    if (child == null || sink == null) {
      sink?.forget(this, _cell);
      return;
    }
    if (_bare) {
      child.layout(
        BoxConstraints.tightFor(width: size.width),
        parentUsesSize: true,
      );
      sink.report(this, _cell, child.size.height);
      (child.parentData! as BoxParentData).offset = Offset.zero;
      return;
    }
    child.layout(BoxConstraints(maxWidth: size.width), parentUsesSize: true);
    sink.report(this, _cell, child.size.height);
    final align = _alignment.resolve(_textDirection);
    final free = size - child.size as Offset;
    // Taller than its row for a frame, until the row takes its height: at
    // the row's top, overflowing below only.
    final inset = math.min(sink.padding, math.max(0.0, free.dy / 2));
    final dy = inset + (free.dy - 2 * inset) * (align.y + 1) / 2;
    (child.parentData! as BoxParentData).offset = Offset(
      free.dx * (align.x + 1) / 2,
      math.max(0.0, dy),
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    final at = (child.parentData! as BoxParentData).offset;
    // Taller than its row only until the row takes its height, a frame at
    // most: clipped, so it never draws over the next row meanwhile.
    final overflows =
        at.dy < 0 ||
        at.dy + child.size.height > size.height ||
        child.size.width > size.width;
    if (!overflows) {
      _clip.layer = null;
      super.paint(context, offset);
      return;
    }
    _clip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      super.paint,
      oldLayer: _clip.layer,
    );
  }
}
