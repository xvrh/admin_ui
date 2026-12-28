part of 'collection_table.dart';

// [SliverCollectionTable]'s body.
//
// TableView is a box viewport with no sliver form, so a sliver table cannot
// reuse it. What it reuses is everything above the viewport: the state, the
// keyboard, the signals and every cell, built by the same [_CellKit]. What it
// replaces is the viewport: a row is a [_TableRow], which lays its cells out
// across the columns, and the rows are an [_EstimatedSliverList], which
// builds them as they come into view.
//
// Every subtree here keeps its shape whatever the table's state: the header
// is a [Stack] with or without a progress bar, the rows are veiled or not
// under the same slivers, and a row follows the sideways scroll or not
// through the same widget. A subtree whose shape changed would be built
// anew, and with it the header's scroll position, the rows laid out and an
// edit in progress.

extension _SliverTable<T> on _CollectionTableState<T> {
  Widget _sliverTable(BuildContext context) => _SliverWidthBuilder(
    builder: (context, width) => DelayedLoading(
      loading: widget.loading,
      builder: (context, showLoading) =>
          _sliverBody(context, width, showLoading),
    ),
  );

  Widget _sliverBody(BuildContext context, double width, bool showLoading) {
    final colors = context.colors;
    final rows = widget.rows;
    _stale = showLoading && _rowCount > 0;
    _signals.home = _home;
    // A row's height follows its width.
    if (width != _available) _sliverHeights.clear();
    _available = width;
    _widths = _layoutWidths(_cols, width);
    final declaredPinned = _cols.takeWhile((c) => c.pinned).length;
    final pinnedWidth = _widths.take(declaredPinned).fold(0.0, (a, w) => a + w);
    _pinnedCount = pinnedWidth > width / 2 ? 0 : declaredPinned;
    final overflows = _widths.fold(0.0, (a, w) => a + w) > width + 0.5;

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
    final bodyRows = skeleton ? _shrinkWrapSkeletonRows : _lineCount;
    final fits = _fits && !skeleton;

    final ids = [
      for (var row = 1; row <= bodyRows; row++)
        _sliverIdOf(row, skeleton: skeleton),
    ];
    _sliverHeights.configure(
      ids: ids,
      fixed: [
        for (var row = 1; row <= bodyRows; row++)
          skeleton
              ? _rowHeight
              : _groups.containsKey(row)
              ? _groupHeight
              : fits || _details.containsKey(row)
              ? null
              : _rowHeight,
      ],
      fallback: _rowHeight,
    );

    final kit = _cellKit(context, skeleton: skeleton, fits: fits, sink: null);
    if (!skeleton) _sliverStartFrom();
    Widget body = _EstimatedSliverList(
      heights: _sliverHeights,
      handle: _sliverRows,
      delegate: SliverChildBuilderDelegate(
        (context, i) => _sliverRow(
          context,
          kit,
          i + 1,
          id: ids[i],
          skeleton: skeleton,
          fits: fits,
          overflows: overflows,
        ),
        childCount: bodyRows,
        findChildIndexCallback: (key) =>
            key is ValueKey<Object?> ? _sliverHeights.indexOf(key.value) : null,
        // A row whose editor holds focus is kept when it scrolls away, as
        // the grid keeps its cell.
        addAutomaticKeepAlives: true,
        addSemanticIndexes: false,
      ),
    );
    // Dims the rows, not the header, and keeps them from taking taps until
    // the new ones land.
    body = SliverIgnorePointer(
      ignoring: _stale,
      sliver: DecoratedSliver(
        position: DecorationPosition.foreground,
        decoration: _stale
            ? BoxDecoration(
                // token-literal: the veil over stale rows
                color: colors.surface.withValues(alpha: 0.45),
              )
            : const BoxDecoration(),
        sliver: body,
      ),
    );

    if (widget.rowMenu == null) {
      _rowMenu = null;
      _browserMenu.over = false;
    }
    final pinnedRoom = width - (_pinnedCount == 0 ? 0 : pinnedWidth);
    final sideways = math.max(0.0, _widths.fold(0.0, (a, w) => a + w) - width);
    return SliverMainAxisGroup(
      slivers: [
        ListenableBuilder(
          listenable: _horizontal,
          builder: (context, rows) {
            // The columns' sideways scroll, for assistive technology, as a
            // horizontal Scrollable offers it: by most of the room past the
            // pinned columns, each way it can still go.
            final pixels = _horizontal.lastPixels;
            final forward = overflows && pixels < sideways - 0.5;
            final back = overflows && pixels > 0.5;
            final rtl = Directionality.of(context) == TextDirection.rtl;
            void scroll(double by) {
              if (!_horizontal.hasClients) return;
              final position = _horizontal.position;
              final target = (position.pixels + by * pinnedRoom * 0.8).clamp(
                position.minScrollExtent,
                position.maxScrollExtent,
              );
              if (target != position.pixels) position.jumpTo(target);
            }

            return SliverSemantics(
              container: true,
              explicitChildNodes: true,
              role: SemanticsRole.table,
              onScrollLeft: (rtl ? back : forward)
                  ? () => scroll(rtl ? -1 : 1)
                  : null,
              onScrollRight: (rtl ? forward : back)
                  ? () => scroll(rtl ? 1 : -1)
                  : null,
              sliver: rows!,
            );
          },
          child: SliverMainAxisGroup(
            slivers: [
              SliverPersistentHeader(
                pinned: true,
                delegate: _PinnedRow(
                  extent: _headerHeight,
                  child: _sliverHeader(
                    context,
                    kit,
                    showLoading: showLoading,
                    overflows: overflows,
                  ),
                ),
              ),
              if (overlay == null) body,
            ],
          ),
        ),
        if (overlay != null)
          SliverToBoxAdapter(
            child: _BodyOverlay(shrinkWrap: true, child: overlay),
          ),
      ],
    );
  }

  /// What body row [row] is across refreshes: its record, or the record a
  /// group's row heads or a detail opens under.
  Object? _sliverIdOf(int row, {required bool skeleton}) {
    if (skeleton) return ('skeleton', row);
    final rows = widget.rows;
    if (_indexAt(row) case final index?) return ('row', _keyOf(rows[index]));
    if (_details[row] case final detail?) {
      return ('detail', _keyOf(rows[detail.index]));
    }
    final headed = _indexAt(row + 1);
    return ('group', headed == null ? row : _keyOf(rows[headed]));
  }

  Widget _sliverHeader(
    BuildContext context,
    _CellKit kit, {
    required bool showLoading,
    required bool overflows,
  }) {
    final colors = context.colors;
    final metrics = context.tableMetrics;
    final cells = [
      for (var c = 0; c < _cols.length; c++)
        _RowSlot(
          start: c,
          span: 1,
          child: kit.cellAt(context, TableVicinity(row: 0, column: c)).child,
        ),
    ];
    final rtl = Directionality.of(context) == TextDirection.rtl;
    // The header drives the horizontal scroll, which the rows follow.
    final Widget header = NotificationListener<Notification>(
      onNotification: _onScrollNotification,
      child: Listener(
        onPointerDown: _onPointerDown,
        child: Scrollable(
          axisDirection: rtl ? AxisDirection.left : AxisDirection.right,
          controller: _horizontal,
          excludeFromSemantics: true,
          viewportBuilder: (context, offset) => _TableRow(
            gridRow: 0,
            registry: _rowBoxes,
            widths: _widths,
            pinned: _pinnedCount,
            offset: offset,
            height: _headerHeight,
            minimum: _headerHeight,
            padding: 0,
            fill: metrics.headerFillOf(colors),
            rule: BorderSide(color: metrics.headerRuleOf(colors)),
            edges: overflows ? _edgesOf(colors) : null,
            children: cells,
          ),
        ),
      ),
    );
    // A Stack whatever lies over the header: the header's Scrollable built
    // anew would start the columns again from their start.
    return Stack(
      children: [
        header,
        if (widget.rowMenu != null)
          // The row menu opens at a point, so its anchor need only be on
          // screen while a row is: over the header, which sticks, keeping
          // its pointers as the grid's anchor does. It has nothing to
          // announce, and the table's children are all rows; the menu's
          // content lies in the overlay.
          Positioned.fill(
            key: const ValueKey('rowMenu'),
            child: ExcludeSemantics(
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
          ),
        if (showLoading)
          const Positioned(
            key: ValueKey('loading'),
            top: 0,
            left: 0,
            right: 0,
            child: ExcludeSemantics(child: TopProgressBar()),
          ),
      ],
    );
  }

  Widget _sliverRow(
    BuildContext context,
    _CellKit kit,
    int row, {
    required Object? id,
    required bool skeleton,
    required bool fits,
    required bool overflows,
  }) {
    final colors = context.colors;
    final metrics = context.tableMetrics;
    final slots = <Widget>[];
    for (var c = 0; c < _cols.length;) {
      final v = TableVicinity(row: row, column: c);
      final cell = kit.cellAt(context, v);
      final start = cell.columnMergeStart ?? c;
      final span = cell.columnMergeSpan ?? 1;
      final key = kit.keyOf(v);
      slots.add(
        _RowSlot(
          start: start,
          span: span,
          child: key == null
              ? cell.child
              : KeyedSubtree(key: key, child: cell.child),
        ),
      );
      c = start + span;
    }
    final rule = BorderSide(color: metrics.rowRuleOf(colors));
    final group = skeleton ? null : _groups[row];
    final detail = skeleton ? null : _details[row];
    final band = widget.groupStyle == TableGroupStyle.band;
    final Color fill;
    final BorderSide? border;
    if (group != null) {
      fill = band ? colors.surfaceMuted : colors.surface;
      border = band ? rule : null;
    } else if (detail != null) {
      fill = detail.detail.fill ?? kit.fill(detail.index);
      border = rule;
    } else {
      fill = kit.fill(skeleton ? row - 1 : _indexAt(row)!);
      // A row and its open detail read as one.
      border = !skeleton && _details.containsKey(row + 1) ? null : rule;
    }
    Widget child = _TableRow(
      gridRow: row,
      registry: _rowBoxes,
      widths: _widths,
      pinned: _pinnedCount,
      horizontal: overflows ? _horizontal : null,
      height: group != null
          ? _groupHeight
          : fits || detail != null
          ? null
          : _rowHeight,
      minimum: _rowHeight,
      padding: metrics.cellPaddingY,
      bare: detail != null,
      fill: fill,
      rule: border,
      edges: overflows ? _edgesOf(colors) : null,
      children: slots,
    );
    if (!skeleton && group == null && detail == null) {
      child = _RowHover(
        row: row,
        // Guarded: the mouse tracker can deliver a hover callback in the
        // frame after this table is disposed (a row tap navigates away).
        onEnter: (hovered) {
          if (!mounted) return;
          _signals.hoveredRow = hovered;
          if (widget.rowMenu != null) _browserMenu.over = true;
        },
        onExit: (hovered) {
          if (!mounted) return;
          if (_signals.hoveredRow == hovered) _signals.hoveredRow = null;
          _browserMenu.over = false;
        },
        child: child,
      );
    }
    child = _FollowHorizontal(
      controller: _horizontal,
      enabled: overflows,
      child: child,
    );
    return Listener(
      key: ValueKey<Object?>(id),
      onPointerDown: _onPointerDown,
      child: child,
    );
  }

  /// The shadows at the edges of a table that scrolls sideways, as the
  /// grid's [_ScrollEdges].
  _RowEdges _edgesOf(AdminPalette colors) =>
      (shade: _ScrollEdges.shadeOf(colors), border: colors.border);

  void _revealInSliver(_Cell cell) => _showInSliver(cell.row);

  /// Scrolls the page to show grid row [row] under the header that sticks
  /// over it: at [top] below the page's top, or else by as little as shows
  /// it whole, with the group's row that heads it where both fit. A row not
  /// laid out yet is scrolled to by the heights known or estimated, and
  /// shown exactly once it is, at the edge it came in by, [fromBelow] or
  /// above: the rows laid out there for the first time move the page by
  /// what they measured, which can leave it whole short of that edge.
  void _showInSliver(int row, {double? top, bool? fromBelow, int attempt = 0}) {
    final position = Scrollable.maybeOf(context)?.position;
    if (position == null || !position.hasPixels) return;
    final rows = _sliverRows.render;
    final laidOut = rows != null && rows.laidOut;
    var below = fromBelow;
    void again() {
      if (attempt >= 8) return;
      SchedulerBinding.instance
        ..addPostFrameCallback((_) {
          if (mounted) {
            _showInSliver(
              row,
              top: top,
              fromBelow: below,
              attempt: attempt + 1,
            );
          }
        })
        ..ensureVisualUpdate();
    }

    if (laidOut &&
        (position.pixels - rows.laidAt).abs() > precisionErrorTolerance) {
      // The page moved since the rows were laid out: shown once they are.
      again();
      return;
    }
    bool jumpBy(double delta) {
      final target = (position.pixels + delta).clamp(
        position.minScrollExtent,
        position.maxScrollExtent,
      );
      if ((target - position.pixels).abs() <= precisionErrorTolerance) {
        return false;
      }
      position.jumpTo(target);
      return true;
    }

    if (row == 0) {
      // The header sticks while the table is in sight: only a table above
      // or below the viewport has it scrolled to.
      final header = _rowBoxes[0];
      if (header == null || !header.attached || !header.hasSize) return;
      final viewport = RenderAbstractViewport.of(header) as RenderBox;
      final headerTop = header
          .localToGlobal(Offset.zero, ancestor: viewport)
          .dy;
      final room = position.viewportDimension;
      if (headerTop < 0) {
        jumpBy(headerTop);
      } else if (headerTop + header.size.height > room) {
        jumpBy(headerTop + header.size.height - room);
      }
      return;
    }
    if (!laidOut) return;
    final index = row - 1;
    final laid = rows.laidOutRow(index);
    final rowOffset = laid?.top ?? _sliverHeights.offsetOf(index);
    var jumped = false;
    if (top != null) {
      jumpBy(rows.start + rowOffset - position.pixels - top);
    } else {
      final ahead = _sliverAhead(rows, position);
      final rowTop = rowOffset - rows.hidden + ahead;
      final extent = laid?.extent ?? _sliverHeights.estimate(index);
      final room = _sliverRoom(rows, position, ahead);
      final above = _groups.containsKey(row - 1) ? _extentOf(row - 1) : 0.0;
      final lead = extent + above <= room ? above : 0.0;
      if (below == null) {
        if (rowTop - lead < 0) {
          below = false;
        } else if (rowTop + extent > room) {
          below = true;
        }
      }
      if (below == false) {
        jumped = jumpBy(rowTop - lead);
      } else if (below == true) {
        jumped = jumpBy(math.min(rowTop + extent - room, rowTop - lead));
      }
    }
    // Scrolled to by estimate, it is shown again until it lies at its edge.
    if (laid == null || (fromBelow != null && jumped)) again();
  }

  /// The room the rows show in, under what sticks over them: the window
  /// they have, or, while the page has not scrolled into them, the one they
  /// will have once it has, though some of it lies below the screen now.
  double _sliverRoom(
    _RenderEstimatedSliverList rows,
    ScrollPosition position,
    double ahead,
  ) {
    if (rows.hidden > precisionErrorTolerance) return rows.window;
    // How far below the screen's top the rows start, of which [ahead] is
    // what the page scrolls past to them; the rest sticks above them.
    final start = rows.start - position.pixels;
    return position.viewportDimension - (start - ahead);
  }

  /// How far the rows start below the room they show in, under the header
  /// that sticks over them, while the page has not scrolled into them: what
  /// a jump into the rows from here scrolls past first.
  double _sliverAhead(
    _RenderEstimatedSliverList rows,
    ScrollPosition position,
  ) {
    if (rows.hidden > precisionErrorTolerance) return 0;
    final viewport = RenderAbstractViewport.maybeOf(rows);
    if (viewport == null) return 0;
    final start = viewport.getOffsetToReveal(rows, 0).offset;
    return math.max(0.0, start - position.pixels);
  }

  /// Where the page stands in a sliver table, as [CollectionTable.onLeave]
  /// reports it: how far it has scrolled into the rows, under what sticks
  /// over them, or else how far it has scrolled, and the opened row while
  /// some of it is in sight.
  CollectionPosition _sliverPosition() {
    final crossOffset = _horizontal.lastPixels;
    final rows = _sliverRows.render;
    if (rows == null || !rows.laidOut) {
      return CollectionPosition(crossOffset: crossOffset);
    }
    final offset = math.max(0.0, rows.hidden);
    final pageOffset = offset > precisionErrorTolerance ? 0.0 : rows.laidAt;
    final opened = _opened;
    final index = opened == null ? null : _indexByKey[opened.key];
    if (opened != null && index != null && index < _rowCount) {
      if (rows.laidOutRow(_gridRows[index] - 1) case final laid?) {
        final top = laid.top - rows.hidden;
        if (top > -laid.extent && top < rows.window) {
          return CollectionPosition(
            offset: offset,
            pageOffset: pageOffset,
            crossOffset: crossOffset,
            opened: opened.key,
            openedTop: rows.start + laid.top - rows.laidAt,
            openedByKeyboard: opened.keyboard,
          );
        }
      }
    }
    return CollectionPosition(
      offset: offset,
      pageOffset: pageOffset,
      crossOffset: crossOffset,
    );
  }

  /// Takes up [_start] once the first rows are in: after the frame lays
  /// them out, the page scrolls to the opened row at its height, or else
  /// to the offset into the rows, or to its own when it had not reached
  /// them. A load that ends with no rows drops it.
  void _sliverStartFrom() {
    final start = _start;
    if (start == null || (_rowCount == 0 && widget.loading)) return;
    _start = null;
    if (_rowCount == 0) return;
    final index = start.opened == null ? null : _indexByKey[start.opened];
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_horizontal.hasClients) {
        final position = _horizontal.position;
        _horizontal.jumpTo(
          start.crossOffset.clamp(
            position.minScrollExtent,
            position.maxScrollExtent,
          ),
        );
      }
      if (index != null) {
        _showInSliver(_gridRows[index], top: start.openedTop);
        return;
      }
      final page = Scrollable.maybeOf(context)?.position;
      final rows = _sliverRows.render;
      if (page == null || rows == null || !rows.laidOut) return;
      if (start.offset <= 0 && start.pageOffset <= 0) return;
      final to = start.offset > 0
          ? page.pixels + start.offset - rows.hidden + _sliverAhead(rows, page)
          : start.pageOffset;
      final target = to.clamp(page.minScrollExtent, page.maxScrollExtent);
      if (target != page.pixels) page.jumpTo(target);
    });
    if (index == null) return;
    _opened = (key: start.opened, keyboard: start.openedByKeyboard);
    _pointerFocus = !widget.ringOnReturn && !start.openedByKeyboard;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _signals.cursor = (
        row: _gridRows[index],
        col: math.min(_selectable ? 1 : 0, _cols.length - 1),
      );
    });
    focusOnReturn(context, _grid.requestFocus);
  }

  /// Scrolls a page that has gone past the table's top back to it, under
  /// what the page pins above it.
  void _sliverToTopAfterFrame() {
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final table = context.findRenderObject();
      final page = Scrollable.maybeOf(context)?.position;
      if (table is! RenderSliver || page == null || !page.hasPixels) return;
      final past = table.constraints.scrollOffset + table.constraints.overlap;
      if (past <= 0) return;
      page.jumpTo(math.max(page.minScrollExtent, page.pixels - past));
    });
  }
}

/// The rows of a sliver table as laid out last, for the state to measure
/// the page's place in them by.
class _SliverRows {
  _RenderEstimatedSliverList? render;
}

/// The header row, pinned to the top of the viewport while the table is in
/// it. Unlike [PinnedHeaderSliver], it adds no semantics node of its own,
/// so the header's row is a child of the table's node.
class _PinnedRow({required final double extent, required final Widget child})
    extends SliverPersistentHeaderDelegate {
  @override
  double get minExtent => extent;

  @override
  double get maxExtent => extent;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) => child;

  @override
  bool shouldRebuild(_PinnedRow oldDelegate) => true;
}

/// Builds a sliver from its cross axis extent alone: a [SliverLayoutBuilder]
/// would build the table anew on every scroll, its constraints changing
/// with the scroll offset.
class const _SliverWidthBuilder({
  @override
  required final Widget Function(BuildContext context, double width) builder,
}) extends AbstractLayoutBuilder<double> {
  @override
  _RenderSliverWidthBuilder createRenderObject(BuildContext context) =>
      _RenderSliverWidthBuilder();
}

class _RenderSliverWidthBuilder extends RenderSliver
    with
        RenderObjectWithChildMixin<RenderSliver>,
        RenderObjectWithLayoutCallbackMixin,
        RenderAbstractLayoutBuilderMixin<double, RenderSliver> {
  @override
  double get layoutInfo => constraints.crossAxisExtent;

  @override
  double childMainAxisPosition(RenderObject child) => 0;

  @override
  void performLayout() {
    runLayoutCallback();
    child?.layout(constraints, parentUsesSize: true);
    geometry = child?.geometry ?? SliverGeometry.zero;
  }

  @override
  void applyPaintTransform(RenderObject child, Matrix4 transform) {}

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child?.geometry?.visible ?? false) context.paintChild(child!, offset);
  }

  @override
  bool hitTestChildren(
    SliverHitTestResult result, {
    required double mainAxisPosition,
    required double crossAxisPosition,
  }) =>
      child != null &&
      child!.geometry!.hitTestExtent > 0 &&
      child!.hitTest(
        result,
        mainAxisPosition: mainAxisPosition,
        crossAxisPosition: crossAxisPosition,
      );
}

/// What a sliver table knows of its body rows' heights: the ones of a fixed
/// height, the ones measured as they were laid out, kept by the row's
/// identity so a refresh that moves rows keeps them, and the measured rows'
/// average for the rest.
///
/// The offsets are sums over two Fenwick trees, of the heights known and of
/// how many are known, so finding a row's offset, or the row at an offset,
/// takes a time that grows with the log of the rows.
class _SliverHeights {
  var _measured = <Object?, double>{};
  List<Object?> _ids = const [];
  var _indexOf = <Object?, int>{};
  List<double?> _fixed = const [];
  double _fallback = 0;

  /// The heights measured among [_ids], together and counted: their average
  /// stands for the rows never laid out.
  double _sum = 0;
  int _count = 0;

  /// The Fenwick trees, from index 1: the heights known (0 where none is),
  /// and 1 where one is.
  Float64List _knownSums = Float64List(1);
  Int32List _knownCounts = Int32List(1);

  int get length => _ids.length;

  /// The rows, in order: a new list each time they are taken in.
  List<Object?> get ids => _ids;

  /// Takes the rows the table shows now: [ids] by identity, with each one's
  /// [fixed] height or null for one measured, and [fallback] for the rows'
  /// height before any is measured. What was measured of rows that left is
  /// forgotten.
  void configure({
    required List<Object?> ids,
    required List<double?> fixed,
    required double fallback,
  }) {
    _ids = ids;
    _fixed = fixed;
    _fallback = fallback;
    final n = ids.length;
    _indexOf = {for (var i = 0; i < n; i++) ids[i]: i};
    final measured = <Object?, double>{};
    _knownSums = Float64List(n + 1);
    _knownCounts = Int32List(n + 1);
    _sum = 0;
    _count = 0;
    for (var i = 0; i < n; i++) {
      var height = fixed[i];
      if (height == null) {
        height = _measured[ids[i]];
        if (height == null) continue;
        measured[ids[i]] = height;
        _sum += height;
        _count++;
      }
      _knownSums[i + 1] += height;
      _knownCounts[i + 1] += 1;
    }
    _measured = measured;
    for (var i = 1; i <= n; i++) {
      final parent = i + (i & -i);
      if (parent > n) continue;
      _knownSums[parent] += _knownSums[i];
      _knownCounts[parent] += _knownCounts[i];
    }
  }

  /// Forgets every height measured, as a row's height follows its width:
  /// [configure] follows.
  void clear() => _measured.clear();

  /// The height of a row never laid out: the measured rows' average.
  double get average => _count == 0 ? _fallback : _sum / _count;

  double? known(int index) => _fixed[index] ?? _measured[_ids[index]];

  Object? idAt(int index) => index >= 0 && index < length ? _ids[index] : null;

  int? indexOf(Object? id) => _indexOf[id];

  double estimate(int index) =>
      index < 0 || index >= length ? _fallback : known(index) ?? average;

  void record(int index, double height) {
    if (index < 0 || index >= length || _fixed[index] != null) return;
    final id = _ids[index];
    final before = _measured[id];
    if (before == height) return;
    _measured[id] = height;
    if (before == null) {
      _sum += height;
      _count++;
      _add(index, height, 1);
    } else {
      _sum += height - before;
      _add(index, height - before, 0);
    }
  }

  void _add(int index, double height, int count) {
    for (var i = index + 1; i <= length; i += i & -i) {
      _knownSums[i] += height;
      _knownCounts[i] += count;
    }
  }

  /// Where row [index] starts, by the heights known or estimated.
  double offsetOf(int index) {
    final n = index.clamp(0, length);
    var sum = 0.0;
    var count = 0;
    for (var i = n; i > 0; i -= i & -i) {
      sum += _knownSums[i];
      count += _knownCounts[i];
    }
    return sum + (n - count) * average;
  }

  /// Every row together, by the heights known or estimated.
  double get extent => offsetOf(length);

  /// The row at [offset], by the heights known or estimated: the last one
  /// that starts at or before it.
  int indexAt(double offset) {
    final n = length;
    if (n == 0) return 0;
    final average = this.average;
    var index = 0;
    var remaining = offset;
    var step = 1;
    while (step * 2 <= n) {
      step *= 2;
    }
    for (; step > 0; step >>= 1) {
      final next = index + step;
      if (next > n) continue;
      final extent = _knownSums[next] + (step - _knownCounts[next]) * average;
      if (extent > remaining) continue;
      index = next;
      remaining -= extent;
    }
    return math.min(index, n - 1);
  }
}

/// The rows of [before], by index, that kept their place among the others in
/// a new order, where [indexOf] gives a row's index, or null for one that
/// left. They are the ones that stay put however the new order is reached by
/// moving as few rows as can be: of two that changed places either may have
/// moved, so neither is among them.
Set<int> _keptPlace(List<Object?> before, int? Function(Object? id) indexOf) {
  final rows = <int>[];
  final now = <int>[];
  for (var i = 0; i < before.length; i++) {
    if (indexOf(before[i]) case final index?) {
      rows.add(i);
      now.add(index);
    }
  }
  // The rows that stay put are a longest run of rows still in order. A row is
  // in one when the runs that end and start at it make up its length, and in
  // all of them when no other row can stand at its place in the run.
  final leading = _runsEndingAt(now);
  final trailing = _runsEndingAt([for (final i in now.reversed) -i]);
  final longest = leading.fold(0, math.max);
  final standing = List.filled(longest + 1, 0);
  bool inLongest(int i) =>
      leading[i] + trailing[now.length - 1 - i] - 1 == longest;
  for (var i = 0; i < rows.length; i++) {
    if (inLongest(i)) standing[leading[i]]++;
  }
  return {
    for (var i = 0; i < rows.length; i++)
      if (inLongest(i) && standing[leading[i]] == 1) rows[i],
  };
}

/// The length of the longest run of [values], each larger than the one
/// before it and others skipped, that ends at each of them.
List<int> _runsEndingAt(List<int> values) {
  // The lowest value a run of each length ends at, so far.
  final ends = <int>[];
  final runs = <int>[];
  for (final value in values) {
    final at = lowerBound(ends, value);
    at == ends.length ? ends.add(value) : ends[at] = value;
    runs.add(at + 1);
  }
  return runs;
}

/// A list of rows of their own heights, as a [SliverList], that keeps its
/// rows where the heights known and estimated put them, so it can jump to
/// any of them rather than walk, and holds its extent while the page
/// scrolls.
class const _EstimatedSliverList({
  required super.delegate,
  required final _SliverHeights heights,
  required final _SliverRows handle,
}) extends SliverMultiBoxAdaptorWidget {
  @override
  SliverMultiBoxAdaptorElement createElement() =>
      SliverMultiBoxAdaptorElement(this, replaceMovedChildren: true);

  @override
  _RenderEstimatedSliverList createRenderObject(BuildContext context) =>
      _RenderEstimatedSliverList(
        childManager: context as SliverMultiBoxAdaptorElement,
        heights: heights,
        handle: handle,
        position: Scrollable.maybeOf(context)?.position,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderEstimatedSliverList renderObject,
  ) {
    renderObject
      ..heights = heights
      ..position = Scrollable.maybeOf(context)?.position;
  }
}

/// [RenderSliverList]'s layout, with what a list of estimated heights needs
/// on top of it.
///
/// **At rest, the rows lie where the heights say:** the first row laid out
/// starts at the offset the heights known and estimated give it. A row above
/// it measured, or the average moved by the rows just measured, moves that
/// offset, and the rows and the page's scroll offset move with it, so
/// nothing on screen moves. So the first row is always at the top, and an
/// offset far from the rows laid out starts at the row the heights put
/// there, rather than walking every row on the way.
///
/// **While the page scrolls, the extent holds.** A scrollbar's thumb maps
/// the pointer to a fraction of the extent: an extent that changed under it
/// with every row measured would move the rows against the drag. So from the
/// moment the page starts scrolling the list keeps the extent it had, and
/// the rows it lays out follow one another at their own heights. What lies
/// above and below them takes whatever the held extent leaves, and comes
/// back to what the heights say as the page nears either end, in proportion
/// to the way the page goes there, so the rows' pace changes smoothly rather
/// than jumping. Once the page is at rest the rows go back where the heights
/// say, as above: the thumb may move, the rows do not.
///
/// **The rows in sight hold still.** Once the page has scrolled into the
/// rows, the row at the top of those in sight is kept by its id. Rows that
/// came, went, grew or shrank above it, whether a refresh or their content
/// did it, scroll the page by as much, so it stays where it was. Where that
/// row itself went to another place, or left, the next one that kept its
/// place among the others is held instead: in a list sorted by what happened
/// last, the page does not follow a record to the top. With the rows' start
/// in sight, they push the rows below down instead, as the page above the
/// table would move with them.
class _RenderEstimatedSliverList({
  required super.childManager,
  required var _SliverHeights _heights,
  required final _SliverRows handle,

  /// The page's scroll position, whose scrolling holds the extent.
  var ScrollPosition? _position,
}) extends RenderSliverMultiBoxAdaptor {
  /// Whether the list has been laid out, and so knows where it lies.
  bool laidOut = false;

  /// How far the rows are scrolled under what sticks over them: the header,
  /// and what the page pins above the table.
  double get hidden => constraints.scrollOffset + constraints.overlap;

  /// How far down the page the rows start, the header above them included.
  double get start => constraints.precedingScrollExtent;

  /// The page's scroll offset when the rows were laid out last.
  double laidAt = double.nan;

  /// The room the rows show in, under what sticks over them.
  double get window => constraints.remainingPaintExtent - constraints.overlap;

  /// Where row [index] lies, as laid out last, or null if it was not.
  ({double top, double extent})? laidOutRow(int index) {
    for (var child = firstChild; child != null; child = childAfter(child)) {
      if (indexOf(child) == index) {
        return (top: childScrollOffset(child)!, extent: paintExtentOf(child));
      }
    }
    return null;
  }

  set heights(_SliverHeights value) {
    if (identical(value, _heights)) return;
    _heights = value;
    markNeedsLayout();
  }

  set position(ScrollPosition? value) {
    if (identical(value, _position)) return;
    if (attached) _position?.isScrollingNotifier.removeListener(_onScrolling);
    _position = value;
    if (attached) value?.isScrollingNotifier.addListener(_onScrolling);
    markNeedsLayout();
  }

  /// The extent reported last.
  double? _reported;

  /// The extent held while the page scrolls, or null at rest.
  double? _held;

  /// The scroll offset of the last layout while the extent is held.
  double _heldAt = 0;

  /// The row at the top of the rows in sight at the last layout, by its id
  /// and index, and where it lay.
  Object? _anchor;
  int _anchorIndex = -1;
  double _anchorAt = 0;

  /// The rows at the last layout, in order, and where the one at the top of
  /// those in sight and the ones laid out after it lay, by index.
  List<Object?> _laidIds = const [];
  var _laidAt = <int, double>{};

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    handle.render = this;
    _position?.isScrollingNotifier.addListener(_onScrolling);
  }

  @override
  void detach() {
    _position?.isScrollingNotifier.removeListener(_onScrolling);
    super.detach();
  }

  @override
  void dispose() {
    // Kept past detach: a table leaving the screen reads where it stood.
    if (identical(handle.render, this)) handle.render = null;
    super.dispose();
  }

  /// The page stopped scrolling: the rows go back where the heights say.
  void _onScrolling() {
    if (!(_position?.isScrollingNotifier.value ?? false)) markNeedsLayout();
  }

  /// Whether the page is scrolled into the rows, so the row at the top of
  /// those in sight holds still: with the rows' start in sight, rows that
  /// came or grew above push the others down, as the page above the table
  /// would move with them.
  bool get _anchored => constraints.scrollOffset > precisionErrorTolerance;

  /// The row to hold still now that the one at the top of those in sight at
  /// the last layout has another index or is gone, and where it lay: that
  /// one, unless it went to another place while the others kept theirs, or
  /// left; then the next of them that did not. Null when none is left.
  ({int index, double at})? _rowToHold() {
    final kept = _keptPlace(_laidIds, _heights.indexOf);
    ({int index, double at})? first;
    for (final MapEntry(key: was, value: at) in _laidAt.entries) {
      final index = _heights.indexOf(_laidIds[was]);
      if (index == null) continue;
      if (kept.contains(was)) return (index: index, at: at);
      first ??= (index: index, at: at);
    }
    // Every row went elsewhere, as when the order is turned around.
    return first;
  }

  /// Rows came or went above the row at the top of those in sight: while
  /// the page is scrolled into the rows, the rows go where the heights say
  /// and the page scrolls by what keeps [_rowToHold] where it was. Returns
  /// that scroll, or null when nothing moved or the rows start in sight.
  double? _reanchor() {
    final anchor = _anchor;
    if (anchor == null || firstChild == null) return null;
    if (_heights.idAt(_anchorIndex) == anchor) return null;
    final held = _anchored ? _rowToHold() : null;
    _anchor = null;
    if (held == null) return null;
    final (:index, at: was) = held;
    // The rows before it are laid out again from it, backwards, so a row
    // that came above and turns out taller than estimated does not push it.
    var leading = 0;
    for (
      var c = firstChild;
      c != null && indexOf(c) < index;
      c = childAfter(c)
    ) {
      leading++;
    }
    if (leading == childCount) return null;
    collectGarbage(leading, 0);
    if (indexOf(firstChild!) != index) return null;
    final top = _heights.offsetOf(index);
    var at = top;
    for (var c = firstChild; c != null; c = childAfter(c)) {
      (c.parentData! as SliverMultiBoxAdaptorParentData).layoutOffset = at;
      at += c.hasSize ? paintExtentOf(c) : _heights.estimate(indexOf(c));
    }
    // Held on as the rows above it are laid out and measured.
    _anchor = _heights.idAt(index);
    _anchorIndex = index;
    _anchorAt = top;
    // Held while the page scrolls, the extent starts again from the heights.
    _held = null;
    _reported = null;
    final correction = math.max(top - was, -constraints.scrollOffset);
    return correction.abs() > precisionErrorTolerance ? correction : null;
  }

  /// How far the row at the top of those in sight moved in this layout, as
  /// a row above it, laid out in the room kept on either side of the
  /// screen, grew or shrank: the page scrolls by as much, so the rows in
  /// sight hold still. Null when it did not move, or is not laid out.
  double? _anchorMoved() {
    final anchor = _anchor;
    if (anchor == null || !_anchored) return null;
    final index = _heights.indexOf(anchor);
    if (index == null) return null;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      if (indexOf(child) != index) continue;
      final moved = math.max(
        childScrollOffset(child)! - _anchorAt,
        -constraints.scrollOffset,
      );
      if (moved.abs() <= precisionErrorTolerance) return null;
      _anchorAt += moved;
      return moved;
    }
    return null;
  }

  void _anchorRows() {
    final top = constraints.scrollOffset + constraints.overlap;
    _anchor = null;
    _laidIds = _heights.ids;
    _laidAt = {};
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final at = childScrollOffset(child)!;
      if (at + paintExtentOf(child) <= top && childAfter(child) != null) {
        continue;
      }
      final index = indexOf(child);
      if (_laidAt.isEmpty) {
        _anchorIndex = index;
        _anchor = _heights.idAt(index);
        _anchorAt = at;
      }
      _laidAt[index] = at;
    }
  }

  void _shift(double by) {
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final data = child.parentData! as SliverMultiBoxAdaptorParentData;
      data.layoutOffset = data.layoutOffset! + by;
    }
    _anchorAt += by;
  }

  /// The rows are laid out, the page past them or not: they keep where the
  /// page stood, for a reveal to go by, and the row at the top of those in
  /// sight, for the next layout to hold still.
  void _laidOut() {
    laidOut = true;
    laidAt = _position?.pixels ?? double.nan;
    _anchorRows();
  }

  /// Lays out the first row, at [scrollOffset]: where the heights put it at
  /// rest, and at the same fraction of the held extent and of the heights'
  /// while the page scrolls.
  bool _startAt(double scrollOffset) {
    final held = _held;
    final extent = _heights.extent;
    final at = held == null || held <= 0
        ? scrollOffset
        : scrollOffset * extent / held;
    if (at <= 0) return addInitialChild(index: 0, layoutOffset: 0);
    final index = _heights.indexAt(at);
    return addInitialChild(
      index: index,
      layoutOffset: index == 0
          ? 0
          : math.max(0.0, _heights.offsetOf(index) + scrollOffset - at),
    );
  }

  @override
  void performLayout() {
    final constraints = this.constraints;
    childManager.didStartLayout();
    childManager.setDidUnderflow(false);

    if (_position?.isScrollingNotifier.value ?? false) {
      if (_held == null) {
        _held = _reported ?? _heights.extent;
        _heldAt = constraints.scrollOffset;
      }
    } else {
      _held = null;
    }

    if (_reanchor() case final correction?) {
      geometry = SliverGeometry(scrollOffsetCorrection: correction);
      return;
    }

    final scrollOffset = constraints.scrollOffset + constraints.cacheOrigin;
    assert(scrollOffset >= 0.0);
    final remainingExtent = constraints.remainingCacheExtent;
    assert(remainingExtent >= 0.0);
    final targetEndScrollOffset = scrollOffset + remainingExtent;
    final childConstraints = constraints.asBoxConstraints();
    var leadingGarbage = 0;
    var trailingGarbage = 0;
    var reachedEnd = false;

    if (firstChild == null) {
      if (!_startAt(scrollOffset)) {
        geometry = SliverGeometry.zero;
        _reported = 0;
        childManager.didFinishLayout();
        return;
      }
    }

    RenderBox? leadingChildWithLayout, trailingChildWithLayout;
    var earliestUsefulChild = firstChild;

    if (childScrollOffset(firstChild!) == null) {
      var leadingChildrenWithoutLayoutOffset = 0;
      while (earliestUsefulChild != null &&
          childScrollOffset(earliestUsefulChild) == null) {
        earliestUsefulChild = childAfter(earliestUsefulChild);
        leadingChildrenWithoutLayoutOffset += 1;
      }
      collectGarbage(leadingChildrenWithoutLayoutOffset, 0);
      if (firstChild == null) {
        if (!_startAt(scrollOffset)) {
          geometry = SliverGeometry.zero;
          _reported = 0;
          childManager.didFinishLayout();
          return;
        }
      }
    }

    // Far from the rows laid out, start where the heights say. They are
    // laid out again one after the other from the first, wherever a refresh
    // that moved them left their offsets, so that is how far they reach.
    final leading = childScrollOffset(firstChild!)!;
    var trailing = leading;
    for (var c = firstChild; c != null; c = childAfter(c)) {
      trailing += c.hasSize ? paintExtentOf(c) : _heights.estimate(indexOf(c));
    }
    final reach = math.max(constraints.viewportMainAxisExtent, remainingExtent);
    if (scrollOffset > trailing + reach ||
        targetEndScrollOffset < leading - reach) {
      collectGarbage(childCount, 0);
      if (!_startAt(scrollOffset)) {
        geometry = SliverGeometry.zero;
        _reported = 0;
        childManager.didFinishLayout();
        return;
      }
    }

    earliestUsefulChild = firstChild;
    for (
      var earliestScrollOffset = childScrollOffset(earliestUsefulChild!)!;
      earliestScrollOffset > scrollOffset;
      earliestScrollOffset = childScrollOffset(earliestUsefulChild)!
    ) {
      earliestUsefulChild = insertAndLayoutLeadingChild(
        childConstraints,
        parentUsesSize: true,
      );
      if (earliestUsefulChild == null) {
        final childParentData =
            firstChild!.parentData! as SliverMultiBoxAdaptorParentData;
        childParentData.layoutOffset = 0.0;
        if (scrollOffset == 0.0) {
          firstChild!.layout(childConstraints, parentUsesSize: true);
          earliestUsefulChild = firstChild;
          leadingChildWithLayout = earliestUsefulChild;
          trailingChildWithLayout ??= earliestUsefulChild;
          break;
        } else {
          geometry = SliverGeometry(scrollOffsetCorrection: -scrollOffset);
          // The page alone goes there, which is no move of the rows'.
          _anchorAt -= scrollOffset;
          _heldAt -= scrollOffset;
          return;
        }
      }
      final firstChildScrollOffset =
          earliestScrollOffset - paintExtentOf(firstChild!);
      if (firstChildScrollOffset < -precisionErrorTolerance) {
        geometry = SliverGeometry(
          scrollOffsetCorrection: -firstChildScrollOffset,
        );
        final childParentData =
            firstChild!.parentData! as SliverMultiBoxAdaptorParentData;
        childParentData.layoutOffset = 0.0;
        // The rows after it follow it there, and the page with them.
        _anchorAt -= firstChildScrollOffset;
        return;
      }
      final childParentData =
          earliestUsefulChild.parentData! as SliverMultiBoxAdaptorParentData;
      childParentData.layoutOffset = firstChildScrollOffset;
      leadingChildWithLayout = earliestUsefulChild;
      trailingChildWithLayout ??= earliestUsefulChild;
    }

    if (scrollOffset < precisionErrorTolerance) {
      // At the top of the rows, rows that came above the first push it down
      // rather than scroll the page, as the page above the table would
      // move with it.
      while (indexOf(firstChild!) > 0) {
        earliestUsefulChild = insertAndLayoutLeadingChild(
          childConstraints,
          parentUsesSize: true,
        );
        final childParentData =
            firstChild!.parentData! as SliverMultiBoxAdaptorParentData;
        childParentData.layoutOffset = 0.0;
      }
    }

    if (leadingChildWithLayout == null) {
      earliestUsefulChild!.layout(childConstraints, parentUsesSize: true);
      leadingChildWithLayout = earliestUsefulChild;
      trailingChildWithLayout = earliestUsefulChild;
    }

    var inLayoutRange = true;
    var child = earliestUsefulChild;
    var index = indexOf(child!);
    var endScrollOffset = childScrollOffset(child)! + paintExtentOf(child);
    bool advance() {
      if (child == trailingChildWithLayout) inLayoutRange = false;
      child = childAfter(child!);
      if (child == null) inLayoutRange = false;
      index += 1;
      if (!inLayoutRange) {
        if (child == null || indexOf(child!) != index) {
          child = insertAndLayoutChild(
            childConstraints,
            after: trailingChildWithLayout,
            parentUsesSize: true,
          );
          if (child == null) return false;
        } else {
          child!.layout(childConstraints, parentUsesSize: true);
        }
        trailingChildWithLayout = child;
      }
      final childParentData =
          child!.parentData! as SliverMultiBoxAdaptorParentData;
      childParentData.layoutOffset = endScrollOffset;
      endScrollOffset = childScrollOffset(child!)! + paintExtentOf(child!);
      return true;
    }

    while (endScrollOffset < scrollOffset) {
      leadingGarbage += 1;
      if (!advance()) {
        collectGarbage(leadingGarbage - 1, 0);
        for (var c = firstChild; c != null; c = childAfter(c)) {
          _heights.record(indexOf(c), paintExtentOf(c));
        }
        final extent =
            childScrollOffset(lastChild!)! + paintExtentOf(lastChild!);
        geometry = SliverGeometry(scrollExtent: extent, maxPaintExtent: extent);
        _reported = extent;
        if (_held != null) _held = extent;
        _laidOut();
        childManager.didFinishLayout();
        return;
      }
    }

    while (endScrollOffset < targetEndScrollOffset) {
      if (!advance()) {
        reachedEnd = true;
        break;
      }
    }

    if (child != null) {
      child = childAfter(child!);
      while (child != null) {
        trailingGarbage += 1;
        child = childAfter(child!);
      }
    }

    collectGarbage(leadingGarbage, trailingGarbage);

    for (var c = firstChild; c != null; c = childAfter(c)) {
      _heights.record(indexOf(c), paintExtentOf(c));
    }
    assert(debugAssertChildListIsNonEmptyAndContiguous());

    if (_anchorMoved() case final moved?) {
      if (_held case final held?) {
        _held = held + moved;
        _heldAt += moved;
      }
      geometry = SliverGeometry(scrollOffsetCorrection: moved);
      return;
    }

    final firstIndex = indexOf(firstChild!);
    final lead = childScrollOffset(firstChild!)!;
    final double extent;
    final held = _held;
    if (held == null) {
      // At rest: the rows lie where the heights say.
      final shift = _heights.offsetOf(firstIndex) - lead;
      if (shift.abs() > precisionErrorTolerance) {
        _shift(shift);
        geometry = SliverGeometry(scrollOffsetCorrection: shift);
        return;
      }
      extent = reachedEnd ? endScrollOffset : _heights.extent;
    } else {
      // Scrolling: the extent holds, and what lies past the rows laid out
      // comes back to the heights' as the page nears either end.
      final moved = constraints.scrollOffset - _heldAt;
      _heldAt = constraints.scrollOffset;
      if (firstIndex > 0 && moved < 0) {
        final gap = _heights.offsetOf(firstIndex) - lead;
        final shift = gap * math.min(1.0, -moved / (lead - moved));
        if (shift.abs() > precisionErrorTolerance) {
          _shift(shift);
          _held = held + shift;
          _heldAt += shift;
          geometry = SliverGeometry(scrollOffsetCorrection: shift);
          return;
        }
      }
      final lastIndex = indexOf(lastChild!);
      var below = held - endScrollOffset;
      if (reachedEnd || lastIndex == _heights.length - 1) {
        below = 0;
      } else if (moved > 0) {
        final estimated = _heights.extent - _heights.offsetOf(lastIndex + 1);
        below += (estimated - below) * math.min(1.0, moved / (below + moved));
      }
      extent = endScrollOffset + math.max(0.0, below);
      _held = extent;
    }

    final paintExtent = calculatePaintOffset(
      constraints,
      from: lead,
      to: endScrollOffset,
    );
    final cacheExtent = calculateCacheOffset(
      constraints,
      from: lead,
      to: endScrollOffset,
    );
    final targetEndScrollOffsetForPaint =
        constraints.scrollOffset + constraints.remainingPaintExtent;
    geometry = SliverGeometry(
      scrollExtent: extent,
      paintExtent: paintExtent,
      cacheExtent: cacheExtent,
      maxPaintExtent: extent,
      hasVisualOverflow:
          endScrollOffset > targetEndScrollOffsetForPaint ||
          constraints.scrollOffset > 0.0,
    );
    _reported = extent;
    _laidOut();
    if (reachedEnd || indexOf(lastChild!) == childManager.childCount - 1) {
      childManager.setDidUnderflow(true);
    }
    childManager.didFinishLayout();
  }
}

/// How a row of a table that scrolls sideways draws its edges: a [border]
/// past the pinned columns and a shadow from [shade] where columns are
/// scrolled under them, and a shadow at the end where more lie past it.
typedef _RowEdges = ({Color shade, Color border});

/// Where a cell lies in a [_TableRow]: from column [start], across [span].
class _RowSlotData extends ContainerBoxParentData<RenderBox> {
  int start = 0;
  int span = 1;
}

class const _RowSlot({
  required final int start,
  required final int span,
  required super.child,
}) extends ParentDataWidget<_RowSlotData> {
  @override
  void applyParentData(RenderObject renderObject) {
    final data = renderObject.parentData! as _RowSlotData;
    if (data.start == start && data.span == span) return;
    data
      ..start = start
      ..span = span;
    renderObject.parent?.markNeedsLayout();
  }

  @override
  Type get debugTypicalAncestorWidgetClass => _TableRow;
}

/// One row of a sliver table: its cells across the columns, its background
/// and its rule, painted as the grid paints a row. A row [height] high, or,
/// without one, as tall as its tallest cell between [padding] above and
/// below and no less than [minimum]; a [bare] row (a detail) as tall as its
/// content.
///
/// The cells past the [pinned] columns scroll sideways: the header's row
/// drives the scroll through its [offset], the body rows follow
/// [horizontal].
class const _TableRow({
  required final int gridRow,
  required final Map<int, _RenderTableRow> registry,
  required final List<double> widths,
  required final int pinned,
  final ViewportOffset? offset,
  final ScrollController? horizontal,
  required final double? height,
  required final double minimum,
  required final double padding,
  final bool bare = false,
  required final Color? fill,
  required final BorderSide? rule,
  final _RowEdges? edges,
  required super.children,
}) extends MultiChildRenderObjectWidget {
  @override
  _RenderTableRow createRenderObject(BuildContext context) => _RenderTableRow(
    gridRow: gridRow,
    registry: registry,
    widths: widths,
    pinned: pinned,
    offset: offset,
    horizontal: horizontal,
    height: height,
    minimum: minimum,
    padding: padding,
    bare: bare,
    fill: fill,
    rule: rule,
    edges: edges,
    textDirection: Directionality.of(context),
  );

  @override
  void updateRenderObject(BuildContext context, _RenderTableRow renderObject) {
    renderObject
      ..gridRow = gridRow
      ..widths = widths
      ..pinned = pinned
      ..offset = offset
      ..horizontal = horizontal
      ..height = height
      ..minimum = minimum
      ..padding = padding
      ..bare = bare
      ..fill = fill
      ..rule = rule
      ..edges = edges
      ..textDirection = Directionality.of(context);
  }
}

class _RenderTableRow({
  required var int _gridRow,
  required final Map<int, _RenderTableRow> registry,
  required var List<double> _widths,
  required var int _pinned,
  var ViewportOffset? _offset,
  var ScrollController? _horizontal,
  required var double? _height,
  required var double _minimum,
  required var double _padding,
  required var bool _bare,
  required var Color? _fill,
  required var BorderSide? _rule,
  required var _RowEdges? _edges,
  required var TextDirection _textDirection,
}) extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _RowSlotData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _RowSlotData>
    implements _FitSink {
  set gridRow(int value) {
    if (value == _gridRow) return;
    if (attached && identical(registry[_gridRow], this)) {
      registry.remove(_gridRow);
    }
    _gridRow = value;
    if (attached) registry[value] = this;
    markNeedsSemanticsUpdate();
  }

  set widths(List<double> value) {
    if (listEquals(value, _widths)) return;
    _widths = value;
    markNeedsLayout();
  }

  set pinned(int value) {
    if (value == _pinned) return;
    _pinned = value;
    markNeedsLayout();
  }

  set offset(ViewportOffset? value) {
    if (identical(value, _offset)) return;
    if (attached) _offset?.removeListener(_scrolled);
    _offset = value;
    if (attached) value?.addListener(_scrolled);
    markNeedsLayout();
  }

  set horizontal(ScrollController? value) {
    if (identical(value, _horizontal)) return;
    if (attached) _horizontal?.removeListener(_scrolled);
    _horizontal = value;
    if (attached) value?.addListener(_scrolled);
    _scrolled();
  }

  set height(double? value) {
    if (value == _height) return;
    _height = value;
    markNeedsLayout();
  }

  set minimum(double value) {
    if (value == _minimum) return;
    _minimum = value;
    markNeedsLayout();
  }

  @override
  double get padding => _padding;
  set padding(double value) {
    if (value == _padding) return;
    _padding = value;
    markNeedsLayout();
  }

  set bare(bool value) {
    if (value == _bare) return;
    _bare = value;
    markNeedsLayout();
  }

  set fill(Color? value) {
    if (value == _fill) return;
    _fill = value;
    markNeedsPaint();
  }

  set rule(BorderSide? value) {
    if (value == _rule) return;
    _rule = value;
    markNeedsPaint();
  }

  set edges(_RowEdges? value) {
    if (value == _edges) return;
    _edges = value;
    markNeedsPaint();
  }

  set textDirection(TextDirection value) {
    if (value == _textDirection) return;
    _textDirection = value;
    markNeedsLayout();
  }

  /// The fit cells' heights, as they measured their content.
  final _reports = <_RenderFitCell, double>{};

  /// Whether this row is laying its cells out, and so measuring them.
  bool _laying = false;

  bool _remeasureScheduled = false;

  /// The height the row was last laid out at.
  double? _laidOut;

  @override
  void report(_RenderFitCell box, _Cell cell, double height) {
    final before = _reports[box];
    _reports[box] = height;
    if (before != height) _remeasure();
  }

  @override
  void forget(_RenderFitCell box, _Cell cell) {
    if (_reports.remove(box) != null) _remeasure();
  }

  /// A cell measured anew outside the row's layout, as one whose content
  /// changed: the row is laid out again after the frame, as a cell's layout
  /// cannot ask its row for another.
  void _remeasure() {
    if (_laying || _remeasureScheduled) return;
    _remeasureScheduled = true;
    SchedulerBinding.instance
      ..addPostFrameCallback((_) {
        _remeasureScheduled = false;
        if (attached && _measured != _laidOut) markNeedsLayout();
      })
      ..ensureVisualUpdate();
  }

  double get _measured {
    final fixed = _height;
    if (fixed != null) return fixed;
    var tallest = 0.0;
    for (final height in _reports.values) {
      tallest = math.max(tallest, height);
    }
    if (_bare) return tallest.ceilToDouble();
    return math.max(_minimum, (tallest + 2 * _padding).ceilToDouble());
  }

  double get _total => _widths.fold(0.0, (a, w) => a + w);

  double get _pinnedWidth => _widths.take(_pinned).fold(0.0, (a, w) => a + w);

  double get _pixels {
    if (_offset case final offset?) return offset.pixels;
    final horizontal = _horizontal;
    return horizontal != null && horizontal.hasClients
        ? horizontal.position.pixels
        : 0.0;
  }

  bool get _overflows => _total > size.width + 0.5;

  void _scrolled() {
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _RowSlotData) child.parentData = _RowSlotData();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    registry[_gridRow] = this;
    _offset?.addListener(_scrolled);
    _horizontal?.addListener(_scrolled);
  }

  @override
  void detach() {
    if (identical(registry[_gridRow], this)) registry.remove(_gridRow);
    _offset?.removeListener(_scrolled);
    _horizontal?.removeListener(_scrolled);
    super.detach();
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final height = _height;
    if (height == null) {
      assert(
        debugCannotComputeDryLayout(
          reason:
              'A row as tall as its cells measures them as it lays them '
              'out.',
        ),
      );
      return Size.zero;
    }
    return constraints.constrain(Size(constraints.maxWidth, height));
  }

  void _layCells(double height) {
    for (var child = firstChild; child != null; child = childAfter(child)) {
      final data = child.parentData! as _RowSlotData;
      var start = 0.0;
      var width = 0.0;
      for (var c = 0; c < data.start + data.span && c < _widths.length; c++) {
        if (c < data.start) {
          start += _widths[c];
        } else {
          width += _widths[c];
        }
      }
      child.layout(BoxConstraints.tightFor(width: width, height: height));
      data.offset = Offset(
        _textDirection == TextDirection.rtl
            ? constraints.maxWidth - start - width
            : start,
        0,
      );
    }
  }

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    _laying = true;
    try {
      // A pass measures the cells at the height the last one found; a cell
      // whose height follows its width settles in the second.
      var height = _height ?? _laidOut ?? _minimum;
      for (var pass = 0; ; pass++) {
        _layCells(height);
        final measured = _measured;
        if (measured == height) break;
        height = measured;
        if (pass == 2) {
          _layCells(height);
          break;
        }
      }
      _laidOut = height;
      size = constraints.constrain(Size(width, height));
    } finally {
      _laying = false;
    }
    final offset = _offset;
    if (offset != null) {
      offset
        ..applyViewportDimension(size.width)
        ..applyContentDimensions(0, math.max(0.0, _total - size.width));
    }
  }

  bool _scrolls(RenderBox child) =>
      (child.parentData! as _RowSlotData).start >= _pinned;

  /// Where [child] is painted: past the pinned columns, moved by the
  /// horizontal scroll.
  Offset _paintOffsetOf(RenderBox child) {
    final at = (child.parentData! as _RowSlotData).offset;
    if (!_scrolls(child)) return at;
    final pixels = _pixels;
    return at.translate(
      _textDirection == TextDirection.rtl ? pixels : -pixels,
      0,
    );
  }

  /// Where the scrolling cells show: the row past the pinned columns.
  Rect get _scrolledRect {
    final pinned = _pinnedWidth;
    return _textDirection == TextDirection.rtl
        ? Rect.fromLTRB(0, 0, size.width - pinned, size.height)
        : Rect.fromLTRB(pinned, 0, size.width, size.height);
  }

  final _clip = LayerHandle<ClipRectLayer>();

  void _paintDecoration(Canvas canvas, Rect rect) {
    if (rect.isEmpty) return;
    if (_fill case final fill?) canvas.drawRect(rect, Paint()..color = fill);
    if (_rule case final rule?) Border(bottom: rule).paint(canvas, rect);
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final pinned = _pinnedWidth;
    final rtl = _textDirection == TextDirection.rtl;
    // As the grid paints a row: its pinned part and its scrolled part apart,
    // each over its cells.
    final scrolledEnd = math.min(size.width, _total - _pixels);
    final scrolledDecoration = rtl
        ? Rect.fromLTRB(
            size.width - scrolledEnd,
            0,
            size.width - pinned,
            size.height,
          )
        : Rect.fromLTRB(pinned, 0, scrolledEnd, size.height);
    final pinnedDecoration = rtl
        ? Rect.fromLTRB(size.width - pinned, 0, size.width, size.height)
        : Rect.fromLTRB(0, 0, pinned, size.height);
    final canvas = context.canvas;
    _paintDecoration(canvas, scrolledDecoration.shift(offset));
    _paintDecoration(canvas, pinnedDecoration.shift(offset));

    void paintScrolled(PaintingContext context, Offset offset) {
      for (var child = firstChild; child != null; child = childAfter(child)) {
        if (_scrolls(child)) {
          context.paintChild(child, offset + _paintOffsetOf(child));
        }
      }
    }

    if (_overflows) {
      _clip.layer = context.pushClipRect(
        needsCompositing,
        offset,
        _scrolledRect,
        paintScrolled,
        oldLayer: _clip.layer,
      );
    } else {
      _clip.layer = null;
      paintScrolled(context, offset);
    }
    for (var child = firstChild; child != null; child = childAfter(child)) {
      if (!_scrolls(child)) {
        context.paintChild(child, offset + _paintOffsetOf(child));
      }
    }
    if (_edges case final edges? when _overflows) {
      _paintEdges(context.canvas, offset, edges);
    }
  }

  /// The grid's [_ScrollEdges], drawn a row at a time.
  void _paintEdges(Canvas canvas, Offset offset, _RowEdges edges) {
    const width = _ScrollEdges._shadowWidth;
    final rtl = _textDirection == TextDirection.rtl;
    Rect span(double start, double extent) => Rect.fromLTWH(
      rtl ? size.width - start - extent : start,
      0,
      extent,
      size.height,
    ).shift(offset);
    void shadow(Rect rect, {required bool fromStart}) {
      const start = AlignmentDirectional.centerStart;
      const end = AlignmentDirectional.centerEnd;
      canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: fromStart ? start : end,
            end: fromStart ? end : start,
            colors: [edges.shade, edges.shade.withValues(alpha: 0)],
          ).createShader(rect, textDirection: _textDirection),
      );
    }

    final pixels = _pixels;
    final pinned = _pinnedWidth;
    if (pixels > 0.5 && pinned > 0) {
      canvas.drawRect(span(pinned - 1, 1), Paint()..color = edges.border);
      shadow(span(pinned, width), fromStart: true);
    }
    if (pixels < _total - size.width - 0.5) {
      shadow(span(size.width - width, width), fromStart: false);
    }
  }

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    final at = _paintOffsetOf(child);
    transform.translateByDouble(at.dx, at.dy, 0, 1);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    bool hit(RenderBox child) => result.addWithPaintOffset(
      offset: _paintOffsetOf(child),
      position: position,
      hitTest: (result, transformed) =>
          child.hitTest(result, position: transformed),
    );
    // The pinned cells lie over the scrolled ones.
    for (var child = lastChild; child != null; child = childBefore(child)) {
      if (!_scrolls(child) && hit(child)) return true;
    }
    if (_overflows && !_scrolledRect.contains(position)) return false;
    for (var child = lastChild; child != null; child = childBefore(child)) {
      if (_scrolls(child) && hit(child)) return true;
    }
    return false;
  }

  /// What scrolls the cells past the pinned columns: the header's own
  /// offset, or the header's position the body rows follow.
  ViewportOffset? get _scroller {
    if (_offset case final offset?) return offset;
    final horizontal = _horizontal;
    return horizontal != null && horizontal.hasClients
        ? horizontal.position
        : null;
  }

  /// Brings a cell scrolled away sideways back past the pinned columns, by
  /// as little as shows it, as the grid's viewport does, then asks the page
  /// for the row.
  @override
  void showOnScreen({
    RenderObject? descendant,
    Rect? rect,
    Duration duration = Duration.zero,
    // token-literal: RenderObject.showOnScreen's own default
    Curve curve = Curves.ease,
  }) {
    var shown = rect;
    var target = descendant;
    final scroller = _scroller;
    if (descendant != null && hasSize && _overflows && scroller != null) {
      RenderObject cell = descendant;
      while (cell.parent != null && cell.parent != this) {
        cell = cell.parent!;
      }
      if (cell.parent == this && _scrolls(cell as RenderBox)) {
        var at = MatrixUtils.transformRect(
          descendant.getTransformTo(this),
          rect ?? descendant.paintBounds,
        );
        final room = _scrolledRect;
        final delta = at.left < room.left
            ? at.left - room.left
            : at.right > room.right
            ? math.min(at.right - room.right, at.left - room.left)
            : 0.0;
        if (delta != 0) {
          final rtl = _textDirection == TextDirection.rtl;
          var to = scroller.pixels + (rtl ? -delta : delta);
          if (scroller case final ScrollPosition position) {
            to = to.clamp(position.minScrollExtent, position.maxScrollExtent);
          }
          final moved = to - scroller.pixels;
          if (moved != 0) {
            if (duration == Duration.zero) {
              scroller.jumpTo(to);
            } else {
              scroller.animateTo(to, duration: duration, curve: curve);
            }
            at = at.translate(rtl ? moved : -moved, 0);
          }
        }
        shown = at;
        target = this;
      }
    }
    super.showOnScreen(
      descendant: target,
      rect: shown,
      duration: duration,
      curve: curve,
    );
  }

  @override
  Rect? describeApproximatePaintClip(RenderObject child) =>
      _overflows && _scrolls(child as RenderBox) ? _scrolledRect : null;

  /// The whole row, as a viewport keeps what it built past its edges: the
  /// cells scrolled away sideways stay in the semantics tree, hidden, for
  /// assistive technology to bring back.
  @override
  Rect? describeSemanticsClip(RenderObject? child) =>
      _overflows && child is RenderBox && _scrolls(child)
      ? Rect.fromLTRB(-_total, 0, size.width + _total, size.height)
      : null;

  @override
  void describeSemanticsConfiguration(SemanticsConfiguration config) {
    super.describeSemanticsConfiguration(config);
    config
      ..isSemanticBoundary = true
      ..explicitChildNodes = true
      ..role = SemanticsRole.row
      ..indexInParent = _gridRow;
  }
}

/// The hover of a body row, by the grid row it is now: a refresh that
/// renumbers the row under a still pointer moves the hover with it, as the
/// pointer enters nothing new.
class const _RowHover({
  required final int row,
  required final ValueChanged<int> onEnter,
  required final ValueChanged<int> onExit,
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<_RowHover> createState() => _RowHoverState();
}

class _RowHoverState extends State<_RowHover> {
  bool _inside = false;

  @override
  void didUpdateWidget(_RowHover old) {
    super.didUpdateWidget(old);
    if (!_inside || old.row == widget.row) return;
    // The rows change in a build, where a cell cannot be told to rebuild.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted && _inside) widget.onEnter(widget.row);
    });
  }

  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) {
      _inside = true;
      widget.onEnter(widget.row);
    },
    onExit: (_) {
      _inside = false;
      widget.onExit(widget.row);
    },
    child: widget.child,
  );
}

/// A body row of a sliver table: while the table is wider than its sliver
/// ([enabled]), a horizontal drag or wheel on it scrolls the columns, as on
/// the header, which drives them.
class const _FollowHorizontal({
  required final ScrollController controller,
  required final bool enabled,
  required final Widget child,
}) extends StatefulWidget {
  @override
  State<_FollowHorizontal> createState() => _FollowHorizontalState();
}

class _FollowHorizontalState extends State<_FollowHorizontal> {
  Drag? _drag;

  ScrollPosition? get _position =>
      widget.enabled && widget.controller.hasClients
      ? widget.controller.position
      : null;

  /// A sideways wheel or trackpad scroll, taken as the header's Scrollable
  /// takes one: only where it moves the columns, so one at their end goes
  /// on to whatever lies under the table.
  void _onPointerSignal(PointerSignalEvent event) {
    final position = _position;
    if (event is! PointerScrollEvent || position == null) return;
    var dx = event.scrollDelta.dx;
    if (dx == 0 &&
        event.kind == PointerDeviceKind.mouse &&
        HardwareKeyboard.instance.isShiftPressed) {
      dx = event.scrollDelta.dy;
    }
    if (dx == 0 || event.scrollDelta.dy.abs() > dx.abs()) return;
    final delta = position.axisDirection == AxisDirection.left ? -dx : dx;
    final target = (position.pixels + delta).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    if (target == position.pixels) return;
    GestureBinding.instance.pointerSignalResolver.register(
      event,
      (_) => position.pointerScroll(delta),
    );
  }

  @override
  void didUpdateWidget(_FollowHorizontal old) {
    super.didUpdateWidget(old);
    if (!widget.enabled) _drag?.cancel();
  }

  @override
  void dispose() {
    // A drag the row's going leaves unfinished would hold the columns.
    _drag?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final devices = ScrollConfiguration.of(context).dragDevices;
    return Listener(
      onPointerSignal: _onPointerSignal,
      child: RawGestureDetector(
        excludeFromSemantics: true,
        gestures: {
          if (widget.enabled)
            HorizontalDragGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<
                  HorizontalDragGestureRecognizer
                >(
                  () => HorizontalDragGestureRecognizer(
                    supportedDevices: devices,
                  ),
                  (recognizer) {
                    recognizer
                      ..supportedDevices = devices
                      ..onStart = (details) {
                        _drag = _position?.drag(details, () => _drag = null);
                      }
                      ..onUpdate = (details) {
                        _drag?.update(details);
                      }
                      ..onEnd = (details) {
                        _drag?.end(details);
                      }
                      ..onCancel = () {
                        _drag?.cancel();
                      };
                  },
                ),
        },
        child: widget.child,
      ),
    );
  }
}
