import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../widgets/osm_map.dart';

import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../models/models.dart';
import '../../providers.dart';
import '../../services/api.dart';
import '../../widgets/common.dart';

String statusLabel(String s) {
  switch (s) {
    case 'placed':
      return t('Order Placed');
    case 'confirmed':
      return t('Confirmed');
    case 'preparing':
      return t('Preparing');
    case 'picked_up':
      return t('Picked up');
    case 'out_for_delivery':
      return t('Out for Delivery');
    case 'delivered':
      return t('Delivered');
    case 'cancelled':
      return t('Cancelled');
  }
  return s;
}

Color statusColor(String s) {
  if (s == 'delivered') return AppColors.green;
  if (s == 'cancelled') return AppColors.red;
  if (s == 'out_for_delivery' || s == 'picked_up') return const Color(0xFF1E88E5);
  return AppColors.orange;
}

// ---------------------------------------------------------------------------
class OrdersScreen extends ConsumerStatefulWidget {
  const OrdersScreen({super.key});
  @override
  ConsumerState<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends ConsumerState<OrdersScreen> {
  int _tab = 0;

  bool _inTab(OrderModel o) {
    switch (_tab) {
      case 1:
        return o.status == 'placed' || o.status == 'confirmed';
      case 2:
        return o.status == 'preparing' || o.status == 'picked_up' || o.status == 'out_for_delivery';
      case 3:
        return o.status == 'delivered';
      case 4:
        return o.status == 'cancelled';
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final orders = ref.watch(ordersProvider);
    final tabs = [t('All'), t('Pending'), t('Preparing'), t('Delivered'), t('Cancelled')];
    return Scaffold(
      appBar: AppBar(title: Text(t('My Orders'))),
      body: Column(children: [
        SizedBox(
          height: 52,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            scrollDirection: Axis.horizontal,
            itemCount: tabs.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (_, i) => ChoiceChip(
              label: Text(tabs[i]),
              selected: _tab == i,
              selectedColor: AppColors.green,
              labelStyle: TextStyle(color: _tab == i ? Colors.white : AppColors.text, fontWeight: FontWeight.w700),
              onSelected: (_) => setState(() => _tab = i),
            ),
          ),
        ),
        Expanded(
          child: orders.when(
            loading: () => const Loading(),
            error: (e, _) => ErrorState(error: e, onRetry: () => ref.invalidate(ordersProvider)),
            data: (all) {
              final list = all.where(_inTab).toList();
              if (list.isEmpty) return EmptyState(icon: Icons.receipt_long_outlined, message: t('No orders yet'));
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                itemCount: list.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, i) => _OrderTile(o: list[i]),
              );
            },
          ),
        ),
      ]),
    );
  }
}

class _OrderTile extends StatelessWidget {
  final OrderModel o;
  const _OrderTile({required this.o});
  @override
  Widget build(BuildContext context) => CardBox(
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => OrderDetailScreen(orderId: o.id))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('#${o.orderNo}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16))),
            Pill(statusLabel(o.status), color: statusColor(o.status)),
          ]),
          if (o.createdAt != null)
            Text(formatDate(o.createdAt!), style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
          const SizedBox(height: 10),
          Row(children: [
            for (final it in o.items.take(4)) ...[
              NetImage(it.image, width: 44, height: 44, radius: 10, fallbackIcon: Icons.fastfood_outlined),
              const SizedBox(width: 6),
            ],
            if (o.items.length > 4) Text('+${num2(o.items.length - 4)}'),
            const Spacer(),
            Text(money(o.total), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: AppColors.green)),
          ]),
        ]),
      );
}

// ---------------------------------------------------------------------------
class OrderSuccessScreen extends StatelessWidget {
  final String orderId, orderNo;
  const OrderSuccessScreen({super.key, required this.orderId, required this.orderNo});
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.check_circle_rounded, size: 100, color: AppColors.green),
              const SizedBox(height: 16),
              Text(t('Order placed successfully!'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
              const SizedBox(height: 8),
              Text('${t('Your order number is')} #$orderNo', style: const TextStyle(color: AppColors.muted, fontSize: 15)),
              const SizedBox(height: 30),
              ElevatedButton(
                onPressed: () => Navigator.of(context).pushReplacement(
                    MaterialPageRoute(builder: (_) => OrderDetailScreen(orderId: orderId))),
                child: Text(t('Track Order')),
              ),
              const SizedBox(height: 10),
              OutlinedButton(onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst), child: Text(t('Home'))),
            ]),
          ),
        ),
      );
}

// ---------------------------------------------------------------------------
class OrderDetailScreen extends ConsumerWidget {
  final String orderId;
  const OrderDetailScreen({super.key, required this.orderId});

  Future<void> _cancel(BuildContext context, WidgetRef ref) async {
    if (!await confirm(context, t('Cancel this order?'))) return;
    try {
      await Api.cancelOrder(orderId);
    } on ApiException catch (e) {
      if (context.mounted) toast(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(orderProvider(orderId));
    return Scaffold(
      appBar: AppBar(title: Text(t('Track Order'))),
      body: async.when(
        loading: () => const Loading(),
        error: (e, _) => ErrorState(error: e, onRetry: () => ref.invalidate(orderProvider(orderId))),
        data: (o) {
          if (o == null) return EmptyState(icon: Icons.receipt_long_outlined, message: t('No orders yet'));
          final showMap = o.status == 'out_for_delivery' || o.status == 'picked_up';
          return ListView(padding: const EdgeInsets.all(16), children: [
            Row(children: [
              Expanded(child: Text('#${o.orderNo}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900))),
              Pill(statusLabel(o.status), color: statusColor(o.status)),
            ]),
            if (o.createdAt != null) Text(formatDate(o.createdAt!), style: const TextStyle(color: AppColors.muted)),
            const SizedBox(height: 16),
            CardBox(child: _Timeline(o: o)),
            if (o.isActive && o.deliveryPin.isNotEmpty) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: const Color(0xFFFFF3E0), borderRadius: BorderRadius.circular(14)),
                child: Row(children: [
                  const Icon(Icons.lock_outline, color: AppColors.orange),
                  const SizedBox(width: 10),
                  Expanded(child: Text(t('Give this PIN to the rider only when you receive your order'), style: const TextStyle(color: Color(0xFF8A4B00)))),
                  Text(digits(o.deliveryPin), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, letterSpacing: 4, color: AppColors.orange)),
                ]),
              ),
            ],
            // Rider name + phone are visible only while the order is on its way (hidden once delivered / cancelled).
            if (o.isActive && o.rider != null && ((o.rider!['name'] ?? '').toString().isNotEmpty || (o.rider!['phone'] ?? '').toString().isNotEmpty)) ...[
              const SizedBox(height: 12),
              CardBox(
                child: Row(children: [
                  const CircleAvatar(backgroundColor: AppColors.greenLight, child: Icon(Icons.two_wheeler, color: AppColors.green)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${t('Rider')}: ${(o.rider!['name'] ?? '').toString().isEmpty ? '—' : o.rider!['name']}', style: const TextStyle(fontWeight: FontWeight.w800)),
                      Text(digits((o.rider!['phone'] ?? '').toString()), style: const TextStyle(color: AppColors.muted)),
                    ]),
                  ),
                  if ((o.rider!['phone'] ?? '').toString().isNotEmpty)
                    IconButton.filled(
                      style: IconButton.styleFrom(backgroundColor: AppColors.green),
                      onPressed: () => callPhone(o.rider!['phone'].toString()),
                      icon: const Icon(Icons.call, color: Colors.white),
                    ),
                ]),
              ),
            ],
            if (showMap || _hasPoints(o)) ...[
              const SizedBox(height: 12),
              _TrackMap(o: o, live: showMap),
            ],
            const SizedBox(height: 12),
            CardBox(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t('Delivery address'), style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text([o.address['zoneText'], o.address['line']].where((e) => (e ?? '').toString().isNotEmpty).join(', '),
                    style: const TextStyle(color: AppColors.muted)),
                if ((o.address['phone'] ?? '').toString().isNotEmpty)
                  Text(digits(o.address['phone'].toString()), style: const TextStyle(color: AppColors.muted)),
              ]),
            ),
            const SizedBox(height: 12),
            CardBox(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t('Items'), style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                for (final it in o.items)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(children: [
                      Expanded(child: Text('${it.name}${it.grams > 0 ? ' (${gramsLabel(it.grams)})' : ''}  × ${num2(it.qty)}')),
                      Text(money(it.lineTotal), style: const TextStyle(fontWeight: FontWeight.w700)),
                    ]),
                  ),
                const Divider(height: 20),
                _line(t('Subtotal'), money(o.subtotal)),
                if (o.discount > 0) _line(t('Discount'), '-${money(o.discount)}', color: AppColors.green),
                _line(t('Delivery Charge'), money(o.deliveryCharge)),
                const Divider(height: 20),
                _line(t('Total'), money(o.total), bold: true),
                const SizedBox(height: 4),
                Text(t('Cash on Delivery'), style: const TextStyle(color: AppColors.muted)),
              ]),
            ),
            const SizedBox(height: 16),
            if (o.canCancel)
              OutlinedButton(
                onPressed: () => _cancel(context, ref),
                style: OutlinedButton.styleFrom(foregroundColor: AppColors.red, side: const BorderSide(color: AppColors.red)),
                child: Text(t('Cancel Order')),
              ),
            if (!o.canCancel && !o.isDone)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(t('Order can’t be cancelled after the rider leaves.'),
                    textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
              ),
            if (o.status == 'delivered' && !o.reviewed) ...[
              ElevatedButton.icon(
                onPressed: () => _rate(context, o),
                icon: const Icon(Icons.star_rounded),
                label: Text(t('Rate this order')),
              ),
            ],
            if (o.isDone) ...[
              const SizedBox(height: 8),
              ElevatedButton.icon(
                onPressed: () => _reorder(context, ref, o),
                icon: const Icon(Icons.replay),
                label: Text(t('Reorder')),
              ),
            ],
          ]);
        },
      ),
    );
  }

  void _rate(BuildContext context, OrderModel o) {
    var stars = 5;
    final ctl = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (c) => StatefulBuilder(
        builder: (c, setS) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(c).viewInsets.bottom + 20),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(t('Rate this order'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  iconSize: 38,
                  onPressed: () => setS(() => stars = i),
                  icon: Icon(i <= stars ? Icons.star_rounded : Icons.star_border_rounded, color: AppColors.orange),
                ),
            ]),
            TextField(
              controller: ctl,
              maxLines: 3,
              maxLength: 300,
              decoration: InputDecoration(hintText: t('Write a comment (optional)')),
            ),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: () async {
                try {
                  await Api.reviewOrder(o.id, stars, ctl.text.trim());
                  if (c.mounted) Navigator.pop(c);
                  if (context.mounted) toast(context, t('Thanks for your feedback!'));
                } on ApiException catch (e) {
                  if (c.mounted) toast(c, e.message, error: true);
                }
              },
              child: Text(t('Submit')),
            ),
          ]),
        ),
      ),
    );
  }

  bool _hasPoints(OrderModel o) =>
      (o.address['lat'] != null && o.address['lng'] != null) || o.pickups.any((p) => p['lat'] != null);

  void _reorder(BuildContext context, WidgetRef ref, OrderModel o) {
    final products = ref.read(productsProvider).valueOrNull ?? [];
    final byId = {for (final p in products) p.id: p};
    final n = ref.read(cartProvider.notifier);
    for (final it in o.items) {
      final p = byId[it.productId];
      if (p != null && p.available) n.add(p, it.shopName, qty: it.qty, grams: it.grams);
    }
    toast(context, t('Added to cart'));
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  Widget _line(String l, String v, {bool bold = false, Color? color}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(child: Text(l, style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w500))),
          Text(v, style: TextStyle(fontWeight: bold ? FontWeight.w900 : FontWeight.w700, color: color, fontSize: bold ? 17 : 14.5)),
        ]),
      );
}

class _Timeline extends StatelessWidget {
  final OrderModel o;
  const _Timeline({required this.o});

  @override
  Widget build(BuildContext context) {
    if (o.isCancelled) {
      return Row(children: [
        const Icon(Icons.cancel, color: AppColors.red),
        const SizedBox(width: 10),
        Text(t('Cancelled'), style: const TextStyle(color: AppColors.red, fontWeight: FontWeight.w800)),
      ]);
    }
    final cur = OrderModel.flow.indexOf(o.status);
    DateTime? timeFor(String s) {
      for (final h in o.history) {
        if (h['status'] == s) return toDate(h['at']);
      }
      return null;
    }

    return Column(children: [
      for (var i = 0; i < OrderModel.flow.length; i++)
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Column(children: [
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: i <= cur ? AppColors.green : Colors.white,
                  border: Border.all(color: i <= cur ? AppColors.green : const Color(0xFFCBD8CD), width: 2),
                ),
                child: i <= cur ? const Icon(Icons.check, size: 14, color: Colors.white) : null,
              ),
              if (i < OrderModel.flow.length - 1)
                Expanded(child: Container(width: 2, color: i < cur ? AppColors.green : const Color(0xFFCBD8CD))),
            ]),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(statusLabel(OrderModel.flow[i]),
                      style: TextStyle(fontWeight: i == cur ? FontWeight.w900 : FontWeight.w600, color: i <= cur ? AppColors.text : AppColors.muted)),
                  if (timeFor(OrderModel.flow[i]) != null)
                    Text(formatDate(timeFor(OrderModel.flow[i])!), style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                ]),
              ),
            ),
          ]),
        ),
    ]);
  }
}

/// Shows shop pickup point(s), the delivery pin and (when moving) the rider's live position.
class _TrackMap extends ConsumerWidget {
  final OrderModel o;
  final bool live;
  const _TrackMap({required this.o, required this.live});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rider = live ? ref.watch(riderLocationProvider(o.id)).valueOrNull : null;
    final markers = <Marker>[];
    final points = <LatLng>[];

    final dl = o.address['lat'], dg = o.address['lng'];
    if (dl != null && dg != null) {
      final p = LatLng(toDouble(dl), toDouble(dg));
      points.add(p);
      markers.add(pin(p, Colors.green));
    }
    for (var i = 0; i < o.pickups.length; i++) {
      final pk = o.pickups[i];
      if (pk['lat'] == null || pk['lng'] == null) continue;
      final p = LatLng(toDouble(pk['lat']), toDouble(pk['lng']));
      points.add(p);
      markers.add(pin(p, Colors.orange));
    }
    if (rider != null) {
      final p = LatLng(rider.latitude, rider.longitude);
      points.add(p);
      markers.add(pin(p, Colors.blue));
    }
    if (points.isEmpty) return const SizedBox();
    final c = rider != null ? LatLng(rider.latitude, rider.longitude) : points.first;
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        height: 220,
        child: Stack(children: [
          FlutterMap(
            key: ValueKey('${markers.length}-${rider?.latitude}-${rider?.longitude}'),
            options: MapOptions(initialCenter: c, initialZoom: 15),
            children: [osmTiles(), MarkerLayer(markers: markers)],
          ),
          osmAttribution(),
        ]),
      ),
    );
  }
}
