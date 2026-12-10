import 'package:collection/collection.dart';
import 'package:json_annotation/json_annotation.dart';

import 'wire.dart';

part 'models.g.dart';

/// Text in each of the shop's languages, keyed `en`, `fr`, `ar`. A language
/// with no entry is missing, not empty.
typedef Translated = Map<String, String>;

/// The languages the shop sells in, source first.
const shopLanguages = ['en', 'fr', 'ar'];

/// [text] in [language], else English, else any: what a list shows.
String inLanguage(Translated text, String language) =>
    text[language] ?? text['en'] ?? text.values.firstOrNull ?? '';

// ---------------------------------------------------------------------------
// Staff, roles and sessions

enum Role { owner, manager, staff, viewer }

enum Permission { editCatalogue, manageOrders, refund, manageTeam, manageShop }

/// What each role may do. The UI hides what a role may not do; the fake
/// refuses it with `ShopError.forbidden` all the same.
const rolePermissions = <Role, Set<Permission>>{
  Role.owner: {
    Permission.editCatalogue,
    Permission.manageOrders,
    Permission.refund,
    Permission.manageTeam,
    Permission.manageShop,
  },
  Role.manager: {
    Permission.editCatalogue,
    Permission.manageOrders,
    Permission.refund,
    Permission.manageShop,
  },
  Role.staff: {Permission.editCatalogue, Permission.manageOrders},
  Role.viewer: {},
};

extension RoleAccess on Role {
  bool can(Permission permission) =>
      rolePermissions[this]!.contains(permission);
}

enum StaffStatus { active, invited, deactivated }

@wire
class const StaffMember({
  required final String id,
  required final String name,
  required final String email,
  required final Role role,
  required final StaffStatus status,
  final DateTime? lastActiveAt,
}) {
  StaffMember copyWith({
    String? name,
    Role? role,
    StaffStatus? status,
    DateTime? lastActiveAt,
  }) => StaffMember(
    id: id,
    name: name ?? this.name,
    email: email,
    role: role ?? this.role,
    status: status ?? this.status,
    lastActiveAt: lastActiveAt ?? this.lastActiveAt,
  );

  Map<String, Object?> toJson() => _$StaffMemberToJson(this);
}

class const Session({
  required final String token,
  required final StaffMember staff,

  /// The shop's name as it stood at sign-in: empty until setup names it.
  required final String shopName,
}) {
  Session copyWith({String? shopName}) =>
      Session(token: token, staff: staff, shopName: shopName ?? this.shopName);
}

class const Invite({
  required final String token,
  required final String email,
  required final String name,
  required final Role role,
  required final String invitedBy,
  required final DateTime expiresAt,
});

// ---------------------------------------------------------------------------
// Preferences

enum AppearanceMode { system, light, dark }

enum Density { compact, standard, comfortable }

/// One staff member's appearance, stored by the shop so it follows them
/// from one device to the next.
@wire
class const UserPrefs({
  final String? theme,
  final AppearanceMode mode = AppearanceMode.system,

  /// The accent seed as ARGB, or null for the theme's own primary.
  final int? accent,
  final Density density = Density.standard,

  /// A language tag, or null to follow the device.
  final String? locale,
  final bool reduceMotion = false,
}) {
  UserPrefs copyWith({
    String? theme,
    AppearanceMode? mode,
    int? Function()? accent,
    Density? density,
    String? Function()? locale,
    bool? reduceMotion,
  }) => UserPrefs(
    theme: theme ?? this.theme,
    mode: mode ?? this.mode,
    accent: accent != null ? accent() : this.accent,
    density: density ?? this.density,
    locale: locale != null ? locale() : this.locale,
    reduceMotion: reduceMotion ?? this.reduceMotion,
  );

  Map<String, Object?> toJson() => _$UserPrefsToJson(this);
}

// ---------------------------------------------------------------------------
// Catalogue

enum ProductStatus { draft, active, archived }

class const Category({
  required final String id,
  required final Translated name,
  final String? parentId,
});

class const Supplier({
  required final String id,
  required final String name,
  required final String email,
  required final String country,

  /// Payment terms in days.
  required final int terms,
});

@wire
class const Variant({
  required final String size,
  required final String skuSuffix,
  required final int priceDeltaCents,
  required final int stock,
}) {
  Map<String, Object?> toJson() => _$VariantToJson(this);

  @override
  bool operator ==(Object other) =>
      other is Variant &&
      other.size == size &&
      other.skuSuffix == skuSuffix &&
      other.priceDeltaCents == priceDeltaCents &&
      other.stock == stock;

  @override
  int get hashCode => Object.hash(size, skuSuffix, priceDeltaCents, stock);
}

/// A photo's framing: the kept rectangle and the focal point as fractions of
/// the image, and the turns and flips applied before them.
class const PhotoCrop({
  final double left = 0,
  final double top = 0,
  final double right = 1,
  final double bottom = 1,
  final (double, double)? focal,
  final int quarterTurns = 0,
  final bool flipH = false,
  final bool flipV = false,
  final double angle = 0,
}) {
  Map<String, Object?> toJson() => {
    'rect': [left, top, right, bottom],
    if (focal case (final x, final y)) 'focal': [x, y],
    'quarterTurns': quarterTurns,
    'flipH': flipH,
    'flipV': flipV,
    'angle': angle,
  };

  @override
  bool operator ==(Object other) =>
      other is PhotoCrop &&
      other.left == left &&
      other.top == top &&
      other.right == right &&
      other.bottom == bottom &&
      other.focal == focal &&
      other.quarterTurns == quarterTurns &&
      other.flipH == flipH &&
      other.flipV == flipV &&
      other.angle == angle;

  @override
  int get hashCode => Object.hash(
    left,
    top,
    right,
    bottom,
    focal,
    quarterTurns,
    flipH,
    flipV,
    angle,
  );
}

class const Product({
  required final String id,
  required final String sku,
  required final Translated name,
  required final Translated description,
  required final String categoryId,
  required final List<String> tags,
  required final int priceCents,
  final int? compareAtCents,
  required final int stock,
  required final int lowStockAt,
  required final ProductStatus status,
  required final bool featured,
  final DateTime? availableFrom,

  /// The shelf label's colour, as ARGB.
  required final int labelColor,

  /// Care instructions: `light`, `water`, … to a short value.
  required final Map<String, String> care,
  required final List<Variant> variants,
  required final List<String> photoIds,

  /// How each photo is framed, by asset id; a photo shown whole has none.
  final Map<String, PhotoCrop> photoCrops = const {},
  required final String supplierId,
  required final int revision,
  required final DateTime updatedAt,
  required final String updatedBy,
}) {
  bool get isLowStock => stock <= lowStockAt;

  /// The shop languages [name] or [description] lacks.
  List<String> get missingLanguages => [
    for (final language in shopLanguages)
      if (!name.containsKey(language) || !description.containsKey(language))
        language,
  ];

  Product copyWith({
    String? sku,
    Translated? name,
    Translated? description,
    String? categoryId,
    List<String>? tags,
    int? priceCents,
    int? Function()? compareAtCents,
    int? stock,
    int? lowStockAt,
    ProductStatus? status,
    bool? featured,
    DateTime? Function()? availableFrom,
    int? labelColor,
    Map<String, String>? care,
    List<Variant>? variants,
    List<String>? photoIds,
    Map<String, PhotoCrop>? photoCrops,
    String? supplierId,
    int? revision,
    DateTime? updatedAt,
    String? updatedBy,
  }) => Product(
    id: id,
    sku: sku ?? this.sku,
    name: name ?? this.name,
    description: description ?? this.description,
    categoryId: categoryId ?? this.categoryId,
    tags: tags ?? this.tags,
    priceCents: priceCents ?? this.priceCents,
    compareAtCents: compareAtCents != null
        ? compareAtCents()
        : this.compareAtCents,
    stock: stock ?? this.stock,
    lowStockAt: lowStockAt ?? this.lowStockAt,
    status: status ?? this.status,
    featured: featured ?? this.featured,
    availableFrom: availableFrom != null ? availableFrom() : this.availableFrom,
    labelColor: labelColor ?? this.labelColor,
    care: care ?? this.care,
    variants: variants ?? this.variants,
    photoIds: photoIds ?? this.photoIds,
    photoCrops: photoCrops ?? this.photoCrops,
    supplierId: supplierId ?? this.supplierId,
    revision: revision ?? this.revision,
    updatedAt: updatedAt ?? this.updatedAt,
    updatedBy: updatedBy ?? this.updatedBy,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'sku': sku,
    'name': name,
    'description': description,
    'categoryId': categoryId,
    'tags': tags,
    'priceCents': priceCents,
    'compareAtCents': compareAtCents,
    'stock': stock,
    'lowStockAt': lowStockAt,
    'status': status.name,
    'featured': featured,
    'availableFrom': availableFrom?.toUtc().toIso8601String(),
    'labelColor': labelColor,
    'care': care,
    'variants': [for (final v in variants) v.toJson()],
    'photoIds': photoIds,
    if (photoCrops.isNotEmpty)
      'photoCrops': {
        for (final MapEntry(:key, :value) in photoCrops.entries)
          key: value.toJson(),
      },
    'supplierId': supplierId,
    'revision': revision,
    'updatedAt': updatedAt.toUtc().toIso8601String(),
    'updatedBy': updatedBy,
  };
}

/// What `createProduct` takes: the fields the new-product form asks for.
class const ProductDraft({
  required final String sku,
  required final Translated name,
  required final String categoryId,
  required final int priceCents,
  final int stock = 0,
  final ProductStatus status = ProductStatus.draft,
});

class const ProductRevision({
  required final String productId,
  required final int version,
  required final DateTime at,
  required final String by,
  required final Product snapshot,
});

// ---------------------------------------------------------------------------
// Customers and orders

@wire
class const Customer({
  required final String id,
  required final String name,
  required final String email,
  required final String city,
  required final String country,
  required final List<String> tags,
  required final DateTime createdAt,
}) {
  Map<String, Object?> toJson() => _$CustomerToJson(this);
}

enum OrderStatus {
  pending,
  paid,
  picking,
  packed,
  shipped,
  delivered,
  cancelled;

  /// Paid for, and not yet handed to the carrier.
  bool get toShip => this == paid || this == picking || this == packed;

  /// Whether an order may go from this status to [next]: payment moves a
  /// pending order on; the fulfilment steps go either way until shipping;
  /// a shipped order can only be delivered; cancelling is for before it
  /// ships; delivered and cancelled are final.
  bool canBecome(OrderStatus next) => switch (this) {
    _ when next == this => true,
    pending => next == paid || next == cancelled,
    paid || picking || packed => next != pending && next != delivered,
    shipped => next == delivered,
    delivered || cancelled => false,
  };
}

enum PaymentMethod { card, bankTransfer }

enum OrderChannel { online, marketStall, wholesale }

@wire
class OrderLine {
  final String productId;

  /// The product's name and SKU when it was ordered, as a shop keeps them on
  /// the order: a later rename or deletion does not rewrite it.
  final Translated productName;
  final String sku;

  /// The media id of the product's cover photo when it was ordered, or null
  /// when it had none.
  final String? photoId;

  /// The variant's size, or null for the product itself.
  final String? variant;
  final int qty;
  final int unitCents;

  const OrderLine({
    required this.productId,
    required this.productName,
    required this.sku,
    this.photoId,
    this.variant,
    required this.qty,
    required this.unitCents,
  });

  /// A line for [product] at its current price.
  OrderLine.of(
    Product product, {
    this.variant,
    required this.qty,
    int? unitCents,
  }) : productId = product.id,
       productName = product.name,
       sku = product.sku,
       photoId = product.photoIds.firstOrNull,
       unitCents = unitCents ?? product.priceCents;

  @JsonKey(includeToJson: false)
  int get totalCents => qty * unitCents;

  Map<String, Object?> toJson() => _$OrderLineToJson(this);
}

@wire
class const Address({
  required final String name,
  required final String line1,
  required final String postcode,
  required final String city,
  required final String country,
}) {
  Map<String, Object?> toJson() => _$AddressToJson(this);
}

enum OrderEventKind {
  placed,
  paid,
  picking,
  packed,
  shipped,
  delivered,
  cancelled,
  refunded,
  note,
  emailed,
}

@wire
class const OrderEvent({
  required final OrderEventKind kind,
  required final DateTime at,

  /// Who did it: a staff member's name, or null for the customer or system.
  final String? by,

  /// The note's text (with mention tokens), a refund's amount and reason.
  final String? detail,
}) {
  Map<String, Object?> toJson() => _$OrderEventToJson(this);
}

class const Order({
  /// The customer-facing number, shown as `#1042`.
  required final int number,
  required final String customerId,
  required final String customerName,
  required final String customerEmail,
  required final DateTime placedAt,
  required final OrderStatus status,
  required final PaymentMethod payment,
  required final OrderChannel channel,
  final int refundedCents = 0,
  final bool refundRequested = false,
  required final List<OrderLine> lines,
  required final int shippingCents,
  required final Address shipTo,
  required final List<OrderEvent> events,

  /// Notes, oldest first, in the kit's mention-token form.
  final List<String> notes = const [],
}) {
  String get label => '#$number';

  int get subtotalCents => lines.fold(0, (sum, l) => sum + l.totalCents);
  int get totalCents => subtotalCents + shippingCents;

  /// The VAT included in [totalCents] at [taxRatePercent].
  int taxCents([int taxRatePercent = 20]) =>
      (totalCents * taxRatePercent / (100 + taxRatePercent)).round();

  int get refundableCents => totalCents - refundedCents;
  bool get partiallyRefunded => refundedCents > 0 && refundedCents < totalCents;
  int get itemCount => lines.fold(0, (sum, l) => sum + l.qty);

  Order copyWith({
    OrderStatus? status,
    int? refundedCents,
    bool? refundRequested,
    List<OrderEvent>? events,
    List<String>? notes,
  }) => Order(
    number: number,
    customerId: customerId,
    customerName: customerName,
    customerEmail: customerEmail,
    placedAt: placedAt,
    status: status ?? this.status,
    payment: payment,
    channel: channel,
    refundedCents: refundedCents ?? this.refundedCents,
    refundRequested: refundRequested ?? this.refundRequested,
    lines: lines,
    shippingCents: shippingCents,
    shipTo: shipTo,
    events: events ?? this.events,
    notes: notes ?? this.notes,
  );

  Map<String, Object?> toJson() => {
    'number': number,
    'customerId': customerId,
    'placedAt': placedAt.toUtc().toIso8601String(),
    'status': status.name,
    'payment': payment.name,
    'channel': channel.name,
    'refundedCents': refundedCents,
    'refundRequested': refundRequested,
    'lines': [for (final l in lines) l.toJson()],
    'shippingCents': shippingCents,
    'shipTo': shipTo.toJson(),
    'events': [for (final e in events) e.toJson()],
    'notes': notes,
  };
}

// ---------------------------------------------------------------------------
// Dashboard

enum DashboardRange {
  days7(7),
  days30(30),
  days90(90);

  final int days;
  const DashboardRange(this.days);
}

class const TopProduct({
  required final String productId,
  required final Translated name,
  required final int units,
  required final int revenueCents,
});

/// What needs someone's attention today.
class const AttentionCounts({
  required final int toShip,
  required final int lowStock,
  required final int missingTranslations,
  required final int refundRequests,
});

class const DashboardStats({
  required final DashboardRange range,

  /// Revenue net of refunds, cancelled orders left out.
  required final int revenueCents,
  required final int orders,
  required final int averageOrderCents,
  required final int newCustomers,

  /// The same four over the period before, for the deltas.
  required final int previousRevenueCents,
  required final int previousOrders,
  required final int previousAverageOrderCents,
  required final int previousNewCustomers,

  /// One value per day of the range, oldest first.
  required final List<int> revenueSeries,
  required final List<int> ordersSeries,
  required final List<int> customersSeries,
  required final List<TopProduct> topProducts,

  /// Orders per channel over the range.
  required final Map<OrderChannel, int> channels,
  required final AttentionCounts attention,
}) {
  /// A shop with nothing sold yet.
  bool get isEmpty => orders == 0 && previousOrders == 0;
}

// ---------------------------------------------------------------------------
// Notifications, the frame's badges, search

enum NotificationKind { lowStock, newOrder, refundRequest, mention, system }

/// One inbox row. The frame words it from [kind] and [subject] in the app's
/// language, so a row reads right in French too.
@wire
class const AppNotification({
  required final String id,
  required final NotificationKind kind,

  /// What it is about: a product name, an order label, a teammate's note.
  required final Translated subject,

  /// Who caused it, for a mention.
  final String? actor,
  required final DateTime at,
  required final bool read,

  /// The app path it opens, such as `/orders/1042`.
  required final String route,
}) {
  AppNotification copyWith({String? id, bool? read}) => AppNotification(
    id: id ?? this.id,
    kind: kind,
    subject: subject,
    actor: actor,
    at: at,
    read: read ?? this.read,
    route: route,
  );

  Map<String, Object?> toJson() => _$AppNotificationToJson(this);
}

/// The counts the navigation shows beside its items.
class const NavBadges({
  required final int toShip,
  required final int unreadNotifications,
});

class const SearchHits({
  final List<Order> orders = const [],
  final List<Product> products = const [],
  final List<Customer> customers = const [],
}) {
  bool get isEmpty => orders.isEmpty && products.isEmpty && customers.isEmpty;
}

// ---------------------------------------------------------------------------
// Shop settings

@wire
class const ShippingZone({
  required final String name,
  required final List<String> countries,
  required final int rateCents,
}) {
  Map<String, Object?> toJson() => _$ShippingZoneToJson(this);

  @override
  bool operator ==(Object other) =>
      other is ShippingZone &&
      other.name == name &&
      const ListEquality<String>().equals(other.countries, countries) &&
      other.rateCents == rateCents;

  @override
  int get hashCode => Object.hash(name, Object.hashAll(countries), rateCents);
}

@wire
class const ShopSettings({
  required final String name,
  required final String supportEmail,
  required final String currency,
  required final double taxRatePercent,
  required final List<String> languages,
  required final List<ShippingZone> shippingZones,
  required final bool setupComplete,
}) {
  static const blank = ShopSettings(
    name: '',
    supportEmail: '',
    currency: 'EUR',
    taxRatePercent: 20,
    languages: ['en'],
    shippingZones: [],
    setupComplete: false,
  );

  ShopSettings copyWith({
    String? name,
    String? supportEmail,
    String? currency,
    double? taxRatePercent,
    List<String>? languages,
    List<ShippingZone>? shippingZones,
    bool? setupComplete,
  }) => ShopSettings(
    name: name ?? this.name,
    supportEmail: supportEmail ?? this.supportEmail,
    currency: currency ?? this.currency,
    taxRatePercent: taxRatePercent ?? this.taxRatePercent,
    languages: languages ?? this.languages,
    shippingZones: shippingZones ?? this.shippingZones,
    setupComplete: setupComplete ?? this.setupComplete,
  );

  Map<String, Object?> toJson() => _$ShopSettingsToJson(this);
}

// ---------------------------------------------------------------------------
// Realtime

sealed class const ShopEvent();

/// An order was placed on the storefront.
final class const NewOrderEvent(final Order order) extends ShopEvent;

/// A product fell to its low-stock threshold.
final class const StockLowEvent(final Product product) extends ShopEvent;

/// A notification arrived for the signed-in staff member.
final class const NotificationEvent(final AppNotification notification)
    extends ShopEvent;

/// Orders changed on the server, by this session or another.
final class const OrdersChangedEvent(final List<int> numbers) extends ShopEvent;
