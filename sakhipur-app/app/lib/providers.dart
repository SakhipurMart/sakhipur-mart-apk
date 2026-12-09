import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models/models.dart';

final _db = FirebaseFirestore.instance;

final authStateProvider = StreamProvider<User?>((ref) => FirebaseAuth.instance.authStateChanges());

final settingsProvider = StreamProvider<AppSettings>((ref) => _db
    .collection('settings')
    .doc('app')
    .snapshots()
    .map((d) => AppSettings.fromMap(d.data())));

final aboutProvider = StreamProvider<AboutContent>((ref) => _db
    .collection('content')
    .doc('about')
    .snapshots()
    .map((d) => AboutContent.fromMap(d.data())));

final categoriesProvider = StreamProvider<List<Category>>((ref) => _db
    .collection('categories')
    .where('enabled', isEqualTo: true)
    .snapshots()
    .map((s) => s.docs.map(Category.fromDoc).toList()..sort((a, b) => a.order.compareTo(b.order))));

final shopsProvider = StreamProvider<List<Shop>>((ref) => _db
    .collection('shops')
    .where('enabled', isEqualTo: true)
    .snapshots()
    .map((s) => s.docs.map(Shop.fromDoc).toList()));

final productsProvider = StreamProvider<List<Product>>((ref) => _db
    .collection('products')
    .where('enabled', isEqualTo: true)
    .snapshots()
    .map((s) => s.docs.map(Product.fromDoc).toList()));

final zonesProvider = StreamProvider<List<Zone>>((ref) => _db
    .collection('zones')
    .where('enabled', isEqualTo: true)
    .snapshots()
    .map((s) => s.docs.map(Zone.fromDoc).toList()..sort((a, b) => a.order.compareTo(b.order))));

final bannersProvider = StreamProvider<List<BannerItem>>((ref) => _db
    .collection('banners')
    .where('enabled', isEqualTo: true)
    .snapshots()
    .map((s) => s.docs.map(BannerItem.fromDoc).toList()..sort((a, b) => a.order.compareTo(b.order))));

final addressesProvider = StreamProvider<List<AddressModel>>((ref) {
  final u = ref.watch(authStateProvider).valueOrNull;
  if (u == null) return Stream.value(<AddressModel>[]);
  return _db
      .collection('users')
      .doc(u.uid)
      .collection('addresses')
      .snapshots()
      .map((s) => s.docs.map(AddressModel.fromDoc).toList()
        ..sort((a, b) => (b.isDefault ? 1 : 0).compareTo(a.isDefault ? 1 : 0)));
});

final ordersProvider = StreamProvider<List<OrderModel>>((ref) {
  final u = ref.watch(authStateProvider).valueOrNull;
  if (u == null) return Stream.value(<OrderModel>[]);
  return _db
      .collection('orders')
      .where('userId', isEqualTo: u.uid)
      .snapshots()
      .map((s) {
        // Sorted on the device, so no Firestore composite index is needed.
        final l = s.docs.map(OrderModel.fromDoc).toList();
        l.sort((a, b) => (b.createdAt ?? DateTime(2000)).compareTo(a.createdAt ?? DateTime(2000)));
        return l.take(50).toList();
      });
});

final orderProvider = StreamProvider.family<OrderModel?, String>((ref, id) => _db
    .collection('orders')
    .doc(id)
    .snapshots()
    .map((d) => d.exists ? OrderModel.fromDoc(d) : null));

/// Rider live location, published by the (future) rider app at orders/{id}/live/rider.
final riderLocationProvider = StreamProvider.family<GeoPoint?, String>((ref, id) => _db
    .collection('orders')
    .doc(id)
    .collection('live')
    .doc('rider')
    .snapshots()
    .map((d) => d.data()?['location'] as GeoPoint?));

final notificationsProvider = StreamProvider<List<NotificationItem>>((ref) {
  final u = ref.watch(authStateProvider).valueOrNull;
  if (u == null) return Stream.value(<NotificationItem>[]);
  return _db
      .collection('users')
      .doc(u.uid)
      .collection('notifications')
      .orderBy('createdAt', descending: true)
      .limit(50)
      .snapshots()
      .map((s) => s.docs.map(NotificationItem.fromDoc).toList());
});

final userDocProvider = StreamProvider<Map<String, dynamic>?>((ref) {
  final u = ref.watch(authStateProvider).valueOrNull;
  if (u == null) return Stream.value(null);
  return _db.collection('users').doc(u.uid).snapshots().map((d) => d.data());
});

// ---------------------------------------------------------------------------
// Cart (kept on the device; the server re-prices it when the order is placed)
// ---------------------------------------------------------------------------
class CartNotifier extends StateNotifier<List<CartItem>> {
  CartNotifier() : super([]) {
    _load();
  }

  Future<void> _load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString('cart');
      if (raw != null) {
        final list = jsonDecode(raw) as List;
        state = list.map((e) => CartItem.fromJson(Map<String, dynamic>.from(e))).toList();
      }
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString('cart', jsonEncode(state.map((e) => e.toJson()).toList()));
    } catch (_) {}
  }

  void add(Product p, String shopName, {int qty = 1, int grams = 0}) {
    if (p.isWeight && !p.allowsGrams(grams)) grams = p.weightOptions.isNotEmpty ? p.weightOptions.first : p.customMinGrams;
    if (!p.isWeight) grams = 0;
    final i = state.indexWhere((e) => e.productId == p.id && e.grams == grams);
    if (i >= 0) {
      final nq = state[i].qty + qty;
      state[i].qty = nq > 99 ? 99 : nq;
      state = [...state];
    } else {
      state = [
        ...state,
        CartItem(
          productId: p.id,
          shopId: p.shopId,
          shopName: shopName,
          name: p.name,
          image: p.image,
          unit: p.isWeight ? gramsLabel(grams) : p.unit,
          price: p.packPrice(grams),
          grams: grams,
          qty: qty,
        ),
      ];
    }
    _save();
  }

  void setQty(String key, int qty) {
    if (qty <= 0) {
      remove(key);
      return;
    }
    final i = state.indexWhere((e) => e.key == key);
    if (i < 0) return;
    state[i].qty = qty > 99 ? 99 : qty;
    state = [...state];
    _save();
  }

  void remove(String key) {
    state = state.where((e) => e.key != key).toList();
    _save();
  }

  void clear() {
    state = [];
    _save();
  }

  /// Refresh prices/availability from the live catalogue (admin may have changed them).
  void syncWith(List<Product> catalogue) {
    if (state.isEmpty || catalogue.isEmpty) return;
    final byId = {for (final p in catalogue) p.id: p};
    var changed = false;
    final next = <CartItem>[];
    for (final c in state) {
      final p = byId[c.productId];
      if (p == null || !p.available || (p.isWeight && !p.allowsGrams(c.grams)) || (!p.isWeight && c.grams != 0)) {
        changed = true;
        continue;
      }
      final newPrice = p.packPrice(c.grams);
      if (newPrice != c.price) {
        changed = true;
        next.add(CartItem(
          productId: c.productId,
          shopId: c.shopId,
          shopName: c.shopName,
          name: p.name,
          image: p.image,
          unit: p.isWeight ? gramsLabel(c.grams) : p.unit,
          price: newPrice,
          grams: c.grams,
          qty: c.qty,
        ));
      } else {
        next.add(c);
      }
    }
    if (changed) {
      state = next;
      _save();
    }
  }
}

final cartProvider = StateNotifierProvider<CartNotifier, List<CartItem>>((ref) => CartNotifier());

final cartCountProvider =
    Provider<int>((ref) => ref.watch(cartProvider).fold(0, (s, e) => s + e.qty));

final cartSubtotalProvider =
    Provider<double>((ref) => ref.watch(cartProvider).fold(0.0, (s, e) => s + e.lineTotal));

/// Address chosen at checkout / for the delivery-area chip on Home.
final selectedAddressIdProvider = StateProvider<String?>((ref) => null);

/// Applied coupon at checkout (preview only; server re-validates).
class AppliedCoupon {
  final String code;
  final double discount;
  AppliedCoupon(this.code, this.discount);
}

final couponProvider = StateProvider<AppliedCoupon?>((ref) => null);


/// Favourite products, kept on the device.
class FavoritesNotifier extends StateNotifier<Set<String>> {
  FavoritesNotifier() : super(<String>{}) {
    _load();
  }
  Future<void> _load() async {
    try {
      final p = await SharedPreferences.getInstance();
      state = (p.getStringList('favs') ?? <String>[]).toSet();
    } catch (_) {}
  }

  Future<void> toggle(String id) async {
    final n = {...state};
    n.contains(id) ? n.remove(id) : n.add(id);
    state = n;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList('favs', n.toList());
    } catch (_) {}
  }
}

final favoritesProvider = StateNotifierProvider<FavoritesNotifier, Set<String>>((ref) => FavoritesNotifier());
