import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/widget_previews.dart';
import 'package:material_ui/material_ui.dart';

import '../../preview_shell.dart';
import 'sample.dart';

/// Demo — a list in its address, by a [CollectionAddress]. The field at the
/// top is the browser's address bar: filter, sort, search or turn a page and
/// it follows; type another address in it and press Enter, as a pasted link
/// would, and the list does. The links below it are what a dashboard would
/// link to, made with [CollectionAddress.parametersOf].
class CollectionAddressDemo extends StatefulWidget {
  @Preview(name: 'List in its address', wrapper: adminUiPreview)
  const CollectionAddressDemo({super.key});

  @override
  State<CollectionAddressDemo> createState() => _CollectionAddressDemoState();
}

class _CollectionAddressDemoState extends State<CollectionAddressDemo> {
  static const _links = {
    'Dearest published': CollectionQuery(
      filters: [
        OptionsFilter('status', {'Published'}),
      ],
      sortKey: 'price',
      ascending: false,
    ),
    'Between 50 and 60': CollectionQuery(
      filters: [NumberRangeFilter('price', min: 50, max: 60)],
    ),
    'All products': CollectionQuery(),
  };

  final _products = productSource(sampleProducts(137));

  late final _list = CollectionController<Product>(
    autoLoad: false,
    fetcher: (query) async => _products.fetch(query),
    rowKey: (p) => p.id,
    initialQuery: const CollectionQuery(sortKey: 'name', pageSize: 10),
  );
  late final CollectionAddress<Product> _address;
  late final TextEditingController _bar;

  static String _url(Map<String, String> parameters) => Uri.decodeFull(
    '${Uri(path: '/products', queryParameters: parameters.isEmpty ? null : parameters)}',
  );

  @override
  void initState() {
    super.initState();
    final opensOn = CollectionAddress.parametersOf(
      _links['Dearest published']!,
    );
    _bar = TextEditingController(text: _url(opensOn));
    _address = CollectionAddress(
      collection: _list,
      parameters: opensOn,
      onChanged: (parameters) {
        _bar.text = _url(parameters);
        _address.follow(parameters);
      },
      fields: const {'name', 'status', 'price'},
    );
  }

  @override
  void dispose() {
    _address.dispose();
    _list.dispose();
    _bar.dispose();
    super.dispose();
  }

  void _open(String url) =>
      _address.follow(Uri.tryParse(url)?.queryParameters ?? const {});

  @override
  Widget build(BuildContext context) => collectionFrame(
    context,
    controls: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _bar,
          onSubmitted: _open,
          decoration: const InputDecoration(
            labelText: 'Address',
            prefixIcon: Icon(Icons.link),
          ),
        ),
        const Gap(AdminSpacing.md),
        Wrap(
          spacing: AdminSpacing.lg,
          runSpacing: AdminSpacing.sm,
          children: [
            for (final MapEntry(key: label, value: query) in _links.entries)
              TextLink(
                label,
                onPressed: () {
                  _bar.text = _url(CollectionAddress.parametersOf(query));
                  _open(_bar.text);
                },
              ),
          ],
        ),
        const Gap(AdminSpacing.lg),
        ListenableBuilder(
          listenable: _list,
          builder: (context, _) => CollectionToolbar(
            searchController: _list.searchController,
            searchHint: 'Search products…',
            filterBar: FilterBar(
              fields: const [
                OptionsFilterField('status', 'Status', [
                  FilterOption('Published', 'Published'),
                  FilterOption('Draft', 'Draft'),
                  FilterOption('Needs review', 'Needs review'),
                  FilterOption('Archived', 'Archived'),
                ]),
                NumberRangeFilterField('price', 'Price'),
              ],
              active: _list.query.filters,
              onChanged: _list.setFilters,
            ),
          ),
        ),
      ],
    ),
    table: Collection<Product>(
      controller: _list,
      columns: [
        const TableColumn(
          label: 'Product',
          flex: 2,
          minWidth: 220,
          sortKey: 'name',
          cell: productIdentity,
        ),
        TableColumn(
          label: 'Status',
          fixed: 150,
          cell: (p) => Tag(p.status, severity: p.tone, dot: true),
        ),
        TableColumn(
          label: 'Price',
          fixed: 100,
          align: AlignmentDirectional.centerEnd,
          sortKey: 'price',
          cell: (p) => Text('\$${p.price.toStringAsFixed(2)}'),
        ),
      ],
    ),
  );
}
