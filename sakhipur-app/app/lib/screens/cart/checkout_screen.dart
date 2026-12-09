import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/delivery.dart';
import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../models/models.dart';
import '../../providers.dart';
import '../../services/api.dart';
import '../../widgets/common.dart';
import '../orders/order_screens.dart';
import '../profile/address_screens.dart';
import 'cart_screen.dart';

class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key});
  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  final _note = TextEditingController();
  bool _busy = false;

  Future<void> _pickAddress() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AddressListScreen(pick: true)));
  }

  Future<void> _place(AddressModel addr, String zoneLabel) async {
    final cart = ref.read(cartProvider);
    final coupon = ref.read(couponProvider);
    setState(() => _busy = true);
    try {
      final r = await Api.placeOrder({
        'items': [for (final c in cart) {'productId': c.productId, 'qty': c.qty, 'grams': c.grams}],
        'address': {
          'label': addr.label,
          'zoneId': addr.zoneId,
          'zoneText': addr.zoneText.isNotEmpty ? addr.zoneText : zoneLabel,
          'line': addr.line,
          'phone': addr.phone,
          'lat': addr.lat,
          'lng': addr.lng,
        },
        'couponCode': coupon?.code ?? '',
        'note': _note.text.trim(),
        'paymentMethod': 'cod',
      });
      ref.read(cartProvider.notifier).clear();
      ref.read(couponProvider.notifier).state = null;
      if (!mounted) return;
      final orderId = (r['orderId'] ?? '').toString();
      final orderNo = (r['orderNo'] ?? '').toString();
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => OrderSuccessScreen(orderId: orderId, orderNo: orderNo)),
        (route) => route.isFirst,
      );
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartProvider);
    final subtotal = ref.watch(cartSubtotalProvider);
    final settings = ref.watch(settingsProvider).valueOrNull ?? const AppSettings();
    final zones = ref.watch(zonesProvider).valueOrNull ?? [];
    final addr = effectiveAddress(ref);
    final coupon = ref.watch(couponProvider);

    final q = quoteDelivery(zoneId: addr?.zoneId ?? '', zones: zones, settings: settings, subtotal: subtotal);
    final discount = (coupon?.discount ?? 0).clamp(0, subtotal).toDouble();
    final total = subtotal - discount + q.charge;
    final blockedByService = !settings.serviceOpen;

    return Scaffold(
      appBar: AppBar(title: Text(t('Checkout'))),
      body: Column(children: [
        Expanded(
          child: ListView(padding: const EdgeInsets.all(16), children: [
            Text(t('Delivery Address'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 8),
            CardBox(
              onTap: _pickAddress,
              child: addr == null
                  ? Row(children: [
                      const Icon(Icons.add_location_alt_outlined, color: AppColors.green),
                      const SizedBox(width: 10),
                      Expanded(child: Text(t('Select delivery address'), style: const TextStyle(fontWeight: FontWeight.w700))),
                      const Icon(Icons.chevron_right),
                    ])
                  : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Icon(Icons.location_on, color: AppColors.green),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(t(addr.label), style: const TextStyle(fontWeight: FontWeight.w800)),
                          Text(addr.full, style: const TextStyle(color: AppColors.muted)),
                          Text(digits(addr.phone), style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                        ]),
                      ),
                      Text(t('Change'), style: const TextStyle(color: AppColors.green, fontWeight: FontWeight.w700)),
                    ]),
            ),
            const SizedBox(height: 18),
            Text(t('Order Summary'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 8),
            CardBox(
              child: Column(children: [
                for (final c in cart)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(children: [
                      Expanded(child: Text('${c.name}  × ${num2(c.qty)}')),
                      Text(money(c.lineTotal), style: const TextStyle(fontWeight: FontWeight.w700)),
                    ]),
                  ),
                const Divider(height: 20),
                _row(t('Subtotal'), money(subtotal)),
                if (discount > 0) _row(t('Discount'), '-${money(discount)}', color: AppColors.green),
                _row(t('Delivery Charge'), q.freeApplied ? t('Free') : money(q.charge)),
                const Divider(height: 20),
                _row(t('Total'), money(total), bold: true),
              ]),
            ),
            const SizedBox(height: 18),
            Text(t('Payment Method'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 8),
            CardBox(
              child: Row(children: [
                const Icon(Icons.payments_outlined, color: AppColors.green),
                const SizedBox(width: 10),
                Expanded(child: Text(t('Cash on Delivery'), style: const TextStyle(fontWeight: FontWeight.w700))),
                const Icon(Icons.radio_button_checked, color: AppColors.green),
              ]),
            ),
            const SizedBox(height: 14),
            Field(controller: _note, label: t('Note for rider / shop (optional)'), icon: Icons.notes, maxLines: 2),
            const SizedBox(height: 100),
          ]),
        ),
        SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: const BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 10)]),
            child: ElevatedButton(
              onPressed: (_busy || blockedByService || cart.isEmpty)
                  ? null
                  : () {
                      if (addr == null) {
                        toast(context, t('Please select a delivery address'), error: true);
                        return;
                      }
                      _place(addr, zonePath(addr.zoneId, zones));
                    },
              child: _busy
                  ? const SizedBox(height: 22, width: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                  : Text('${t('Place Order')} • ${money(total)}'),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _row(String l, String v, {bool bold = false, Color? color}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(child: Text(l, style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w500, fontSize: bold ? 17 : 15))),
          Text(v, style: TextStyle(fontWeight: bold ? FontWeight.w900 : FontWeight.w700, fontSize: bold ? 18 : 15, color: color)),
        ]),
      );
}
