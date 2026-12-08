import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/widget_previews.dart';
import 'package:material_ui/material_ui.dart';

import '../../../preview_shell.dart';
import '../sample.dart';

/// A long stock log in a page that scrolls: a [SliverCollectionTable] among
/// the page's slivers, under a summary and over the page's notes. It builds
/// only the rows near the screen, each as tall as its content, and its
/// header sticks while the rows pass under it.
/// [DataTableSliverDemo.scrolled] opens the page in the rows;
/// [DataTableSliverDemo.narrow] in a window narrower than the columns, which
/// scroll sideways past the pinned product.
class DataTableSliverDemo extends StatelessWidget {
  final CollectionPosition? start;
  final bool narrow;

  @Preview(name: 'A long table in a page', wrapper: adminUiPreview)
  const DataTableSliverDemo({super.key}) : start = null, narrow = false;

  @Preview(
    name: 'A long table in a page / scrolled into it',
    wrapper: adminUiPreview,
  )
  const DataTableSliverDemo.scrolled({super.key})
    : start = const CollectionPosition(offset: 2400),
      narrow = false;

  @Preview(name: 'A long table in a page / narrow', wrapper: adminUiPreview)
  const DataTableSliverDemo.narrow({super.key}) : start = null, narrow = true;

  static final _entries = _log(400);

  @override
  Widget build(BuildContext context) {
    final page = CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, AdminSpacing.lg),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Stock log', style: context.type.heading),
                const Gap(AdminSpacing.lg),
                const StatGrid(
                  children: [
                    StatCard(label: 'Entries', value: '400'),
                    StatCard(label: 'Received', value: '+2,140'),
                    StatCard(label: 'Written off', value: '−86'),
                  ],
                ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          sliver: SliverCollectionTable<_LogEntry>(
            rows: _entries,
            rowKey: (e) => e.id,
            rowsFitContent: true,
            groupOf: (e) => e.day,
            initialPosition: start,
            onRowTap: (_) {},
            columns: [
              TableColumn(
                label: 'Product',
                flex: 2,
                minWidth: 220,
                pinned: narrow,
                cell: (e) => productIdentity(e.product),
              ),
              TableColumn(
                label: 'Change',
                fixed: 90,
                numeric: true,
                cell: (e) =>
                    Text(e.change > 0 ? '+${e.change}' : '−${-e.change}'),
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
              TableColumn(
                label: 'Counted by',
                fixed: 140,
                cell: (e) => Text(e.product.author),
              ),
            ],
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.all(24),
          sliver: SliverToBoxAdapter(
            child: Panel(
              padding: const EdgeInsets.all(AdminSpacing.xl),
              child: Text(
                'Counts are taken on arrival and again at the end of the '
                'month. A write-off over ten units is checked by a second '
                'person before it is entered.',
                style: context.type.body,
              ),
            ),
          ),
        ),
      ],
    );
    return Scaffold(
      backgroundColor: context.colors.background,
      body: narrow
          ? Align(
              alignment: AlignmentDirectional.topStart,
              child: SizedBox(width: 560, child: page),
            )
          : page,
    );
  }
}

class _LogEntry {
  final int id;
  final Product product;
  final String day;
  final int change;
  final String note;
  const _LogEntry(this.id, this.product, this.day, this.change, this.note);
}

const _notes = [
  'Counted on arrival.',
  '',
  'Three pairs returned with a split seam. They go back to the supplier '
      'with the next collection, and the line is reordered.',
  'Display sample.',
  'A partial delivery: the rest is due next week, on the same order, '
      'without a second delivery charge.',
  '',
];

const _days = ['Today', 'Yesterday', 'Monday', 'Sunday', 'Saturday', 'Friday'];

/// [n] entries, the latest first, a few dozen a day.
List<_LogEntry> _log(int n) {
  final products = sampleProducts(12);
  return [
    for (var i = 0; i < n; i++)
      _LogEntry(
        i,
        products[(i * 7) % products.length],
        i < _days.length * 30
            ? _days[i ~/ 30]
            : 'Week ${48 - (i - _days.length * 30) ~/ 40}',
        i % 5 == 3 ? -((i * 3) % 9 + 1) : (i * 11) % 60 + 1,
        _notes[i % _notes.length],
      ),
  ];
}
