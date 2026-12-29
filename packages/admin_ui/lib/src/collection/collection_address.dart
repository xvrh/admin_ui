/// @docImport 'collection.dart';
library;

import 'dart:async';

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart';

import 'collection_controller.dart';
import 'filter.dart';
import 'saved_view.dart';
import 'saved_views_controller.dart';

/// Keeps what a list shows in the address of its page, so that a reload and
/// the browser's back button find it again, and a copied link opens the same
/// list for someone else: the filters, the sort, the search, the page, the
/// rows per page and the saved view.
///
/// ```text
/// /orders?status.in=paid~packed&total.min=50&sort=-placedAt&page=2
/// ```
///
/// It knows no router. The page hands it the query parameters of its address
/// as it opens and whenever they change ([follow]), and writes to the
/// address what [onChanged] hands back:
///
/// ```dart
/// late final _orders = CollectionController<Order>(
///   autoLoad: false,
///   fetcher: api.listOrders,
/// );
/// late final CollectionAddress<Order> _address;
///
/// @override
/// void initState() {
///   super.initState();
///   _address = CollectionAddress(
///     collection: _orders,
///     parameters: widget.parameters,
///     onChanged: widget.onParameters,
///   );
/// }
///
/// @override
/// void didUpdateWidget(OrdersPage oldWidget) {
///   super.didUpdateWidget(oldWidget);
///   _address.follow(widget.parameters);
/// }
/// ```
///
/// Make the controller with `autoLoad: false`: it is then read once, as the
/// address says, where one that reads as it is made reads twice.
///
/// **What is written** is what differs from how the list opens: from its
/// saved view, or from the query its controller was made with. A list left
/// as it opened adds nothing to the address. The parameters are:
///
/// - `status.in=paid~packed`, an [OptionsFilter]; `customer.has=ada`, a
///   [TextFilter]; `total.min=10` and `total.max=50`, a [NumberRangeFilter];
///   `placedAt.from=2026-01-05` and `placedAt.to=2026-01-31`, a
///   [DateRangeFilter]; `paid.is=yes`, a [BoolFilter].
/// - `sort=total`, or `sort=-total` from the highest; `sort=-` for none.
/// - `q=ada`, the search; `page=2`, counted from 1; `size=50`.
/// - `saved=late`, the id of a saved view; `saved=-` for none of them, in a
///   list that opens on a default view.
///
/// [CollectionQuery.advanced] is not written: only the app can put it in
/// words.
///
/// **Saved views.** With [savedViews], the address names the active view and
/// adds the filters and the sort only once they differ from the view's. A
/// view of the person's own ([SavedViewScope.personal]) has them in any case,
/// so its link works for someone who does not have that view. The default
/// view is the list as it opens, and is named only once it is changed: an
/// address that says nothing opens the default view of whoever follows it.
///
/// An address is typed, shared and kept for years: what it holds that makes
/// no sense is left out, and [fields] leaves out the fields a list no longer
/// has. The search is in it too, and so in the browser's history.
class CollectionAddress<T> {
  final CollectionController<T> collection;

  /// The list's saved views, when it has some. Make the address in the same
  /// breath as this controller, before it has read its views.
  final SavedViewsController<T>? savedViews;

  /// Told the list's new parameters once they changed, to be written to the
  /// address beside the page's own. They hold everything the list has to
  /// say, so they replace the ones before.
  ///
  /// Replace the browser's entry instead of adding one (`Router.neglect`,
  /// or your router's `replace`): the back button then leaves the list,
  /// where it would take back one filter at a time. Write nothing while the
  /// address is another page's, as when a list kept under a record's page
  /// refreshes.
  final ValueChanged<Map<String, String>> onChanged;

  /// The fields the list filters and sorts by. A parameter about any other
  /// is ignored, so that a link from before a field was renamed opens the
  /// list without that filter, not on an error. Null takes every field.
  final Set<FieldId>? fields;

  /// The query the controller was made with, which the list opens on when
  /// neither its address nor a default view says otherwise.
  final ViewState _initial;

  /// What the address holds, or is about to: the parameters last asked for,
  /// on either side.
  Map<String, String> _address;

  /// The parameters the page last handed over, which it hands over again
  /// each time it rebuilds.
  Map<String, String> _followed;

  /// What [onChanged] was given and [follow] has not brought back yet. A
  /// router may take a moment to do so: it is no news then, though the list
  /// has moved on meanwhile.
  final _sent = <Map<String, String>>[];

  var _scheduled = false;
  var _disposed = false;

  /// Shows in [collection] what [parameters] say, the query parameters of
  /// the page's address. The page's own, which name nothing a list has, may
  /// be among them.
  factory CollectionAddress({
    required CollectionController<T> collection,
    required Map<String, String> parameters,
    required ValueChanged<Map<String, String>> onChanged,
    SavedViewsController<T>? savedViews,
    Set<FieldId>? fields,
  }) => CollectionAddress._(
    collection,
    savedViews,
    onChanged,
    fields,
    _listOnly(parameters, fields),
  );

  CollectionAddress._(
    this.collection,
    this.savedViews,
    this.onChanged,
    this.fields,
    Map<String, String> parameters,
  ) : assert(
        savedViews == null || identical(savedViews.collection, collection),
        'savedViews must be the views of the collection',
      ),
      _initial = ViewState.from(collection.query),
      _address = parameters,
      _followed = parameters {
    savedViews?.onViewsRead = _onViewsRead;
    _source.addListener(_onSource);
    _show(_address);
  }

  /// The views controller also notifies of its collection's changes.
  Listenable get _source => savedViews ?? collection;

  /// Shows what [parameters] say, where the address changed other than
  /// through [onChanged]: the browser's back button, a link to the same
  /// page. Call it from `didUpdateWidget`; it does nothing with parameters
  /// it has already been given, nor with the ones it asked for itself.
  void follow(Map<String, String> parameters) {
    final asked = _listOnly(parameters, fields);
    if (mapEquals(asked, _followed)) {
      // Changed and changed back before the page rebuilt: nothing is due.
      if (_sent.isNotEmpty && mapEquals(asked, _sent.last)) _sent.clear();
      return;
    }
    _followed = asked;
    final echo = _sent.lastIndexWhere((sent) => mapEquals(sent, asked));
    if (echo >= 0) {
      _sent.removeRange(0, echo + 1);
      return;
    }
    _sent.clear();
    if (mapEquals(asked, _address)) return;
    _address = asked;
    _show(asked);
  }

  /// The parameters that open a list on [query], for a link to it from
  /// elsewhere, such as a tile that counts the unpaid orders:
  ///
  /// ```dart
  /// Uri(
  ///   path: '/orders',
  ///   queryParameters: CollectionAddress.parametersOf(
  ///     const CollectionQuery(filters: [OptionsFilter('status', {'due'})]),
  ///   ),
  /// )
  /// ```
  ///
  /// What the query does not say, the sort for one, is left to the list. For
  /// a saved view, the parameters are `{'saved': view.id}`.
  static Map<String, String> parametersOf(CollectionQuery query) {
    const none = CollectionQuery();
    return _write(
      filters: query.filters,
      sort: query.sortKey == null ? null : _sortOf(query),
      query: query,
      pageSize: none.pageSize,
    );
  }

  void dispose() {
    _disposed = true;
    _source.removeListener(_onSource);
    if (savedViews case final views? when views.onViewsRead == _onViewsRead) {
      views.onViewsRead = null;
    }
  }

  // ---------------------------------------------------------------------
  // From the address to the list

  void _show(Map<String, String> parameters) {
    final asked = _Asked(parameters);
    final views = savedViews;
    SavedView? view;
    if (views != null && views.viewsRead) {
      view = asked.savedView == _none
          ? null
          : views.views.firstWhereOrNull((v) => v.id == asked.savedView) ??
                (asked.hasState ? null : views.opensOn);
      views.activate(view);
    }
    final state = asked.stateOver(_initial) ?? view?.state ?? _initial;
    final query = CollectionQuery(
      filters: state.filters,
      sortKey: state.sortKey,
      ascending: state.sortKey == null || state.ascending,
      search: asked.search,
      pageIndex: asked.pageIndex,
      pageSize: asked.pageSize ?? state.pageSize ?? _initial.pageSize!,
      advanced: collection.query.advanced,
    );
    // The view it asks for is not known before the views are read, and they
    // call back then. Filters of its own are, so those rows are read now.
    final waits =
        views != null &&
        !views.viewsRead &&
        views.loading &&
        !asked.hasState &&
        collection.awaitingFirstLoad;
    if (waits) {
      collection.expectQuery(query);
    } else {
      collection.setQuery(query);
    }
  }

  /// The views have been read, for the [first] time or again. Answers
  /// whether there was something to show: if not, the list opens as it would
  /// without an address.
  bool _onViewsRead({required bool first}) {
    // A change made this instant is on its way to the address.
    final parameters = _scheduled ? _parameters(viewsRead: !first) : _address;
    if (parameters.isEmpty) return false;
    // Typed while the views were on their way, and not applied yet.
    final box = collection.searchController;
    final typed = box.text == collection.query.search ? null : box.value;
    _show(parameters);
    if (typed != null) box.value = typed;
    return true;
  }

  // ---------------------------------------------------------------------
  // From the list to the address

  /// Several changes made in one go are written once, and never while the
  /// page is being built, when a router may not be told of a new address.
  void _onSource() {
    if (_scheduled || _disposed) return;
    _scheduled = true;
    scheduleMicrotask(() {
      _scheduled = false;
      if (_disposed || collection.isDisposed) return;
      final now = _parameters(viewsRead: savedViews?.viewsRead ?? true);
      if (mapEquals(now, _address)) return;
      _address = now;
      _sent.add(now);
      onChanged(Map.unmodifiable(now));
    });
  }

  /// The parameters of what the list shows.
  Map<String, String> _parameters({required bool viewsRead}) {
    final query = collection.query;
    assert(
      fields == null ||
          [
            ...query.filters.map((f) => f.field),
            ?query.sortKey,
          ].every(fields!.contains),
      'The list filters or sorts by a field that is not in `fields`: '
      '${[...query.filters.map((f) => f.field), ?query.sortKey]}',
    );
    final views = savedViews;
    final String? savedView;
    final ViewState base;
    final bool hasState;
    if (views != null && !viewsRead) {
      // Which view it is will be known once they are read.
      final asked = _Asked(_address);
      savedView = asked.savedView;
      base = _initial;
      hasState = asked.hasState || !_sameRows(base, query);
    } else {
      final view = views?.active;
      final opensOn = views?.opensOn;
      base = view?.state ?? _initial;
      final changed = !_sameRows(base, query);
      if (view == null) {
        hasState = changed;
        savedView = opensOn != null && !changed ? _none : null;
      } else {
        final opens = view.id == opensOn?.id;
        hasState = changed || (!opens && view.scope == SavedViewScope.personal);
        savedView = opens && !changed ? null : view.id;
      }
    }
    final filters = query.filters.where((f) => f.isActive).toList();
    final sort = _sortOf(query);
    return _write(
      savedView: savedView,
      filters: hasState ? filters : const [],
      // With no filter left, the sort says that there is none.
      sort: hasState && (filters.isEmpty || sort != _sortOf(_initial.query))
          ? sort
          : null,
      query: query,
      pageSize: (hasState ? null : base.pageSize) ?? _initial.pageSize!,
    );
  }

  /// Whether [query] has the filters and the sort of [state]; the page size
  /// is written on its own.
  static bool _sameRows(ViewState state, CollectionQuery query) => ViewState(
    filters: state.filters,
    sortKey: state.sortKey,
    ascending: state.ascending,
  ).matchesQuery(query);
}

extension on ViewState {
  CollectionQuery get query =>
      CollectionQuery(sortKey: sortKey, ascending: ascending);
}

const _savedViewKey = 'saved';
const _searchKey = 'q';
const _sortKey = 'sort';
const _pageSizeKey = 'size';
const _pageKey = 'page';

/// No sort, or no saved view, where leaving the parameter out means the
/// list's own.
const _none = '-';

/// The parameter of a filter: its field, a dot, and what it asks of it. The
/// dot keeps a field from being taken for one of the parameters above, or for
/// one of the page's own.
final _filterName = RegExp(r'^(.+)\.(has|in|min|max|from|to|is)$');

/// The field a parameter named [key] filters by, and what it asks of it; null
/// when it is not a filter's.
(FieldId, String)? _filterKey(String key) {
  final match = _filterName.firstMatch(key);
  return match == null ? null : (match[1]!, match[2]!);
}

/// The [parameters] that are a list's, about the [fields] it has.
Map<String, String> _listOnly(
  Map<String, String> parameters,
  Set<FieldId>? fields,
) {
  bool has(FieldId field) => fields == null || fields.contains(field);
  return {
    for (final MapEntry(:key, :value) in parameters.entries)
      if (value.isNotEmpty &&
          switch (key) {
            _savedViewKey || _searchKey || _pageSizeKey || _pageKey => true,
            _sortKey => value == _none || has(_sorted(value).$1),
            _ => switch (_filterKey(key)) {
              (final field, _) => has(field),
              null => false,
            },
          })
        key: value,
  };
}

/// The field a `sort` parameter names, and whether it sorts from the lowest.
(FieldId, bool) _sorted(String value) =>
    value.startsWith('-') ? (value.substring(1), false) : (value, true);

String _sortOf(CollectionQuery query) => switch (query.sortKey) {
  null => _none,
  final key => query.ascending ? key : '-$key',
};

Map<String, String> _write({
  String? savedView,
  required List<FilterCondition> filters,
  required String? sort,
  required CollectionQuery query,

  /// The page size that goes without saying.
  required int pageSize,
}) => {
  _savedViewKey: ?savedView,
  if (query.search.isNotEmpty) _searchKey: query.search,
  for (final filter in filters)
    if (filter.isActive) ..._writeFilter(filter),
  _sortKey: ?sort,
  if (query.pageSize != pageSize) _pageSizeKey: '${query.pageSize}',
  if (query.pageIndex > 0) _pageKey: '${query.pageIndex + 1}',
};

Map<String, String> _writeFilter(FilterCondition filter) {
  final field = filter.field;
  return switch (filter) {
    TextFilter(:final value) => {'$field.has': value},
    OptionsFilter(:final selected) => {
      '$field.in': selected.map(_escaped).join('~'),
    },
    NumberRangeFilter(:final min, :final max) => {
      if (min != null) '$field.min': _number(min),
      if (max != null) '$field.max': _number(max),
    },
    DateRangeFilter(:final from, :final to) => {
      if (from != null) '$field.from': _date(from),
      if (to != null) '$field.to': _date(to),
    },
    BoolFilter(:final value) => {'$field.is': value ? 'yes' : 'no'},
  };
}

/// `10` for 10.0, which only some platforms tell from 10.
String _number(num value) =>
    value is double && value == value.roundToDouble() && value.abs() < 1e15
    ? '${value.toInt()}'
    : '$value';

num? _parseNumber(String? text) {
  final value = text == null ? null : num.tryParse(text);
  return value == null || !value.isFinite ? null : value;
}

/// A bare day, as the filter bar picks them, as `2026-01-05`; any other
/// moment in full.
String _date(DateTime date) {
  final text = date.toIso8601String();
  final isDay = date == DateTime(date.year, date.month, date.day);
  return isDay ? text.split('T').first : text;
}

/// An option's id with the character that joins several of them escaped; a
/// lone `%` is the empty id.
String _escaped(String id) =>
    id.isEmpty ? '%' : id.replaceAll('%', '%25').replaceAll('~', '%7E');

String _unescaped(String text) =>
    text == '%' ? '' : text.replaceAll('%7E', '~').replaceAll('%25', '%');

/// What the parameters of an address ask a list for.
class _Asked {
  final Map<String, String> _parameters;
  final List<FilterCondition> _filters;

  _Asked(this._parameters) : _filters = _readFilters(_parameters);

  String? get savedView => _parameters[_savedViewKey];

  String get search => _parameters[_searchKey] ?? '';

  int get pageIndex => switch (int.tryParse(_parameters[_pageKey] ?? '')) {
    final page? when page > 1 => page - 1,
    _ => 0,
  };

  /// More rows than any page shows are not a page: a link must not ask the
  /// server for the whole table.
  int? get pageSize => switch (int.tryParse(_parameters[_pageSizeKey] ?? '')) {
    final size? when size > 0 && size <= 1000 => size,
    _ => null,
  };

  /// Whether it says which rows to show, in what order. It then says it all:
  /// the filters are the ones it has and no other.
  bool get hasState => _filters.isNotEmpty || _parameters.containsKey(_sortKey);

  /// The filters and the sort it asks for, with the sort of [initial] where
  /// it gives none; null when it asks for neither.
  ViewState? stateOver(ViewState initial) {
    if (!hasState) return null;
    final (key, ascending) = switch (_parameters[_sortKey]) {
      null => (initial.sortKey, initial.ascending),
      _none => (null, true),
      final sort => _sorted(sort),
    };
    return ViewState(filters: _filters, sortKey: key, ascending: ascending);
  }

  static List<FilterCondition> _readFilters(Map<String, String> parameters) {
    // By field and kind: two parameters make one range.
    final filters = <(FieldId, Type), FilterCondition>{};
    for (final MapEntry(:key, :value) in parameters.entries) {
      final (field, asks) = _filterKey(key) ?? ('', '');
      final filter = switch (asks) {
        'has' => TextFilter(field, value),
        'in' => OptionsFilter(field, value.split('~').map(_unescaped).toSet()),
        'is' when value == 'yes' || value == 'no' => BoolFilter(
          field,
          value == 'yes',
        ),
        'min' || 'max' => NumberRangeFilter(
          field,
          min: _parseNumber(parameters['$field.min']),
          max: _parseNumber(parameters['$field.max']),
        ),
        'from' || 'to' => DateRangeFilter(
          field,
          from: DateTime.tryParse(parameters['$field.from'] ?? ''),
          to: DateTime.tryParse(parameters['$field.to'] ?? ''),
        ),
        _ => null,
      };
      if (filter != null && filter.isActive) {
        filters[(field, filter.runtimeType)] = filter;
      }
    }
    return filters.values.toList();
  }
}
