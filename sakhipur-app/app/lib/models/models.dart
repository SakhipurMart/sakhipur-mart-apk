import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/i18n.dart';
import '../core/utils.dart';

List<String> _strList(dynamic v) =>
    v is List ? v.map((e) => e.toString()).toList() : <String>[];

class Category {
  final String id;
  final String nameBn, nameEn, iconUrl, emoji;
  final int order;
  Category({
    required this.id,
    required this.nameBn,
    required this.nameEn,
    required this.iconUrl,
    required this.emoji,
    required this.order,
  });
  String get name => loc(nameBn, nameEn);
  factory Category.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? {};
    return Category(
      id: d.id,
      nameBn: m['nameBn'] ?? '',
      nameEn: m['nameEn'] ?? '',
      iconUrl: m['iconUrl'] ?? '',
      emoji: m['emoji'] ?? '',
      order: toInt(m['order']),
    );
  }
}

class Shop {
  final String id;
  final String nameBn, nameEn, logoUrl, coverUrl, address, phone;
  final double lat, lng, rating;
  final int ratingCount, deliveryMinutes;
  final List<String> categoryIds;
  final String openTime, closeTime; // "09:00" "22:00"
  final bool isOpenOverride; // admin master switch (true = allowed to be open)
  final bool featured;
  Shop({
    required this.id,
    required this.nameBn,
    required this.nameEn,
    required this.logoUrl,
    required this.coverUrl,
    required this.address,
    required this.phone,
    required this.lat,
    required this.lng,
    required this.rating,
    required this.ratingCount,
    required this.deliveryMinutes,
    required this.categoryIds,
    required this.openTime,
    required this.closeTime,
    required this.isOpenOverride,
    required this.featured,
  });
  String get name => loc(nameBn, nameEn);

  /// Open now = admin switch on AND current time inside opening hours (if set).
  bool get isOpenNow {
    if (!isOpenOverride) return false;
    if (openTime.isEmpty || closeTime.isEmpty) return true;
    final now = DateTime.now();
    final cur = now.hour * 60 + now.minute;
    final o = _mins(openTime), c = _mins(closeTime);
    if (o == null || c == null) return true;
    return c > o ? (cur >= o && cur < c) : (cur >= o || cur < c);
  }

  static int? _mins(String s) {
    final p = s.split(':');
    if (p.length != 2) return null;
    final h = int.tryParse(p[0]), m = int.tryParse(p[1]);
    if (h == null || m == null) return null;
    return h * 60 + m;
  }

  factory Shop.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? {};
    return Shop(
      id: d.id,
      nameBn: m['nameBn'] ?? '',
      nameEn: m['nameEn'] ?? '',
      logoUrl: m['logoUrl'] ?? '',
      coverUrl: m['coverUrl'] ?? '',
      address: m['address'] ?? '',
      phone: m['phone'] ?? '',
      lat: toDouble(m['lat']),
      lng: toDouble(m['lng']),
      rating: toDouble(m['rating']),
      ratingCount: toInt(m['ratingCount']),
      deliveryMinutes: toInt(m['deliveryMinutes'], 30),
      categoryIds: _strList(m['categoryIds']),
      openTime: m['openTime'] ?? '',
      closeTime: m['closeTime'] ?? '',
      isOpenOverride: m['isOpen'] ?? true,
      featured: m['featured'] ?? false,
    );
  }
}

class Product {
  final String id, shopId, categoryId;
  final String nameBn, nameEn, descBn, descEn, unit;
  final double price, oldPrice;
  final List<String> images;
  final bool available, featured, popular;
  /// Grams a customer can pick (e.g. 250, 500, 1000). Empty = normal per-piece product.
  /// When set, `price` is the price per 1 kg.
  final List<int> weightOptions;
  /// Admin allows the customer to type any amount (grams) instead of only the quick options.
  final bool customWeight;
  final int customMinGrams;
  Product({
    required this.id,
    required this.shopId,
    required this.categoryId,
    required this.nameBn,
    required this.nameEn,
    required this.descBn,
    required this.descEn,
    required this.unit,
    required this.price,
    required this.oldPrice,
    required this.images,
    required this.available,
    required this.featured,
    required this.popular,
    this.weightOptions = const [],
    this.customWeight = false,
    this.customMinGrams = 50,
  });
  bool get isWeight => weightOptions.isNotEmpty || customWeight;
  static const int maxGrams = 20000;
  bool allowsGrams(int g) =>
      weightOptions.contains(g) || (customWeight && g >= customMinGrams && g <= maxGrams && g % 10 == 0);
  /// Price of one pack of [grams] (whole taka, same rounding as the server).
  double packPrice(int grams) => isWeight ? (price * grams / 1000).roundToDouble() : price;
  String get name => loc(nameBn, nameEn);
  String get desc => loc(descBn, descEn);
  String get image => images.isNotEmpty ? images.first : '';
  bool get hasDiscount => oldPrice > price && price > 0;
  int get discountPercent =>
      hasDiscount ? (((oldPrice - price) / oldPrice) * 100).round() : 0;

  factory Product.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? {};
    return Product(
      id: d.id,
      shopId: m['shopId'] ?? '',
      categoryId: m['categoryId'] ?? '',
      nameBn: m['nameBn'] ?? '',
      nameEn: m['nameEn'] ?? '',
      descBn: m['descBn'] ?? '',
      descEn: m['descEn'] ?? '',
      unit: m['unit'] ?? '',
      price: toDouble(m['price']),
      oldPrice: toDouble(m['oldPrice']),
      images: _strList(m['images']),
      available: m['available'] ?? true,
      featured: m['featured'] ?? false,
      popular: m['popular'] ?? false,
      weightOptions: ((m['weightOptions'] is List) ? (m['weightOptions'] as List) : const [])
          .map((e) => toInt(e, 0))
          .where((g) => g >= 10 && g <= 50000)
          .toList(),
      customWeight: m['customWeight'] == true,
      customMinGrams: toInt(m['customMinGrams'], 50).clamp(10, 20000).toInt(),
    );
  }
}

String gramsLabel(int g) {
  if (g <= 0) return '';
  if (g >= 1000) {
    final kg = g / 1000;
    final s = kg == kg.roundToDouble() ? kg.round().toString() : kg.toString();
    return '${digits(s)} ${loc('কেজি', 'kg')}';
  }
  return '${digits('$g')} ${loc('গ্রাম', 'g')}';
}

class Zone {
  final String id;
  final String nameBn, nameEn;
  final String? parentId;
  final String type; // area | village | building
  final double? deliveryCharge; // null = inherit from parent zone
  final double? minOrder;
  final double? freeAbove;
  final int order;
  Zone({
    required this.id,
    required this.nameBn,
    required this.nameEn,
    required this.parentId,
    required this.type,
    required this.deliveryCharge,
    required this.minOrder,
    required this.freeAbove,
    required this.order,
  });
  String get name => loc(nameBn, nameEn);
  factory Zone.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? {};
    final p = m['parentId'];
    return Zone(
      id: d.id,
      nameBn: m['nameBn'] ?? '',
      nameEn: m['nameEn'] ?? '',
      parentId: (p is String && p.isNotEmpty) ? p : null,
      type: m['type'] ?? 'area',
      deliveryCharge: m['deliveryCharge'] == null ? null : toDouble(m['deliveryCharge']),
      minOrder: m['minOrder'] == null ? null : toDouble(m['minOrder']),
      freeAbove: m['freeAbove'] == null ? null : toDouble(m['freeAbove']),
      order: toInt(m['order']),
    );
  }
}

class BannerItem {
  final String id, imageUrl, linkType, linkId;
  final int order;
  BannerItem({
    required this.id,
    required this.imageUrl,
    required this.linkType,
    required this.linkId,
    required this.order,
  });
  factory BannerItem.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? {};
    return BannerItem(
      id: d.id,
      imageUrl: m['imageUrl'] ?? '',
      linkType: m['linkType'] ?? 'none', // none | shop | product | category
      linkId: m['linkId'] ?? '',
      order: toInt(m['order']),
    );
  }
}

class AppSettings {
  final double minOrder, defaultDeliveryCharge;
  final double? freeDeliveryAbove;
  final bool serviceOpen, maintenance, codEnabled, hideShopNames, showHomeShops;
  final String closedMessage, supportPhone, whatsapp, updateUrl, apkUrl, appLogoUrl, appOfferText;
  final int minVersionCode, latestVersionCode, updateGraceDays;
  final int latestReleasedAt; // epoch ms the latest build was announced
  const AppSettings({
    this.minOrder = 0,
    this.defaultDeliveryCharge = 40,
    this.freeDeliveryAbove,
    this.serviceOpen = true,
    this.maintenance = false,
    this.codEnabled = true,
    this.hideShopNames = false,
    this.showHomeShops = true,
    this.closedMessage = '',
    this.supportPhone = '',
    this.whatsapp = '',
    this.updateUrl = '',
    this.apkUrl = '',
    this.appLogoUrl = '',
    this.appOfferText = '',
    this.minVersionCode = 0,
    this.latestVersionCode = 0,
    this.updateGraceDays = 5,
    this.latestReleasedAt = 0,
  });
  factory AppSettings.fromMap(Map<String, dynamic>? m) {
    if (m == null) return const AppSettings();
    return AppSettings(
      minOrder: toDouble(m['minOrder']),
      defaultDeliveryCharge: toDouble(m['defaultDeliveryCharge'], 40),
      freeDeliveryAbove:
          m['freeDeliveryAbove'] == null ? null : toDouble(m['freeDeliveryAbove']),
      serviceOpen: m['serviceOpen'] ?? true,
      maintenance: m['maintenance'] ?? false,
      codEnabled: m['codEnabled'] ?? true,
      hideShopNames: m['hideShopNames'] == true,
      showHomeShops: m['showHomeShops'] != false,
      closedMessage: m['closedMessage'] ?? '',
      supportPhone: m['supportPhone'] ?? '',
      whatsapp: m['whatsapp'] ?? '',
      updateUrl: (m['updateUrl'] ?? '').toString(),
      apkUrl: (m['apkUrl'] ?? '').toString(),
      appLogoUrl: (m['appLogoUrl'] ?? '').toString(),
      appOfferText: (m['appOfferText'] ?? '').toString(),
      minVersionCode: toInt(m['minVersionCode']),
      latestVersionCode: toInt(m['latestVersionCode']),
      updateGraceDays: m['updateGraceDays'] == null ? 5 : toInt(m['updateGraceDays']),
      latestReleasedAt: toInt(m['latestReleasedAt']),
    );
  }
}

class CartItem {
  final String productId, shopId, shopName, name, image, unit;
  final double price;
  final int grams; // 0 = normal item; otherwise pack size in grams
  int qty;
  CartItem({
    required this.productId,
    required this.shopId,
    required this.shopName,
    required this.name,
    required this.image,
    required this.unit,
    required this.price,
    this.grams = 0,
    this.qty = 1,
  });
  String get key => '$productId#$grams';
  double get lineTotal => price * qty;
  Map<String, dynamic> toJson() => {
        'productId': productId,
        'shopId': shopId,
        'shopName': shopName,
        'name': name,
        'image': image,
        'unit': unit,
        'price': price,
        'grams': grams,
        'qty': qty,
      };
  factory CartItem.fromJson(Map<String, dynamic> m) => CartItem(
        productId: m['productId'] ?? '',
        shopId: m['shopId'] ?? '',
        shopName: m['shopName'] ?? '',
        name: m['name'] ?? '',
        image: m['image'] ?? '',
        unit: m['unit'] ?? '',
        price: toDouble(m['price']),
        grams: toInt(m['grams'], 0),
        qty: toInt(m['qty'], 1),
      );
}

class AddressModel {
  final String id, label, zoneId, zoneText, line, phone;
  final double? lat, lng;
  final bool isDefault;
  AddressModel({
    required this.id,
    required this.label,
    required this.zoneId,
    required this.zoneText,
    required this.line,
    required this.phone,
    required this.lat,
    required this.lng,
    required this.isDefault,
  });
  String get full => [zoneText, line].where((e) => e.trim().isNotEmpty).join(', ');
  Map<String, dynamic> toMap() => {
        'label': label,
        'zoneId': zoneId,
        'zoneText': zoneText,
        'line': line,
        'phone': phone,
        'lat': lat,
        'lng': lng,
        'isDefault': isDefault,
      };
  factory AddressModel.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? {};
    return AddressModel(
      id: d.id,
      label: m['label'] ?? 'Home address',
      zoneId: m['zoneId'] ?? '',
      zoneText: m['zoneText'] ?? '',
      line: m['line'] ?? '',
      phone: m['phone'] ?? '',
      lat: m['lat'] == null ? null : toDouble(m['lat']),
      lng: m['lng'] == null ? null : toDouble(m['lng']),
      isDefault: m['isDefault'] ?? false,
    );
  }
}

class OrderModel {
  final String id, orderNo, status, couponCode, note, deliveryPin;
  final bool reviewed;
  final List<CartItem> items;
  final double subtotal, discount, deliveryCharge, total;
  final Map<String, dynamic> address;
  final Map<String, dynamic>? rider;
  final List<Map<String, dynamic>> history;
  final List<Map<String, dynamic>> pickups;
  final DateTime? createdAt;
  OrderModel({
    required this.id,
    required this.orderNo,
    required this.status,
    required this.couponCode,
    required this.note,
    required this.deliveryPin,
    this.reviewed = false,
    required this.items,
    required this.subtotal,
    required this.discount,
    required this.deliveryCharge,
    required this.total,
    required this.address,
    required this.rider,
    required this.history,
    required this.pickups,
    required this.createdAt,
  });

  static const flow = [
    'placed',
    'confirmed',
    'preparing',
    'picked_up',
    'out_for_delivery',
    'delivered',
  ];

  bool get isCancelled => status == 'cancelled';
  bool get isDone => status == 'delivered' || status == 'cancelled';
  /// Customers can cancel until the rider has picked the order up.
  bool get canCancel => status == 'placed' || status == 'confirmed' || status == 'preparing';
  bool get isActive => !isDone;

  factory OrderModel.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? {};
    List<Map<String, dynamic>> maps(dynamic v) => v is List
        ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
        : <Map<String, dynamic>>[];
    return OrderModel(
      id: d.id,
      orderNo: m['orderNo']?.toString() ?? d.id,
      status: m['status'] ?? 'placed',
      couponCode: m['couponCode'] ?? '',
      note: m['note'] ?? '',
      deliveryPin: (m['deliveryPin'] ?? '').toString(),
      reviewed: m['reviewed'] == true,
      items: maps(m['items']).map(CartItem.fromJson).toList(),
      subtotal: toDouble(m['subtotal']),
      discount: toDouble(m['discount']),
      deliveryCharge: toDouble(m['deliveryCharge']),
      total: toDouble(m['total']),
      address: m['address'] is Map ? Map<String, dynamic>.from(m['address']) : {},
      rider: m['rider'] is Map ? Map<String, dynamic>.from(m['rider']) : null,
      history: maps(m['statusHistory']),
      pickups: maps(m['pickups']),
      createdAt: toDate(m['createdAt']),
    );
  }
}

class NotificationItem {
  final String id, title, body, type, orderId, imageUrl;
  final bool read;
  final DateTime? createdAt;
  NotificationItem({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    required this.orderId,
    this.imageUrl = '',
    required this.read,
    required this.createdAt,
  });
  factory NotificationItem.fromDoc(DocumentSnapshot<Map<String, dynamic>> d) {
    final m = d.data() ?? {};
    return NotificationItem(
      id: d.id,
      title: m['title'] ?? '',
      body: m['body'] ?? '',
      type: m['type'] ?? '',
      orderId: m['orderId'] ?? '',
      imageUrl: (m['imageUrl'] ?? '').toString(),
      read: m['read'] ?? false,
      createdAt: toDate(m['createdAt']),
    );
  }
}


class AboutContent {
  final String ownerName, ownerRole, photoUrl, taglineBn, taglineEn, bodyBn, bodyEn, phone, email, website, facebook;
  const AboutContent({
    this.ownerName = 'Md Shamim',
    this.ownerRole = 'Techfix',
    this.photoUrl = '',
    this.taglineBn = '',
    this.taglineEn = '',
    this.bodyBn = '',
    this.bodyEn = '',
    this.phone = '',
    this.email = '',
    this.website = '',
    this.facebook = '',
  });
  factory AboutContent.fromMap(Map<String, dynamic>? m) {
    if (m == null) return const AboutContent();
    String g(String k, [String d = '']) => (m[k] ?? d).toString();
    return AboutContent(
      ownerName: g('ownerName', 'Md Shamim'),
      ownerRole: g('ownerRole', 'Techfix'),
      photoUrl: g('photoUrl'),
      taglineBn: g('taglineBn'),
      taglineEn: g('taglineEn'),
      bodyBn: g('bodyBn'),
      bodyEn: g('bodyEn'),
      phone: g('phone'),
      email: g('email'),
      website: g('website'),
      facebook: g('facebook'),
    );
  }
}
