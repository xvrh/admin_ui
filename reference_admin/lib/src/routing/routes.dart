import '../api/shop_api.dart';
import '../keys/shell_keys.dart';

/// Every page of the app, typed. A route knows its URL, the navigation item
/// it lights, and the permission it needs; `AppRouteParser` reads one back
/// from a URL.
sealed class const AppRoute() {
  /// The URL shown in the browser and parsed back on a deep link.
  Uri get uri;

  /// The sidebar item this route belongs to.
  Nav? get nav => null;

  /// What the signed-in role needs to open it, beyond being signed in.
  Permission? get permission => null;

  /// Whether it is a page of the signed-out app.
  bool get isPublic => false;

  static Uri _uri(String path, [Map<String, String?> query = const {}]) {
    final params = {
      for (final e in query.entries)
        if (e.value != null) e.key: e.value!,
    };
    return Uri(path: path, queryParameters: params.isEmpty ? null : params);
  }

  @override
  bool operator ==(Object other) =>
      other is AppRoute && other.runtimeType == runtimeType && other.uri == uri;

  @override
  int get hashCode => uri.hashCode;

  @override
  String toString() => '$runtimeType($uri)';
}

class const SignIn({
  /// Where to go once signed in.
  final AppRoute? next,
}) extends AppRoute {
  @override
  Uri get uri => AppRoute._uri('/sign-in', {'next': next?.uri.toString()});
  @override
  bool get isPublic => true;
}

class const SetPassword(final String token) extends AppRoute {
  @override
  Uri get uri => AppRoute._uri('/set-password', {'token': token});
  @override
  bool get isPublic => true;
}

class const Dashboard() extends AppRoute {
  @override
  Uri get uri => AppRoute._uri('/');
  @override
  Nav get nav => Nav.dashboard;
}

class const Setup() extends AppRoute {
  @override
  Uri get uri => AppRoute._uri('/setup');
  @override
  Nav get nav => Nav.dashboard;
  @override
  Permission get permission => Permission.manageShop;
}

/// The page of a list, whose address says what the list shows.
sealed class const ListRoute() extends AppRoute {
  /// The list's part of the address, as `CollectionAddress` writes it.
  Map<String, String> get list;

  /// The same page with its list on [list].
  AppRoute withList(Map<String, String> list);
}

enum OrdersView { list, board }

class const Orders({
  final OrdersView view = OrdersView.list,

  @override final Map<String, String> list = const {},
}) extends ListRoute {
  @override
  Uri get uri => AppRoute._uri('/orders', {
    'view': view == OrdersView.board ? 'board' : null,
    ...list,
  });
  @override
  Orders withList(Map<String, String> list) => Orders(view: view, list: list);
  @override
  Nav get nav => Nav.orders;
}

class const OrderDetail(final int number) extends AppRoute {
  @override
  Uri get uri => AppRoute._uri('/orders/$number');
  @override
  Nav get nav => Nav.orders;
}

class const Customers({
  /// The customer whose quick view is open.
  final String? selected,

  @override final Map<String, String> list = const {},
}) extends ListRoute {
  @override
  Uri get uri => AppRoute._uri('/customers', {'selected': selected, ...list});
  @override
  Customers withList(Map<String, String> list) =>
      Customers(selected: selected, list: list);
  @override
  Nav get nav => Nav.customers;
}

class const Products({@override final Map<String, String> list = const {}})
    extends ListRoute {
  @override
  Uri get uri => AppRoute._uri('/products', list);
  @override
  Products withList(Map<String, String> list) => Products(list: list);
  @override
  Nav get nav => Nav.products;
}

class const NewProduct() extends AppRoute {
  @override
  Uri get uri => AppRoute._uri('/products/new');
  @override
  Nav get nav => Nav.products;
  @override
  Permission get permission => Permission.editCatalogue;
}

enum ProductTab { details, history }

class const ProductDetail(
  final String id, {
  final ProductTab tab = ProductTab.details,
}) extends AppRoute {
  @override
  Uri get uri => AppRoute._uri('/products/$id', {
    'tab': tab == ProductTab.history ? 'history' : null,
  });
  @override
  Nav get nav => Nav.products;
}

class const Media() extends AppRoute {
  @override
  Uri get uri => AppRoute._uri('/media');
  @override
  Nav get nav => Nav.media;
}

class const Team() extends AppRoute {
  @override
  Uri get uri => AppRoute._uri('/team');
  @override
  Nav get nav => Nav.team;
  @override
  Permission get permission => Permission.manageTeam;
}

class const SettingsAppearance() extends AppRoute {
  @override
  Uri get uri => AppRoute._uri('/settings/appearance');
  @override
  Nav get nav => Nav.settings;
}

class const SettingsProfile() extends AppRoute {
  @override
  Uri get uri => AppRoute._uri('/settings/profile');
  @override
  Nav get nav => Nav.settings;
}

class const SettingsShop() extends AppRoute {
  @override
  Uri get uri => AppRoute._uri('/settings/shop');
  @override
  Nav get nav => Nav.settings;
  @override
  Permission get permission => Permission.manageShop;
}

/// A page the signed-in role may not open. The URL stays the one asked for.
class const Forbidden(final AppRoute from) extends AppRoute {
  @override
  Uri get uri => from.uri;
  @override
  Nav? get nav => from.nav;
}

class const NotFound(final String path) extends AppRoute {
  @override
  Uri get uri => Uri.parse(path);
}

/// Every page a signed-in owner can reach, one of each: what the layout
/// sweep and the smoke scenario visit.
const everyPage = <AppRoute>[
  Dashboard(),
  Setup(),
  Orders(),
  Orders(view: OrdersView.board),
  OrderDetail(1042),
  Customers(),
  Products(),
  NewProduct(),
  ProductDetail('p-12'),
  ProductDetail('p-12', tab: ProductTab.history),
  Media(),
  Team(),
  SettingsAppearance(),
  SettingsProfile(),
  SettingsShop(),
  NotFound('/nowhere'),
];
