// The samples under "A list in its address" in admin_ui's README.md,
// verbatim. They live in the example, which depends on flutterware; admin_ui
// does not. docs_barrels_readme_test.dart fails when the two differ, and
// list_address_recipe_test.dart runs them.

import 'package:admin_ui/admin_ui.dart';
import 'package:flutterware/router_outlet.dart';
import 'package:material_ui/material_ui.dart';

class const Order({required final int number, required final int total});

class const OrdersPage({
  super.key,
  required final CollectionFetcher<Order> fetcher,

  /// The query parameters of the page's address.
  required final Map<String, String> parameters,

  /// Puts these in the address, over the browser's current entry.
  required final ValueChanged<Map<String, String>> onParameters,
}) extends StatefulWidget {
  @override
  State<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends State<OrdersPage> {
  late final CollectionController<Order> _orders;
  late final CollectionAddress<Order> _address;

  @override
  void initState() {
    super.initState();
    _orders = CollectionController(
      // Read once, when the address has said what to read.
      autoLoad: false,
      fetcher: widget.fetcher,
      initialQuery: const CollectionQuery(sortKey: 'number', ascending: false),
    );
    _address = CollectionAddress(
      collection: _orders,
      parameters: widget.parameters,
      onChanged: (parameters) => widget.onParameters(parameters),
      fields: const {'number', 'total'},
    );
  }

  @override
  void didUpdateWidget(OrdersPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The browser's back button, or a link to this page.
    _address.follow(widget.parameters);
  }

  @override
  void dispose() {
    _address.dispose();
    _orders.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PageScaffold(
    title: 'Orders',
    scrollable: false,
    body: Collection<Order>(
      controller: _orders,
      columns: [
        TableColumn(
          label: 'Order',
          sortKey: 'number',
          cell: (order) => Text('#${order.number}'),
        ),
        TableColumn(
          label: 'Total',
          sortKey: 'total',
          cell: (order) => Text('${order.total}'),
        ),
      ],
    ),
  );
}

/// `/orders` in an outlet.
class const OrdersOutlet({
  super.key,
  required final CollectionFetcher<Order> fetcher,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => RouterOutlet({
    '': (path) => OrdersPage(
      fetcher: fetcher,
      parameters: path.queryParameters,
      onParameters: (parameters) =>
          context.go('${Uri(queryParameters: parameters)}', replace: true),
    ),
    ':number': (path) =>
        PageScaffold(title: 'Order ${path['number']}', body: const SizedBox()),
  });
}
