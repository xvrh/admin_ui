import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/widget_previews.dart';
import 'package:material_ui/material_ui.dart';

import '../../../preview_shell.dart';
import '../sample.dart';

/// A table in a page that scrolls: shrink-wrapped, it is as tall as its
/// header and rows, and the page scrolls on to what follows it.
class DataTableInPageDemo extends StatelessWidget {
  @Preview(name: 'In a page that scrolls', wrapper: adminUiPreview)
  const DataTableInPageDemo({super.key});

  static final _lines = sampleProducts(6);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.background,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Restock order', style: context.type.heading),
            const Gap(AdminSpacing.lg),
            Panel(
              child: CollectionTable<Product>(
                shrinkWrap: true,
                rows: _lines,
                rowKey: (p) => p.id,
                columns: [
                  TableColumn(
                    label: 'Product',
                    flex: 2,
                    minWidth: 220,
                    cell: productIdentity,
                  ),
                  TableColumn(
                    label: 'Quantity',
                    fixed: 100,
                    numeric: true,
                    cell: (p) => Text('${p.stock ?? 0}'),
                  ),
                  TableColumn(
                    label: 'Price',
                    fixed: 100,
                    numeric: true,
                    cell: (p) => Text('\$${p.price.toStringAsFixed(2)}'),
                  ),
                ],
              ),
            ),
            const Gap(AdminSpacing.xxl),
            Text('Notes', style: context.type.heading),
            const Gap(AdminSpacing.lg),
            Panel(
              padding: const EdgeInsets.all(AdminSpacing.xl),
              child: Text(
                'Deliver to the back entrance before noon. The quantities '
                'are counted again on arrival, and a short line is reordered '
                'with the next delivery.',
                style: context.type.body,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
