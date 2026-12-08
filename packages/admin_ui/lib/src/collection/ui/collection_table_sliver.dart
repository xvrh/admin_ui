part of 'collection_table.dart';

// SPIKE: CollectionTable as a sliver ([CollectionTable.sliver]).
//
// TableView is a box viewport with no sliver form, so a sliver table cannot
// reuse it. What it reuses is everything above the viewport: the state, the
// keyboard, the signals and every cell, built by the same [_CellKit]. What it
// replaces is the viewport: a row is a [_TableRow], which lays its cells out
// across the columns, and the rows are an [_EstimatedSliverList], which
// builds them as they come into view.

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
    _sliverIndexByKey = {for (var i = 0; i < ids.length; i++) ids[i]: i};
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
    Widget body = _EstimatedSliverList(
      heights: _sliverHeights,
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
            key is ValueKey<Object?> ? _sliverIndexByKey[key.value] : null,
        addAutomaticKeepAlives: false,
        addSemanticIndexes: false,
      ),
    );
    if (_stale) {
      // Dims the rows, not the header, and keeps them from taking taps
      // until the new ones land.
      body = SliverIgnorePointer(
        sliver: DecoratedSliver(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            // token-literal: the veil over stale rows
            color: colors.surface.withValues(alpha: 0.45),
          ),
          sliver: body,
        ),
      );
    }

    if (widget.rowMenu == null) {
      _rowMenu = null;
      _browserMenu.over = false;
    }
    return SliverMainAxisGroup(
      slivers: [
        SliverSemantics(
          container: true,
          explicitChildNodes: true,
          role: SemanticsRole.table,
          sliver: SliverMainAxisGroup(
            slivers: [
              SliverPersistentHeader(
                pinned: true,
                delegate: _PinnedRow(
                  extent: _headerHeight,
                  child: _sliverHeader(context, kit, showLoading: showLoading),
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
            children: cells,
          ),
        ),
      ),
    );
    final hasRowMenu = widget.rowMenu != null;
    if (!showLoading && !hasRowMenu) return header;
    return Stack(
      children: [
        header,
        if (hasRowMenu)
          // The row menu opens at a point, so its anchor need only be on
          // screen while a row is: over the header, which sticks, keeping
          // its pointers as the grid's anchor does. It has nothing to
          // announce, and the table's children are all rows; the menu's
          // content lies in the overlay.
          Positioned.fill(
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
      children: slots,
    );
    if (!skeleton && group == null && detail == null) {
      child = MouseRegion(
        // Guarded: the mouse tracker can deliver a hover callback in the
        // frame after this table is disposed (a row tap navigates away).
        onEnter: (_) {
          if (!mounted) return;
          _signals.hoveredRow = row;
          if (widget.rowMenu != null) _browserMenu.over = true;
        },
        onExit: (_) {
          if (!mounted) return;
          if (_signals.hoveredRow == row) _signals.hoveredRow = null;
          _browserMenu.over = false;
        },
        child: child,
      );
    }
    if (overflows) {
      child = _FollowHorizontal(controller: _horizontal, child: child);
    }
    return Listener(
      key: ValueKey<Object?>(id),
      onPointerDown: _onPointerDown,
      child: child,
    );
  }

  /// Scrolls the page to show [cell]'s row under the header that sticks
  /// over it, with the group's row that heads it where both fit. A row not
  /// laid out yet is first scrolled to by the heights known or estimated,
  /// from the nearest row that is, and shown exactly once it is.
  ///
  /// It measures where the rows are painted rather than asking
  /// [RenderObject.showOnScreen]: [SliverMainAxisGroup] takes the pinned
  /// header off a child's scroll offset, which reveals a row's top under the
  /// header but stops a row's bottom one header short of the viewport's
  /// bottom.
  void _revealInSliver(_Cell cell, [int attempt = 0]) {
    final position = Scrollable.maybeOf(context)?.position;
    if (position == null || !position.hasViewportDimension) return;
    final room = position.viewportDimension;
    final row = cell.row;
    final header = _rowBoxes[0];
    if (header == null || !header.attached || !header.hasSize) return;
    final viewport = RenderAbstractViewport.of(header) as RenderBox;
    double topOf(RenderBox box) =>
        box.localToGlobal(Offset.zero, ancestor: viewport).dy;
    // Where the rows stop being hidden: under the header, pinned or not.
    final cover = math.max(0.0, topOf(header) + header.size.height);
    void show(double top, double extent, {required double cover}) {
      final above = _groups.containsKey(row - 1) ? _extentOf(row - 1) : 0.0;
      final lead = row > 0 && extent + above <= room - cover ? above : 0.0;
      var delta = 0.0;
      if (top - lead < cover) {
        delta = top - lead - cover;
      } else if (top + extent > room) {
        delta = math.min(top + extent - room, top - lead - cover);
      }
      if (delta != 0) position.jumpTo(position.pixels + delta);
    }

    if (row == 0) {
      show(topOf(header), header.size.height, cover: 0);
      return;
    }
    final box = _rowBoxes[row];
    if (box != null && box.attached && box.hasSize) {
      show(topOf(box), box.size.height, cover: cover);
      return;
    }
    if (attempt >= 4) return;
    _RenderTableRow? near;
    var nearRow = 0;
    for (final MapEntry(key: r, value: b) in _rowBoxes.entries) {
      if (r == 0 || !b.attached || !b.hasSize) continue;
      if (near == null || (r - row).abs() < (nearRow - row).abs()) {
        near = b;
        nearRow = r;
      }
    }
    if (near == null) return;
    var delta = 0.0;
    for (var r = math.min(row, nearRow); r < math.max(row, nearRow); r++) {
      delta += _extentOf(r);
    }
    if (row < nearRow) delta = -delta;
    show(topOf(near) + delta, _extentOf(row), cover: cover);
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) _revealInSliver(cell, attempt + 1);
    });
  }
}

/// Builds a sliver from its cross axis extent alone: a [SliverLayoutBuilder]
/// would build the table anew on every scroll, its constraints changing
/// with the scroll offset.
/// The header row, pinned to the top of the viewport while the table is in
/// it. Unlike [PinnedHeaderSliver], it adds no semantics node of its own,
/// so the header's row is a child of the table's node.
class _PinnedRow extends SliverPersistentHeaderDelegate {
  _PinnedRow({required this.extent, required this.child});

  final double extent;
  final Widget child;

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

class _SliverWidthBuilder extends AbstractLayoutBuilder<double> {
  @override
  final Widget Function(BuildContext context, double width) builder;

  const _SliverWidthBuilder({required this.builder});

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

/// What a sliver table knows of its body rows' heights: each one measured
/// as it was laid out, by the row's identity so a refresh that moves rows
/// keeps them, and the average of those for a row never laid out.
class _SliverHeights {
  final _measured = <Object?, double>{};
  List<Object?> _ids = const [];
  List<double?> _fixed = const [];
  double _fallback = 0;
  double _sum = 0;
  int _count = 0;

  int get length => _ids.length;

  void configure({
    required List<Object?> ids,
    required List<double?> fixed,
    required double fallback,
  }) {
    _ids = ids;
    _fixed = fixed;
    _fallback = fallback;
    _sum = 0;
    _count = 0;
    for (var i = 0; i < ids.length; i++) {
      if (fixed[i] != null) continue;
      final height = _measured[ids[i]];
      if (height == null) continue;
      _sum += height;
      _count++;
    }
  }

  void clear() {
    _measured.clear();
    _sum = 0;
    _count = 0;
  }

  /// The height of a row never laid out: the measured rows' average.
  double get average => _count == 0 ? _fallback : _sum / _count;

  double? known(int index) => _fixed[index] ?? _measured[_ids[index]];

  double estimate(int index) =>
      index < 0 || index >= length ? _fallback : known(index) ?? average;

  void record(int index, double height) {
    if (index >= length || _fixed[index] != null) return;
    final id = _ids[index];
    final before = _measured[id];
    if (before == height) return;
    _measured[id] = height;
    if (before == null) {
      _sum += height;
      _count++;
    } else {
      _sum += height - before;
    }
  }

  /// Where row [index] starts, by the heights known or estimated.
  double offsetOf(int index) {
    var offset = 0.0;
    for (var i = 0; i < index && i < length; i++) {
      offset += estimate(i);
    }
    return offset;
  }

  /// The row at [offset], by the heights known or estimated.
  int indexAt(double offset) {
    var top = 0.0;
    for (var i = 0; i < length; i++) {
      final extent = estimate(i);
      if (top + extent > offset) return i;
      top += extent;
    }
    return math.max(0, length - 1);
  }

  /// The rows after [index] together.
  double extentAfter(int index) {
    var extent = 0.0;
    for (var i = index + 1; i < length; i++) {
      extent += estimate(i);
    }
    return extent;
  }
}

/// A list of rows of their own heights, as a [SliverList], that jumps
/// rather than walks: a [SliverList] asked for an offset far from the rows
/// it has laid out builds and lays out every row on the way to it, where
/// this one starts at the row the heights known or estimated put there.
class _EstimatedSliverList extends SliverMultiBoxAdaptorWidget {
  final _SliverHeights heights;

  const _EstimatedSliverList({required super.delegate, required this.heights});

  @override
  SliverMultiBoxAdaptorElement createElement() =>
      SliverMultiBoxAdaptorElement(this, replaceMovedChildren: true);

  @override
  _RenderEstimatedSliverList createRenderObject(BuildContext context) =>
      _RenderEstimatedSliverList(
        childManager: context as SliverMultiBoxAdaptorElement,
        heights: heights,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderEstimatedSliverList renderObject,
  ) {
    renderObject.heights = heights;
  }
}

/// [RenderSliverList]'s layout, with two changes: an offset farther than a
/// screen from the rows laid out drops them and starts at the row the
/// heights put there; and the extent past the last row is the heights' sum,
/// measured where known.
class _RenderEstimatedSliverList extends RenderSliverMultiBoxAdaptor {
  _RenderEstimatedSliverList({
    required super.childManager,
    required this._heights,
  });

  _SliverHeights _heights;
  set heights(_SliverHeights value) {
    if (identical(value, _heights)) return;
    _heights = value;
    markNeedsLayout();
  }

  bool _startAt(double scrollOffset) {
    final index = scrollOffset <= 0 ? 0 : _heights.indexAt(scrollOffset);
    return addInitialChild(
      index: index,
      layoutOffset: _heights.offsetOf(index),
    );
  }

  @override
  void performLayout() {
    final constraints = this.constraints;
    childManager.didStartLayout();
    childManager.setDidUnderflow(false);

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
          childManager.didFinishLayout();
          return;
        }
      }
    }

    // The change: far from the rows laid out, start where the heights say.
    final last = lastChild!;
    final lastOffset = childScrollOffset(last);
    if (lastOffset != null && last.hasSize) {
      final leading = childScrollOffset(firstChild!)!;
      final trailing = lastOffset + paintExtentOf(last);
      final reach = math.max(
        constraints.viewportMainAxisExtent,
        remainingExtent,
      );
      if (scrollOffset > trailing + reach ||
          targetEndScrollOffset < leading - reach) {
        collectGarbage(childCount, 0);
        if (!_startAt(scrollOffset)) {
          geometry = SliverGeometry.zero;
          childManager.didFinishLayout();
          return;
        }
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
        return;
      }
      final childParentData =
          earliestUsefulChild.parentData! as SliverMultiBoxAdaptorParentData;
      childParentData.layoutOffset = firstChildScrollOffset;
      leadingChildWithLayout = earliestUsefulChild;
      trailingChildWithLayout ??= earliestUsefulChild;
    }

    if (scrollOffset < precisionErrorTolerance) {
      while (indexOf(firstChild!) > 0) {
        final earliestScrollOffset = childScrollOffset(firstChild!)!;
        earliestUsefulChild = insertAndLayoutLeadingChild(
          childConstraints,
          parentUsesSize: true,
        );
        final firstChildScrollOffset =
            earliestScrollOffset - paintExtentOf(firstChild!);
        final childParentData =
            firstChild!.parentData! as SliverMultiBoxAdaptorParentData;
        childParentData.layoutOffset = 0.0;
        if (firstChildScrollOffset < -precisionErrorTolerance) {
          geometry = SliverGeometry(
            scrollOffsetCorrection: -firstChildScrollOffset,
          );
          return;
        }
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
        final extent =
            childScrollOffset(lastChild!)! + paintExtentOf(lastChild!);
        geometry = SliverGeometry(scrollExtent: extent, maxPaintExtent: extent);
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
    final estimatedMaxScrollOffset = reachedEnd
        ? endScrollOffset
        : endScrollOffset + _heights.extentAfter(indexOf(lastChild!));
    final paintExtent = calculatePaintOffset(
      constraints,
      from: childScrollOffset(firstChild!)!,
      to: endScrollOffset,
    );
    final cacheExtent = calculateCacheOffset(
      constraints,
      from: childScrollOffset(firstChild!)!,
      to: endScrollOffset,
    );
    final targetEndScrollOffsetForPaint =
        constraints.scrollOffset + constraints.remainingPaintExtent;
    geometry = SliverGeometry(
      scrollExtent: estimatedMaxScrollOffset,
      paintExtent: paintExtent,
      cacheExtent: cacheExtent,
      maxPaintExtent: estimatedMaxScrollOffset,
      hasVisualOverflow:
          endScrollOffset > targetEndScrollOffsetForPaint ||
          constraints.scrollOffset > 0.0,
    );
    if (estimatedMaxScrollOffset == endScrollOffset) {
      childManager.setDidUnderflow(true);
    }
    childManager.didFinishLayout();
  }
}

/// Where a cell lies in a [_TableRow]: from column [start], across [span].
class _RowSlotData extends ContainerBoxParentData<RenderBox> {
  int start = 0;
  int span = 1;
}

class _RowSlot extends ParentDataWidget<_RowSlotData> {
  final int start;
  final int span;

  const _RowSlot({
    required this.start,
    required this.span,
    required super.child,
  });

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
class _TableRow extends MultiChildRenderObjectWidget {
  final int gridRow;
  final Map<int, _RenderTableRow> registry;
  final List<double> widths;
  final int pinned;
  final ViewportOffset? offset;
  final ScrollController? horizontal;
  final double? height;
  final double minimum;
  final double padding;
  final bool bare;
  final Color? fill;
  final BorderSide? rule;

  const _TableRow({
    required this.gridRow,
    required this.registry,
    required this.widths,
    required this.pinned,
    this.offset,
    this.horizontal,
    required this.height,
    required this.minimum,
    required this.padding,
    this.bare = false,
    required this.fill,
    required this.rule,
    required super.children,
  });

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
      ..textDirection = Directionality.of(context);
  }
}

class _RenderTableRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _RowSlotData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _RowSlotData>
    implements _FitSink {
  _RenderTableRow({
    required this._gridRow,
    required this.registry,
    required this._widths,
    required this._pinned,
    this._offset,
    this._horizontal,
    required this._height,
    required this._minimum,
    required this._padding,
    required this._bare,
    required this._fill,
    required this._rule,
    required this._textDirection,
  });

  final Map<int, _RenderTableRow> registry;

  int _gridRow;
  set gridRow(int value) {
    if (value == _gridRow) return;
    if (attached && identical(registry[_gridRow], this)) {
      registry.remove(_gridRow);
    }
    _gridRow = value;
    if (attached) registry[value] = this;
    markNeedsSemanticsUpdate();
  }

  List<double> _widths;
  set widths(List<double> value) {
    if (listEquals(value, _widths)) return;
    _widths = value;
    markNeedsLayout();
  }

  int _pinned;
  set pinned(int value) {
    if (value == _pinned) return;
    _pinned = value;
    markNeedsLayout();
  }

  ViewportOffset? _offset;
  set offset(ViewportOffset? value) {
    if (identical(value, _offset)) return;
    if (attached) _offset?.removeListener(_scrolled);
    _offset = value;
    if (attached) value?.addListener(_scrolled);
    markNeedsLayout();
  }

  ScrollController? _horizontal;
  set horizontal(ScrollController? value) {
    if (identical(value, _horizontal)) return;
    if (attached) _horizontal?.removeListener(_scrolled);
    _horizontal = value;
    if (attached) value?.addListener(_scrolled);
    markNeedsPaint();
  }

  double? _height;
  set height(double? value) {
    if (value == _height) return;
    _height = value;
    markNeedsLayout();
  }

  double _minimum;
  set minimum(double value) {
    if (value == _minimum) return;
    _minimum = value;
    markNeedsLayout();
  }

  double _padding;
  @override
  double get padding => _padding;
  set padding(double value) {
    if (value == _padding) return;
    _padding = value;
    markNeedsLayout();
  }

  bool _bare;
  set bare(bool value) {
    if (value == _bare) return;
    _bare = value;
    markNeedsLayout();
  }

  Color? _fill;
  set fill(Color? value) {
    if (value == _fill) return;
    _fill = value;
    markNeedsPaint();
  }

  BorderSide? _rule;
  set rule(BorderSide? value) {
    if (value == _rule) return;
    _rule = value;
    markNeedsPaint();
  }

  TextDirection _textDirection;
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
  Size computeDryLayout(BoxConstraints constraints) => constraints.constrain(
    Size(constraints.maxWidth, _height ?? _laidOut ?? _minimum),
  );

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

  @override
  Rect? describeApproximatePaintClip(RenderObject child) =>
      _overflows && _scrolls(child as RenderBox) ? _scrolledRect : null;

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

/// A body row of a table wider than its sliver: a horizontal drag or wheel
/// on it scrolls the columns, as on the header, which drives them.
class _FollowHorizontal extends StatefulWidget {
  final ScrollController controller;
  final Widget child;

  const _FollowHorizontal({required this.controller, required this.child});

  @override
  State<_FollowHorizontal> createState() => _FollowHorizontalState();
}

class _FollowHorizontalState extends State<_FollowHorizontal> {
  Drag? _drag;

  ScrollPosition? get _position =>
      widget.controller.hasClients ? widget.controller.position : null;

  void _onPointerSignal(PointerSignalEvent event) {
    final position = _position;
    if (event is! PointerScrollEvent || position == null) return;
    var dx = event.scrollDelta.dx;
    if (dx == 0 && HardwareKeyboard.instance.isShiftPressed) {
      dx = event.scrollDelta.dy;
    }
    if (dx == 0 || event.scrollDelta.dy.abs() > dx.abs()) return;
    final delta = position.axisDirection == AxisDirection.left ? -dx : dx;
    GestureBinding.instance.pointerSignalResolver.register(
      event,
      (_) => position.pointerScroll(delta),
    );
  }

  @override
  Widget build(BuildContext context) {
    final devices = ScrollConfiguration.of(context).dragDevices;
    return Listener(
      onPointerSignal: _onPointerSignal,
      child: RawGestureDetector(
        excludeFromSemantics: true,
        gestures: {
          HorizontalDragGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<
                HorizontalDragGestureRecognizer
              >(
                () =>
                    HorizontalDragGestureRecognizer(supportedDevices: devices),
                (recognizer) {
                  recognizer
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
