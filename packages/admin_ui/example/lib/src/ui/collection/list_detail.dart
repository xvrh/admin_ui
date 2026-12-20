import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/widget_previews.dart';
import 'package:material_ui/material_ui.dart';

import '../../preview_shell.dart';
import 'sample.dart';

/// [ListDetail]: a page's table that narrows to its first column beside the
/// record opened from it. A row stays where it was clicked, another row
/// changes the detail in place, and the arrow in the detail gives the table
/// its width back.
class ListDetailDemo extends StatefulWidget {
  /// The row open at first, if any.
  final int? open;

  /// The window width the page is drawn at, or null for the whole preview.
  final double? windowWidth;

  @Preview(name: 'List and detail', wrapper: adminUiPreview)
  const ListDetailDemo({super.key}) : open = null, windowWidth = null;

  @Preview(name: 'List and detail (a row open)', wrapper: adminUiPreview)
  const ListDetailDemo.open({super.key}) : open = 1002, windowWidth = null;

  /// Too narrow for both: the detail covers the list.
  @Preview(name: 'List and detail (narrow window)', wrapper: adminUiPreview)
  const ListDetailDemo.narrow({super.key}) : open = 1002, windowWidth = 620;

  @override
  State<ListDetailDemo> createState() => _ListDetailDemoState();
}

class _ListDetailDemoState extends State<ListDetailDemo> {
  final _source = productSource(sampleProducts(26));
  late final _controller = CollectionController<Product>(
    fetcher: _source.fetch,
    rowKey: (p) => p.id,
    initialQuery: const CollectionQuery(sortKey: 'name', pageSize: 20),
  );
  late int? _open = widget.open;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  static final _name = TableColumn<Product>(
    id: 'name',
    label: 'Product',
    flex: 2,
    sortKey: 'name',
    cell: (p) => TableIdentity(title: p.name),
  );

  static final _columns = <TableColumn<Product>>[
    _name,
    TableColumn(label: 'Category', cell: (p) => Text(p.category)),
    TableColumn(
      label: 'Price',
      numeric: true,
      cell: (p) => Text(p.price.toStringAsFixed(2)),
    ),
    TableColumn(label: 'Updated', cell: (p) => Text(p.updated)),
  ];

  Widget _list(BuildContext context, bool beside) => PageScaffold(
    title: 'Products',
    scrollable: false,
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CollectionToolbar(
          searchController: _controller.searchController,
          searchMinWidth: 120,
          trailing: [
            if (beside)
              IconAction(Icons.add, label: 'New product', onPressed: () {})
            else
              Button.primary('New product', icon: Icons.add, onPressed: () {}),
          ],
        ),
        const Gap(AdminSpacing.lg),
        Expanded(
          child: Panel(
            child: Collection<Product>(
              controller: _controller,
              columns: beside ? [_name] : _columns,
              selectable: !beside,
              openRow: _open,
              onRowTap: (p) => setState(() => _open = p.id),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _detail(Product product) => ColoredBox(
    key: ValueKey(product.id),
    color: context.colors.surface,
    child: PageScaffold(
      title: product.name,
      leading: IconAction(
        Icons.arrow_back,
        label: 'All products',
        onPressed: () => setState(() => _open = null),
      ),
      actions: [Button.primary('Publish', onPressed: () {})],
      body: FieldGroup(
        children: [
          InputField(label: 'Name', value: product.name),
          InputField(label: 'SKU', value: product.sku),
          InputField(label: 'Category', value: product.category),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final open = _open;
    final page = Scaffold(
      backgroundColor: context.colors.background,
      body: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) => ListDetail(
          list: _list,
          detail: switch (_controller.items.where((p) => p.id == open)) {
            final found when found.isNotEmpty => _detail(found.first),
            _ => null,
          },
        ),
      ),
    );
    return switch (widget.windowWidth) {
      final width? => Center(
        child: SizedBox(width: width, child: page),
      ),
      null => page,
    };
  }
}
