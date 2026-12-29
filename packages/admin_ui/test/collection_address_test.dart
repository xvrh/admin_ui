import 'dart:async';

import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

// A list keeps what it shows in its page's address: what it writes there,
// what it reads back, and who wins when both change.

const _initial = CollectionQuery(sortKey: 'placedAt', ascending: false);

const _late = SavedView(
  id: 'late',
  name: 'Late',
  scope: SavedViewScope.shared,
  state: ViewState(
    filters: [
      OptionsFilter('status', {'late'}),
    ],
    sortKey: 'placedAt',
    ascending: true,
    pageSize: 50,
  ),
);

const _mine = SavedView(
  id: 'mine',
  name: 'Mine',
  state: ViewState(filters: [TextFilter('owner', 'ada')], sortKey: 'total'),
);

const _open = SavedView(
  id: 'open',
  name: 'Open',
  scope: SavedViewScope.shared,
  isDefault: true,
  state: ViewState(
    filters: [
      OptionsFilter('status', {'open'}),
    ],
    sortKey: 'placedAt',
    ascending: false,
  ),
);

class _Store(final List<SavedView> views) extends InMemorySavedViewsStore {
  this : super(latency: Duration.zero);

  Completer<void>? hold;
  var down = false;

  @override
  Future<List<SavedView>> list(String collectionKey) async {
    await hold?.future;
    if (down) throw StateError('offline');
    return views;
  }
}

/// A page with a list, and the router that shows it: what the list asks for
/// becomes the address, which the page hands back.
class _Page {
  final reads = <CollectionQuery>[];
  final written = <Map<String, String>>[];
  final int rows;

  late final CollectionController<int> list;
  late final SavedViewsController<int>? views;
  late final CollectionAddress<int> address;

  /// Whether the router hands back what was written at once; else [arrive]
  /// does.
  final bool prompt;

  _Page(
    Map<String, String> parameters, {
    _Store? store,
    CollectionQuery initial = _initial,
    Set<FieldId>? fields,
    bool applyDefault = true,
    bool autoLoad = false,
    this.rows = 200,
    this.prompt = true,
  }) {
    list = CollectionController<int>(
      autoLoad: autoLoad,
      initialQuery: initial,
      fetcher: (query) async {
        reads.add(query);
        final from = query.pageIndex * query.pageSize;
        return CollectionPage(
          items: [
            for (var i = from; i < rows && i < from + query.pageSize; i++) i,
          ],
          total: rows,
        );
      },
    );
    views = store == null
        ? null
        : SavedViewsController<int>(
            store: store,
            collectionKey: 'orders',
            collection: list,
            applyDefaultOnLoad: applyDefault,
          );
    address = CollectionAddress(
      collection: list,
      savedViews: views,
      parameters: parameters,
      fields: fields,
      onChanged: (parameters) {
        written.add(parameters);
        if (prompt) address.follow({...parameters});
      },
    );
    addTearDown(() {
      address.dispose();
      views?.dispose();
      list.dispose();
    });
  }

  void arrive(int index) => address.follow({...written[index]});

  /// What the rows on screen were read with, as an address says it.
  CollectionQuery get query => list.query;
}

Future<void> _settle() async {
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

/// [filters] as one comparable text.
String _text(List<FilterCondition> filters) =>
    [for (final f in filters) (f.toJson()..remove('label')).toString()]
        .join('; ');

void main() {
  group('the parameters', () {
    for (final (filters, parameters) in [
      (
        [
          const OptionsFilter('status', {'paid', 'packed'}),
        ],
        {'status.in': 'paid~packed'},
      ),
      (
        [const TextFilter('customer', 'Ada L & co')],
        {'customer.has': 'Ada L & co'},
      ),
      (
        [const NumberRangeFilter('total', min: 10, max: 50.5)],
        {'total.min': '10', 'total.max': '50.5'},
      ),
      ([const NumberRangeFilter('total', max: -3)], {'total.max': '-3'}),
      ([const BoolFilter('paid', true)], {'paid.is': 'yes'}),
      ([const BoolFilter('paid', false)], {'paid.is': 'no'}),
      (
        [DateRangeFilter('at', from: DateTime(2026, 1, 5))],
        {'at.from': '2026-01-05'},
      ),
      (
        [
          DateRangeFilter(
            'at',
            from: DateTime(2026, 1, 5, 9, 30),
            to: DateTime.utc(2026, 1, 31),
          ),
        ],
        {
          'at.from': '2026-01-05T09:30:00.000',
          'at.to': '2026-01-31T00:00:00.000Z',
        },
      ),
      // A field with dots, one named like a parameter of the list, and ids
      // that hold the characters the ids are joined with.
      (
        [
          const TextFilter('customer.name.min', 'x'),
          const OptionsFilter('page', {'a~b', '50%', '', '%7E'}),
        ],
        {'customer.name.min.has': 'x', 'page.in': 'a%7Eb~50%25~%~%257E'},
      ),
      (
        [
          const OptionsFilter('status', {''}),
        ],
        {'status.in': '%'},
      ),
    ]) {
      test('$parameters, there and back', () async {
        expect(
          CollectionAddress.parametersOf(CollectionQuery(filters: filters)),
          parameters,
        );
        // Through a real address.
        final uri = Uri.parse(
          Uri(path: '/orders', queryParameters: parameters).toString(),
        );
        final page = _Page(uri.queryParameters);
        await _settle();
        expect(_text(page.query.filters), _text(filters));
        // Its own sort, as the link says nothing of it.
        expect(page.query.sortKey, 'placedAt');
        expect(page.query.ascending, isFalse);
        expect(page.written, isEmpty);
        expect(page.reads, hasLength(1));
      });
    }

    test('sort, search, page and size', () async {
      final page = _Page({
        'sort': '-total',
        'q': 'ada',
        'page': '3',
        'size': '50',
      });
      await _settle();
      expect(page.query.sortKey, 'total');
      expect(page.query.ascending, isFalse);
      expect(page.query.search, 'ada');
      expect(page.list.searchController.text, 'ada');
      expect(page.query.pageIndex, 2);
      expect(page.query.pageSize, 50);
      expect(page.reads, hasLength(1));
      expect(page.written, isEmpty);
    });

    test('a whole number reads the same on every platform', () {
      expect(
        CollectionAddress.parametersOf(
          const CollectionQuery(filters: [NumberRangeFilter('t', min: 10.0)]),
        ),
        {'t.min': '10'},
      );
    });

    test('a link to a query leaves the rest to the list', () {
      expect(CollectionAddress.parametersOf(const CollectionQuery()), isEmpty);
      expect(
        CollectionAddress.parametersOf(
          const CollectionQuery(sortKey: 'total', search: 'ada', pageIndex: 1),
        ),
        {'sort': 'total', 'q': 'ada', 'page': '2'},
      );
    });

    test('what makes no sense is left out, and then goes', () async {
      final page = _Page({
        'total.min': 'ten',
        'total.max': 'Infinity',
        'at.from': 'yesterday',
        'paid.is': 'maybe',
        'status.in': '',
        'page': '0',
        'size': '1000000',
        'saved': 'late',
        'view': 'board',
        '.has': 'x',
      });
      await _settle();
      expect(page.query.filters, isEmpty);
      expect(page.query.pageIndex, 0);
      expect(page.query.pageSize, 25);
      expect(page.query.sortKey, 'placedAt');
      expect(page.written, [isEmpty]);
      expect(page.reads, hasLength(1));
    });

    test('a field the list does not have is left out', () async {
      final page = _Page(
        {'status.in': 'paid', 'state.in': 'paid', 'sort': 'cost'},
        fields: {'status', 'total', 'placedAt'},
      );
      await _settle();
      expect(_text(page.query.filters), contains('status'));
      expect(page.query.filters, hasLength(1));
      expect(page.query.sortKey, 'placedAt');
    });

    test('a page past the end is corrected in the address too', () async {
      final page = _Page({'page': '99'}, rows: 60);
      await _settle();
      expect(page.query.pageIndex, 2);
      expect(page.written, [
        {'page': '3'},
      ]);
    });
  });

  group('a list without saved views', () {
    test('is read once and adds nothing to its address', () async {
      final page = _Page({});
      expect(page.list.loading, isTrue);
      await _settle();
      expect(page.reads, hasLength(1));
      expect(page.written, isEmpty);
    });

    test('writes each change, and back at the start nothing', () async {
      final page = _Page({});
      await _settle();
      page.list.setFilters([
        const OptionsFilter('status', {'paid'}, label: 'Status'),
      ]);
      await _settle();
      page.list.goToPage(2);
      await _settle();
      page.list.sortBy('total', true);
      await _settle();
      page.list.setPageSize(10);
      await _settle();
      page.list.clearFilters();
      await _settle();
      page.list.sortBy('placedAt', false);
      await _settle();
      page.list.setPageSize(25);
      await _settle();
      expect(page.written, [
        {'status.in': 'paid'},
        {'status.in': 'paid', 'page': '3'},
        {'status.in': 'paid', 'sort': 'total'},
        {'status.in': 'paid', 'sort': 'total', 'size': '10'},
        {'sort': 'total', 'size': '10'},
        {'size': '10'},
        isEmpty,
      ]);
      // Its own writes, handed back, read nothing again.
      expect(page.reads, hasLength(8));
    });

    test('several changes at once are written once', () async {
      final page = _Page({});
      await _settle();
      page.list
        ..setFilters([const BoolFilter('paid', true)])
        ..sortBy('total', false)
        ..toggleSelected(1);
      await _settle();
      expect(page.written, [
        {'paid.is': 'yes', 'sort': '-total'},
      ]);
    });

    test('says when its first filters were all taken off', () async {
      final page = _Page(
        {},
        initial: const CollectionQuery(
          filters: [BoolFilter('open', true)],
          sortKey: 'placedAt',
        ),
      );
      await _settle();
      page.list.clearFilters();
      await _settle();
      expect(page.written, [
        {'sort': 'placedAt'},
      ]);

      final again = _Page(
        page.written.single,
        initial: const CollectionQuery(
          filters: [BoolFilter('open', true)],
          sortKey: 'placedAt',
        ),
      );
      await _settle();
      expect(again.query.filters, isEmpty);
      expect(again.query.sortKey, 'placedAt');
    });

    test('says when its sort was taken off', () async {
      final page = _Page({});
      await _settle();
      page.list.clearSort();
      await _settle();
      expect(page.written, [
        {'sort': '-'},
      ]);
      final again = _Page({'sort': '-'});
      await _settle();
      expect(again.query.sortKey, isNull);
      expect(again.written, isEmpty);
    });

    test('one that reads as it is made still follows its address', () async {
      final page = _Page({'q': 'ada'}, autoLoad: true);
      await _settle();
      expect(page.query.search, 'ada');
      expect(page.reads.last.search, 'ada');
      expect(page.written, isEmpty);
    });

    test('writes nothing once it is gone', () async {
      final page = _Page({});
      await _settle();
      page.list.clearSort();
      page.address.dispose();
      await _settle();
      expect(page.written, isEmpty);
    });
  });

  group('following the address', () {
    test('back shows what the address says, and drops the ticks', () async {
      final page = _Page({'status.in': 'paid', 'page': '2'});
      await _settle();
      page.list.setSelected({30, 31});
      page.address.follow({});
      await _settle();
      expect(page.query.filters, isEmpty);
      expect(page.query.pageIndex, 0);
      expect(page.list.selected, isEmpty);
      expect(page.reads, hasLength(2));
      expect(page.written, isEmpty);
    });

    test('the page of the same rows keeps the ticks', () async {
      final page = _Page({'page': '2'});
      await _settle();
      page.list.setSelected({30});
      page.address.follow({'page': '3'});
      await _settle();
      expect(page.list.selected, {30});
    });

    test('a rebuild with the same address changes nothing', () async {
      // A page whose address is written elsewhere: it hands over the one it
      // was opened with each time it rebuilds.
      final page = _Page({'q': 'ada'}, prompt: false);
      await _settle();
      page.list.sortBy('total', true);
      page.address.follow({'q': 'ada'});
      await _settle();
      page.address.follow({'q': 'ada'});
      await _settle();
      expect(page.query.sortKey, 'total');
      expect(page.reads, hasLength(2));
    });

    test('a router that answers late does not take a change back', () async {
      final page = _Page({}, prompt: false);
      await _settle();
      page.list.goToPage(1);
      await _settle();
      page.list.goToPage(2);
      await _settle();
      page.arrive(0);
      await _settle();
      expect(page.query.pageIndex, 2);
      page.arrive(1);
      await _settle();
      expect(page.query.pageIndex, 2);
      expect(page.written, hasLength(2));
      // Handed back once: from here on it is the user's.
      page.address.follow({'page': '2'});
      await _settle();
      expect(page.query.pageIndex, 1);
    });

    test('a change taken back at once owes nothing', () async {
      final page = _Page({}, prompt: false);
      await _settle();
      page.list.goToPage(1);
      await _settle();
      page.list.goToPage(0);
      await _settle();
      expect(page.written, [
        {'page': '2'},
        isEmpty,
      ]);
      // The router only hands back where it ended.
      page.address.follow({});
      page.address.follow({'page': '2'});
      await _settle();
      expect(page.query.pageIndex, 1);
    });

    test("the page's own parameters are none of its business", () async {
      final page = _Page({'view': 'board', 'q': 'ada', 'token': '7'});
      await _settle();
      page.address.follow({'view': 'list', 'q': 'ada'});
      await _settle();
      expect(page.reads, hasLength(1));
      expect(page.written, isEmpty);
    });

    testWidgets('a search being typed gives way to the address', (
      tester,
    ) async {
      final page = _Page({'q': 'ada'});
      await tester.pump();
      page.list.searchController.text = 'ada lo';
      page.address.follow({'q': 'grace'});
      expect(page.list.searchController.text, 'grace');
      await tester.pump(const Duration(seconds: 1));
      expect(page.query.search, 'grace');
    });
  });

  group('a list with saved views', () {
    _Store store({bool withDefault = true}) =>
        _Store([if (withDefault) _open, _late, _mine]);

    test('on its default view the address says nothing', () async {
      final page = _Page({}, store: store());
      await _settle();
      expect(page.views!.activeId, 'open');
      expect(page.written, isEmpty);
      expect(page.reads, hasLength(1));
    });

    test('names the view it opens, and reads the rows once', () async {
      final page = _Page({'saved': 'late', 'q': 'ada'}, store: store());
      expect(page.reads, isEmpty);
      expect(page.list.searchController.text, 'ada');
      await _settle();
      expect(page.views!.activeId, 'late');
      expect(page.views!.dirty, isFalse);
      expect(page.query.search, 'ada');
      expect(page.query.pageSize, 50);
      expect(page.reads, hasLength(1));
      expect(page.written, isEmpty);
    });

    test('a view and what was changed in it', () async {
      final page = _Page({}, store: store());
      await _settle();
      page.views!.select(_late);
      await _settle();
      page.list.setPageSize(10);
      await _settle();
      page.list.sortBy('placedAt', false);
      await _settle();
      page.list.clearFilters();
      await _settle();
      page.views!.discardChanges();
      await _settle();
      page.views!.clearView();
      await _settle();
      page.views!.select(_open);
      await _settle();
      expect(page.written, [
        {'saved': 'late'},
        {'saved': 'late', 'size': '10'},
        {'saved': 'late', 'status.in': 'late', 'size': '10'},
        // Exactly the list's own query, under a view that has another.
        {'saved': 'late', 'sort': '-placedAt', 'size': '10'},
        {'saved': 'late'},
        {'saved': '-'},
        isEmpty,
      ]);
    });

    for (final parameters in [
      {'saved': 'late', 'size': '10'},
      {'saved': 'late', 'status.in': 'late', 'size': '10'},
      {'saved': 'late', 'sort': '-placedAt', 'size': '10'},
      {'saved': '-'},
      {'saved': 'open', 'status.in': 'open', 'sort': 'total'},
      {'saved': 'mine', 'owner.has': 'ada', 'sort': 'total'},
      {'paid.is': 'yes', 'page': '2'},
    ]) {
      test('$parameters opens as it was left', () async {
        final page = _Page(parameters, store: store());
        await _settle();
        expect(page.written, isEmpty);
        expect(page.reads, hasLength(1));
        expect(page.views!.activeId, switch (parameters['saved']) {
          '-' => null,
          final id => id,
        });
        // Written again from scratch, it is the same.
        page.list.toggleSelected(1);
        await _settle();
        expect(page.written, isEmpty);
      });
    }

    test("a view of one's own opens for someone who has it not", () async {
      final page = _Page({}, store: store());
      await _settle();
      page.views!.select(_mine);
      await _settle();
      expect(page.written, [
        {'saved': 'mine', 'owner.has': 'ada', 'sort': 'total'},
      ]);

      final other = _Page(page.written.single, store: _Store([_open, _late]));
      await _settle();
      expect(other.views!.activeId, isNull);
      expect(_text(other.query.filters), _text(_mine.state.filters));
      expect(other.query.sortKey, 'total');
      expect(other.reads, hasLength(1));
      expect(other.written, [
        {'owner.has': 'ada', 'sort': 'total'},
      ]);
    });

    test('a view that is gone opens the default one', () async {
      final page = _Page({'saved': 'gone', 'page': '2'}, store: store());
      await _settle();
      expect(page.views!.activeId, 'open');
      expect(page.query.pageIndex, 1);
      expect(page.written, [
        {'page': '2'},
      ]);
    });

    test('with no default view, all the rows go without saying', () async {
      final page = _Page({}, store: store(withDefault: false));
      await _settle();
      page.views!.select(_late);
      await _settle();
      page.views!.clearView();
      await _settle();
      expect(page.written, [
        {'saved': 'late'},
        isEmpty,
      ]);
    });

    test('a screen that opens on no view says when it is on one', () async {
      final page = _Page({}, store: store(), applyDefault: false);
      await _settle();
      expect(page.views!.activeId, isNull);
      expect(page.written, isEmpty);
      page.views!.select(_open);
      await _settle();
      expect(page.written, [
        {'saved': 'open'},
      ]);
    });

    test('back from one view to another brings its columns', () async {
      final columns = <ColumnLayout?>[];
      final list = CollectionController<int>(
        autoLoad: false,
        fetcher: (_) async => const CollectionPage(items: [], total: 0),
      );
      const wide = ColumnLayout(order: ['b', 'a']);
      final views = SavedViewsController<int>(
        store: _Store([
          _late.copyWith(state: _late.state.withColumns(wide)),
          _mine,
        ]),
        collectionKey: 'orders',
        collection: list,
        readColumns: () => columns.lastOrNull ?? const ColumnLayout(),
        writeColumns: columns.add,
      );
      final address = CollectionAddress(
        collection: list,
        savedViews: views,
        parameters: const {'saved': 'late'},
        onChanged: (_) {},
      );
      await _settle();
      expect(columns, [wide]);
      address.follow({'saved': 'mine'});
      expect(columns, [wide, null]);
      // The same view: its columns are as the user left them.
      address.follow({'saved': 'mine', 'q': 'x'});
      expect(columns, hasLength(2));
      address.dispose();
      views.dispose();
      list.dispose();
    });

    test('filters in the address do not wait for the views', () async {
      final waiting = store()..hold = Completer();
      final page = _Page({'saved': 'late', 'paid.is': 'yes'}, store: waiting);
      await _settle();
      expect(page.reads, hasLength(1));
      expect(page.written, isEmpty);
      waiting.hold!.complete();
      await _settle();
      expect(page.views!.activeId, 'late');
      expect(page.views!.dirty, isTrue);
      expect(page.reads, hasLength(1));
      expect(page.written, isEmpty);
    });

    test('what is changed before the views are read is kept', () async {
      final waiting = store()..hold = Completer.sync();
      final page = _Page({}, store: waiting);
      await _settle();
      page.list.setFilters([const BoolFilter('paid', true)]);
      // In the same breath, before the change reached the address.
      waiting.hold!.complete();
      await _settle();
      expect(
        _text(page.query.filters),
        _text([const BoolFilter('paid', true)]),
      );
      expect(page.views!.activeId, isNull);
      expect(page.written, [
        {'paid.is': 'yes'},
      ]);
    });

    testWidgets('what is typed before the views are read is kept', (
      tester,
    ) async {
      final waiting = store()..hold = Completer();
      final page = _Page({'saved': 'late'}, store: waiting);
      await tester.pump();
      page.list.searchController.text = 'ada';
      waiting.hold!.complete();
      await tester.pump();
      expect(page.views!.activeId, 'late');
      expect(page.list.searchController.text, 'ada');
      await tester.pump(const Duration(seconds: 1));
      expect(page.query.search, 'ada');
      expect(page.written, [
        {'saved': 'late', 'q': 'ada'},
      ]);
    });

    test('views that could not be read are asked for again', () async {
      final down = store()..down = true;
      final page = _Page({'saved': 'late', 'page': '2'}, store: down);
      await _settle();
      // The rows come all the same, and the address keeps the view.
      expect(page.reads, hasLength(1));
      expect(page.query.filters, isEmpty);
      expect(page.written, isEmpty);
      down.down = false;
      await page.views!.retry();
      await _settle();
      expect(page.views!.activeId, 'late');
      expect(page.query.pageIndex, 1);
      expect(page.reads, hasLength(2));
      expect(page.written, isEmpty);
    });

    test('reading the views again keeps the list as it is', () async {
      final page = _Page({}, store: store());
      await _settle();
      page.views!.select(_late);
      await _settle();
      await page.views!.load();
      await _settle();
      expect(page.views!.activeId, 'late');
      expect(page.reads, hasLength(2));
    });

    test('deleting the active view goes back to the default one', () async {
      final page = _Page({'saved': 'late'}, store: store());
      await _settle();
      await page.views!.delete(_late);
      await _settle();
      expect(page.views!.activeId, 'open');
      // With the rows per page of the view that went.
      expect(page.written, [
        {'size': '50'},
      ]);
    });
  });

  group('setQuery', () {
    test('sets it all at once, and reads once', () async {
      final page = _Page({});
      await _settle();
      page.list.setQuery(
        const CollectionQuery(
          filters: [BoolFilter('paid', true)],
          sortKey: 'total',
          search: 'ada',
          pageIndex: 2,
        ),
      );
      expect(page.list.searchController.text, 'ada');
      await _settle();
      expect(page.reads, hasLength(2));
      expect(page.reads.last.pageIndex, 2);
      expect(page.reads.last.search, 'ada');
      page.list.setQuery(page.query);
      await _settle();
      expect(page.reads, hasLength(2));
    });
  });

  test('the parameters handed over cannot be changed', () async {
    final page = _Page({});
    await _settle();
    page.list.clearSort();
    await _settle();
    expect(() => page.written.single['x'] = 'y', throwsUnsupportedError);
    expect(mapEquals(page.written.single, {'sort': '-'}), isTrue);
  });
}
