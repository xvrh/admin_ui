import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/widget_previews.dart';
import 'package:material_ui/material_ui.dart';

import '../../../preview_shell.dart';
import '../sample.dart';

/// A stock log whose rows are as tall as their content: a product over its
/// SKU, tags that wrap and a note of several lines. Each day heads its
/// entries on a muted band; [DataTableContentRowsDemo.separators] parts the
/// latest entries from the earlier ones with a label and a rule instead.
class DataTableContentRowsDemo extends StatelessWidget {
  final TableGroupStyle style;

  @Preview(name: 'Rows that fit their content', wrapper: adminUiPreview)
  const DataTableContentRowsDemo({super.key}) : style = TableGroupStyle.band;

  @Preview(
    name: 'Rows that fit their content / separators',
    wrapper: adminUiPreview,
  )
  const DataTableContentRowsDemo.separators({super.key})
    : style = TableGroupStyle.rule;

  static final _products = sampleProducts(6);

  static final _entries = [
    _LogEntry(_products[0], 'Today', 12, 'Counted on arrival.'),
    _LogEntry(
      _products[1],
      'Today',
      -3,
      'Three pairs returned with a split seam. They go back to the '
          'supplier with the next collection, and the line is reordered.',
    ),
    _LogEntry(_products[2], 'Yesterday', 40, ''),
    _LogEntry(_products[3], 'Yesterday', -1, 'Display sample.'),
    _LogEntry(
      _products[4],
      'Monday',
      24,
      'A partial delivery: the rest is due next week.',
    ),
    _LogEntry(_products[5], 'Monday', 6, ''),
  ];

  String? _groupOf(_LogEntry e) => switch (style) {
    TableGroupStyle.band => e.day,
    TableGroupStyle.rule => e.day == 'Today' ? null : 'Earlier',
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.background,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Stock log', style: context.type.heading),
            const Gap(AdminSpacing.lg),
            Panel(
              child: CollectionTable<_LogEntry>(
                shrinkWrap: true,
                rowsFitContent: true,
                groupOf: _groupOf,
                groupStyle: style,
                rows: _entries,
                rowKey: (e) => e.product.id,
                onRowTap: (_) {},
                columns: [
                  TableColumn(
                    label: 'Product',
                    flex: 2,
                    minWidth: 220,
                    cell: (e) => productIdentity(e.product),
                  ),
                  TableColumn(
                    label: 'Change',
                    fixed: 90,
                    numeric: true,
                    cell: (e) =>
                        Text(e.change > 0 ? '+${e.change}' : '${e.change}'),
                  ),
                  TableColumn(
                    label: 'Tags',
                    fixed: 160,
                    cell: (e) => Wrap(
                      spacing: AdminSpacing.xs,
                      runSpacing: AdminSpacing.xs,
                      children: [
                        Tag(e.product.category),
                        for (final tag in e.product.tags) Tag(tag),
                      ],
                    ),
                  ),
                  TableColumn(
                    label: 'Note',
                    flex: 3,
                    minWidth: 220,
                    cell: (e) => Text(e.note),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LogEntry {
  final Product product;
  final String day;
  final int change;
  final String note;
  const _LogEntry(this.product, this.day, this.change, this.note);
}
