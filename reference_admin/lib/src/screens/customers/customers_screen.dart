import 'dart:async';

import 'package:admin_ui/collection.dart';
import 'package:admin_ui/l10n.dart';
import 'package:admin_ui/shell.dart';
import 'package:admin_ui/theme.dart';
import 'package:admin_ui/widgets.dart';
import 'package:material_ui/material_ui.dart';

import '../../api/shop_api.dart';
import '../../keys/orders_keys.dart';
import '../../l10n/money.dart';
import '../../l10n/ref_strings.dart';
import '../../routing/routes.dart';
import '../../services.dart';
import '../../widgets/page_width.dart';
import '../orders/order_widgets.dart';
import 'customer_quick_view.dart';

/// Everyone who has ordered, searchable by name (in either script), email
/// or city. A row opens the customer's quick view in a side sheet, which
/// the URL names, so a link from an order opens it too.
class const CustomersScreen({super.key, required final Customers route})
    extends StatefulWidget {
  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  late final AppServices _services = context.services;

  late final _list = CollectionController<Customer>(
    autoLoad: false,
    fetcher: _services.api.listCustomers,
    rowKey: (c) => c.id,
    initialQuery: const CollectionQuery(sortKey: CustomerFields.name),
  );

  late final CollectionAddress<Customer> _address;

  /// The customer whose sheet is open, and the sheet.
  String? _open;
  ModalRoute<Object?>? _sheet;

  @override
  void initState() {
    super.initState();
    _address = CollectionAddress(
      collection: _list,
      parameters: widget.route.list,
      onChanged: _services.router.amendList<Customers>,
      fields: CustomerFields.all,
    );
    _follow();
  }

  @override
  void didUpdateWidget(CustomersScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    _address.follow(widget.route.list);
    _follow();
  }

  @override
  void dispose() {
    _address.dispose();
    _list.dispose();
    super.dispose();
  }

  /// Opens the sheet the route names, once this frame is built, in place of
  /// the one open; closes that one when it names none, as when the browser
  /// goes back to the list.
  void _follow() {
    final id = widget.route.selected;
    if (id == _open) return;
    _open = id;
    final known = _list.items.where((c) => c.id == id).firstOrNull;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _closeSheet();
      if (id != null) unawaited(_show(id, known));
    });
  }

  void _closeSheet() {
    final sheet = _sheet;
    _sheet = null;
    if (sheet == null || !sheet.isActive) return;
    if (sheet.isCurrent) {
      sheet.navigator!.pop();
    } else {
      sheet.navigator!.removeRoute(sheet);
    }
  }

  Future<void> _show(String id, Customer? known) async {
    final width = MediaQuery.sizeOf(context).width;
    await showSideSheet<void>(
      context,
      // FRICTION(F-002): no bottom sheet; a phone's quick view takes the
      // whole width.
      width: AdminBreakpoint.of(context).isCompact ? width : 480,
      builder: (sheet) {
        _sheet = ModalRoute.of(sheet);
        return CustomerQuickView(
          key: OrdersKeys.customerSheet,
          customerId: id,
          initial: known,
          onOpenOrder: (order) {
            Navigator.of(sheet).pop();
            _open = null;
            _services.router.go(OrderDetail(order.number));
          },
        );
      },
    );
    if (!mounted || _open != id) return;
    _open = null;
    if (widget.route.selected == id) {
      final list = Customers(list: widget.route.list);
      unawaited(_services.router.go(list, confirm: false));
    }
  }

  /// The list as it is, with [customer]'s sheet open.
  Customers _opened(Customer customer) =>
      Customers(selected: customer.id, list: widget.route.list);

  List<TableColumn<Customer>> _columns(BuildContext context) {
    final strings = context.strings.orders;
    final muted = tableMutedStyle(context);
    return [
      TableColumn(
        id: CustomerFields.name,
        label: strings.columnCustomer,
        flex: 3,
        minWidth: 220,
        pinned: true,
        sortKey: CustomerFields.name,
        cellBuilder: (context, c) => Row(
          key: OrdersKeys.customerRow(c.id),
          mainAxisSize: MainAxisSize.min,
          children: [
            Avatar(name: c.name, size: 28),
            const Gap(AdminSpacing.sm),
            Flexible(
              child: Text(
                c.name,
                style: context.type.bodyStrong,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
      TableColumn(
        id: CustomerFields.email,
        label: strings.columnEmail,
        flex: 3,
        minWidth: 200,
        sortKey: CustomerFields.email,
        cellBuilder: (context, c) => Text(bidiIsolate(c.email), style: muted),
      ),
      TableColumn(
        id: CustomerFields.city,
        label: strings.columnCity,
        flex: 3,
        minWidth: 200,
        sortKey: CustomerFields.city,
        cellBuilder: (context, c) => Text(
          strings.place(bidiIsolate(c.city), strings.countryName(c.country)),
        ),
      ),
      TableColumn(
        id: CustomerFields.tags,
        label: strings.columnTags,
        fixed: 140,
        cellBuilder: (context, c) => CustomerTags(c.tags),
      ),
      TableColumn(
        id: CustomerFields.createdAt,
        label: strings.columnSince,
        fixed: 150,
        sortKey: CustomerFields.createdAt,
        cellBuilder: (context, c) =>
            Text(formatDate(context, c.createdAt), style: muted),
      ),
    ];
  }

  Widget _card(BuildContext context, Customer c) {
    final muted = context.type.caption.copyWith(
      color: context.colors.foregroundMuted,
    );
    return Padding(
      key: OrdersKeys.customerRow(c.id),
      padding: const EdgeInsets.all(AdminSpacing.lg),
      child: Row(
        children: [
          Avatar(name: c.name, size: 36),
          const Gap(AdminSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.name, style: context.type.bodyStrong),
                Text(
                  bidiIsolate(c.email),
                  style: muted,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  context.strings.orders.place(
                    bidiIsolate(c.city),
                    context.strings.orders.countryName(c.country),
                  ),
                  style: muted,
                ),
              ],
            ),
          ),
          if (c.tags.isNotEmpty) CustomerTags(c.tags),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.strings;
    final compact = AdminBreakpoint.of(context).isCompact;
    final collection = ListenableBuilder(
      listenable: _services.appearance,
      builder: (context, _) => Collection<Customer>(
        key: OrdersKeys.customerList,
        controller: _list,
        columns: _columns(context),
        density: _services.appearance.density,
        onRowTap: (c) => context.go(_opened(c)),
        rowUri: (c) => _opened(c).uri,
        compactViewMode: CollectionViewMode.cards,
        cardBuilder: _card,
        // The page has its gutter: the cards start on the line of the
        // search box above them.
        gridPadding: const EdgeInsets.symmetric(vertical: AdminSpacing.xl),
        empty: EmptyState(
          icon: Icons.people_outline,
          title: strings.orders.noCustomersTitle,
          message: strings.orders.noCustomersMessage,
        ),
      ),
    );
    return PageScaffold(
      maxWidth: pageMaxWidth,
      title: strings.shell.navCustomers,
      scrollable: false,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CollectionToolbar(
            searchController: _list.searchController,
            searchHint: strings.orders.searchCustomers,
            searchMaxWidth: 400,
          ),
          const Gap(AdminSpacing.md),
          Expanded(child: compact ? collection : Panel(child: collection)),
        ],
      ),
    );
  }
}
