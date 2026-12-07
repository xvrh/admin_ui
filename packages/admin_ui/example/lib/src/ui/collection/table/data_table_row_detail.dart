import 'package:admin_ui/admin_ui.dart';
import 'package:flutter/widget_previews.dart';
import 'package:material_ui/material_ui.dart';

import '../../../preview_shell.dart';

/// Shipments whose rows mark their state: an accent edge on a late or a
/// due one, a muted background on one on hold, and, under a row opened from
/// its chevron, the shipment's lines, set under the table's own columns.
class DataTableRowDetailDemo extends StatefulWidget {
  final Set<int> open;

  @Preview(name: 'Row accents, fills and details', wrapper: adminUiPreview)
  const DataTableRowDetailDemo({super.key}) : open = const {2};

  @override
  State<DataTableRowDetailDemo> createState() => _DataTableRowDetailDemoState();
}

enum _Status { onTime, due, late, onHold }

class _Shipment {
  final int id;
  final String reference;
  final String destination;
  final String carrier;
  final _Status status;
  final List<(String, int)> lines;
  const _Shipment(
    this.id,
    this.reference,
    this.destination,
    this.carrier,
    this.status,
    this.lines,
  );
}

const _shipments = [
  _Shipment(1, 'SH-1042', 'North warehouse', 'Road', _Status.onTime, [
    ('Cedar Throw Blanket', 12),
    ('Linen Camp Shirt', 30),
  ]),
  _Shipment(2, 'SH-1043', 'Harbour store', 'Rail', _Status.late, [
    ('Summit Daypack', 8),
    ('Harbor Wool Socks', 120),
    ('Drift Merino Beanie', 40),
  ]),
  _Shipment(3, 'SH-1044', 'City store', 'Road', _Status.due, [
    ('Aurora Wool Coat', 6),
  ]),
  _Shipment(4, 'SH-1045', 'East warehouse', 'Sea', _Status.onHold, [
    ('Cove Canvas Tote', 60),
    ('Ridgeline Fleece', 24),
  ]),
  _Shipment(5, 'SH-1046', 'Airport store', 'Air', _Status.onTime, [
    ('Meridian Rain Shell', 18),
  ]),
];

class _DataTableRowDetailDemoState extends State<DataTableRowDetailDemo> {
  late final _open = {...widget.open};

  void _toggle(_Shipment s) => setState(
    () => _open.contains(s.id) ? _open.remove(s.id) : _open.add(s.id),
  );

  Widget _lines(_Shipment s, TableColumnGeometry columns) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AdminSpacing.sm),
    child: Column(
      children: [
        for (final (product, quantity) in s.lines)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AdminSpacing.xs),
            child: Stack(
              children: [
                columns.span(
                  'reference',
                  last: 'destination',
                  child: Text(product, style: context.type.body),
                ),
                columns.span(
                  'items',
                  child: Text(
                    '$quantity',
                    textAlign: TextAlign.end,
                    style: tableMutedStyle(context),
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Scaffold(
      backgroundColor: colors.background,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Shipments', style: context.type.heading),
            const Gap(AdminSpacing.lg),
            Panel(
              child: CollectionTable<_Shipment>(
                shrinkWrap: true,
                rows: _shipments,
                rowKey: (s) => s.id,
                rowAccent: (s) => switch (s.status) {
                  _Status.late => colors.danger,
                  _Status.due => colors.warning,
                  _ => null,
                },
                rowFill: (s) =>
                    s.status == _Status.onHold ? colors.surfaceMuted : null,
                rowDetail: (s) => _open.contains(s.id)
                    ? TableRowDetail(
                        builder: (_, columns) => _lines(s, columns),
                      )
                    : null,
                columns: [
                  TableColumn(
                    id: 'open',
                    label: '',
                    fixed: 52,
                    resizable: false,
                    cell: (s) => IconAction(
                      _open.contains(s.id)
                          ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded,
                      label: 'Lines of ${s.reference}',
                      expanded: _open.contains(s.id),
                      size: IconActionSize.small,
                      onPressed: () => _toggle(s),
                    ),
                  ),
                  TableColumn(
                    id: 'reference',
                    label: 'Shipment',
                    fixed: 120,
                    cell: (s) => Text(s.reference),
                  ),
                  TableColumn(
                    id: 'destination',
                    label: 'Destination',
                    flex: 2,
                    minWidth: 180,
                    cell: (s) => Text(s.destination),
                  ),
                  TableColumn(
                    id: 'carrier',
                    label: 'Carrier',
                    fixed: 100,
                    cell: (s) => Text(s.carrier),
                  ),
                  TableColumn(
                    id: 'status',
                    label: 'Status',
                    fixed: 120,
                    cell: (s) => switch (s.status) {
                      _Status.onTime => const Tag(
                        'On time',
                        severity: Severity.success,
                      ),
                      _Status.due => const Tag(
                        'Due today',
                        severity: Severity.warning,
                      ),
                      _Status.late => const Tag(
                        'Late',
                        severity: Severity.danger,
                      ),
                      _Status.onHold => const Tag('On hold'),
                    },
                  ),
                  TableColumn(
                    id: 'items',
                    label: 'Items',
                    fixed: 80,
                    numeric: true,
                    cell: (s) => Text('${s.lines.fold(0, (n, l) => n + l.$2)}'),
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
