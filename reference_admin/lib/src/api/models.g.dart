// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Map<String, dynamic> _$StaffMemberToJson(StaffMember instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'email': instance.email,
      'role': _$RoleEnumMap[instance.role]!,
      'status': _$StaffStatusEnumMap[instance.status]!,
      'lastActiveAt': instance.lastActiveAt?.toUtc().toIso8601String(),
    };

const _$RoleEnumMap = {
  Role.owner: 'owner',
  Role.manager: 'manager',
  Role.staff: 'staff',
  Role.viewer: 'viewer',
};

const _$StaffStatusEnumMap = {
  StaffStatus.active: 'active',
  StaffStatus.invited: 'invited',
  StaffStatus.deactivated: 'deactivated',
};

Map<String, dynamic> _$UserPrefsToJson(UserPrefs instance) => <String, dynamic>{
  'theme': instance.theme,
  'mode': _$AppearanceModeEnumMap[instance.mode]!,
  'accent': instance.accent,
  'density': _$DensityEnumMap[instance.density]!,
  'locale': instance.locale,
  'reduceMotion': instance.reduceMotion,
};

const _$AppearanceModeEnumMap = {
  AppearanceMode.system: 'system',
  AppearanceMode.light: 'light',
  AppearanceMode.dark: 'dark',
};

const _$DensityEnumMap = {
  Density.compact: 'compact',
  Density.standard: 'standard',
  Density.comfortable: 'comfortable',
};

Map<String, dynamic> _$VariantToJson(Variant instance) => <String, dynamic>{
  'size': instance.size,
  'skuSuffix': instance.skuSuffix,
  'priceDeltaCents': instance.priceDeltaCents,
  'stock': instance.stock,
};

Map<String, dynamic> _$CustomerToJson(Customer instance) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'email': instance.email,
  'city': instance.city,
  'country': instance.country,
  'tags': instance.tags,
  'createdAt': instance.createdAt.toUtc().toIso8601String(),
};

Map<String, dynamic> _$OrderLineToJson(OrderLine instance) => <String, dynamic>{
  'productId': instance.productId,
  'productName': instance.productName,
  'sku': instance.sku,
  'photoId': instance.photoId,
  'variant': instance.variant,
  'qty': instance.qty,
  'unitCents': instance.unitCents,
};

Map<String, dynamic> _$AddressToJson(Address instance) => <String, dynamic>{
  'name': instance.name,
  'line1': instance.line1,
  'postcode': instance.postcode,
  'city': instance.city,
  'country': instance.country,
};

Map<String, dynamic> _$OrderEventToJson(OrderEvent instance) =>
    <String, dynamic>{
      'kind': _$OrderEventKindEnumMap[instance.kind]!,
      'at': instance.at.toUtc().toIso8601String(),
      'by': instance.by,
      'detail': instance.detail,
    };

const _$OrderEventKindEnumMap = {
  OrderEventKind.placed: 'placed',
  OrderEventKind.paid: 'paid',
  OrderEventKind.picking: 'picking',
  OrderEventKind.packed: 'packed',
  OrderEventKind.shipped: 'shipped',
  OrderEventKind.delivered: 'delivered',
  OrderEventKind.cancelled: 'cancelled',
  OrderEventKind.refunded: 'refunded',
  OrderEventKind.note: 'note',
  OrderEventKind.emailed: 'emailed',
};

Map<String, dynamic> _$AppNotificationToJson(AppNotification instance) =>
    <String, dynamic>{
      'id': instance.id,
      'kind': _$NotificationKindEnumMap[instance.kind]!,
      'subject': instance.subject,
      'actor': instance.actor,
      'at': instance.at.toUtc().toIso8601String(),
      'read': instance.read,
      'route': instance.route,
    };

const _$NotificationKindEnumMap = {
  NotificationKind.lowStock: 'lowStock',
  NotificationKind.newOrder: 'newOrder',
  NotificationKind.refundRequest: 'refundRequest',
  NotificationKind.mention: 'mention',
  NotificationKind.system: 'system',
};

Map<String, dynamic> _$ShippingZoneToJson(ShippingZone instance) =>
    <String, dynamic>{
      'name': instance.name,
      'countries': instance.countries,
      'rateCents': instance.rateCents,
    };

Map<String, dynamic> _$ShopSettingsToJson(ShopSettings instance) =>
    <String, dynamic>{
      'name': instance.name,
      'supportEmail': instance.supportEmail,
      'currency': instance.currency,
      'taxRatePercent': instance.taxRatePercent,
      'languages': instance.languages,
      'shippingZones': instance.shippingZones.map((e) => e.toJson()).toList(),
      'setupComplete': instance.setupComplete,
    };
