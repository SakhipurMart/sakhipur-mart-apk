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
import 'checkout_screen.dart';

/// The address used for the delivery-charge preview.
AddressModel? effectiveAddress(WidgetRef ref) {
  final addrs = ref.watch(addressesProvider).valueOrNull ?? [];
  if (addrs.isEmpty) return null;
  final sel = ref.watch(selectedAddressIdProvider);
  return addrs.firstWhere((a) => a.id == sel, orElse: () => addrs.first);
}

class CartScreen extends ConsumerStatefulWidget {
  const CartScreen({super.key});
  @override
  ConsumerState<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends ConsumerState<CartScreen> {
  final _code = TextEditingController();
  bool _applying = false;

  Future<void> _applyCoupon() async {
    final code = _code.text.trim();
    if (code.isEmpty) return;
    final items = ref.read(cartProvider).map((e) => {'productId': e.productId, 'qty': e.qty, 'grams': e.grams}).toList();
    setState(() => _applying = true);
    try {
      final r = await Api.validateCoupon(code, items);
      ref.read(couponProvider.notifier).state =
          AppliedCoupon((r['code'] ?? code).toString().toUpperCase(), toDouble(r['discount']));
      if (mounted) toast(context, t('Coupon applied'));
    } on ApiException catch (e) {
      ref.read(couponProvider.notifier).state = null;
      if (mounted) toast(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _applying = false);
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
    final belowMin = subtotal < q.minOrder;

    return Scaffold(
      appBar: AppBar(
        title: Text(t('My Cart')),
        actions: [
          if (cart.isNotEmpty)
            TextButton(
              onPressed: () {
                ref.read(cartProvider.notifier).clear();
                ref.read(couponProvider.notifier).state = null;
              },
              child: Text(t('Clear'), style: const TextStyle(color: AppColors.red)),
            ),
        ],
      ),
      body: cart.isEmpty
          ? EmptyState(
              icon: Icons.shopping_cart_outlined,
              message: t('Your cart is empty'),
              actionLabel: t('Start shopping'),
              onAction: () => Navigator.of(context).popUntil((r) => r.isFirst),
            )
          : Column(children: [
              Expanded(
                child: ListView(padding: const EdgeInsets.all(16), children: [
                  for (final it in cart) ...[
                    CardBox(
                      child: Row(children: [
                        NetImage(it.image, width: 64, height: 64, fallbackIcon: Icons.fastfood_outlined),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(it.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                            if (it.grams > 0)
                              Text(gramsLabel(it.grams), style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                            if (it.shopName.isNotEmpty && !(ref.watch(settingsProvider).valueOrNull?.hideShopNames ?? false))
                              Text(it.shopName, style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                            const SizedBox(height: 6),
                            Text(money(it.price), style: const TextStyle(color: AppColors.green, fontWeight: FontWeight.w800)),
                          ]),
                        ),
                        Column(children: [
                          QtyStepper(
                              qty: it.qty, onChanged: (v) => ref.read(cartProvider.notifier).setQty(it.key, v)),
                          const SizedBox(height: 6),
                          InkWell(
                            onTap: () => ref.read(cartProvider.notifier).remove(it.key),
                            child: const Icon(Icons.delete_outline, color: AppColors.red, size: 22),
                          ),
                        ]),
                      ]),
                    ),
                    const SizedBox(height: 10),
                  ],
                  const SizedBox(height: 6),
                  CardBox(
                    child: coupon == null
                        ? Row(children: [
                            const Icon(Icons.local_offer_outlined, color: AppColors.green),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextField(
                                controller: _code,
                                textCapitalization: TextCapitalization.characters,
                                decoration: InputDecoration(
                                    hintText: t('Enter coupon code'), isDense: true, border: InputBorder.none, filled: false,
                                    enabledBorder: InputBorder.none, focusedBorder: InputBorder.none),
                              ),
                            ),
                            TextButton(onPressed: _applying ? null : _applyCoupon, child: Text(t('Apply'))),
                          ])
                        : Row(children: [
                            const Icon(Icons.check_circle, color: AppColors.green),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text('${coupon.code}  (-${money(coupon.discount)})',
                                  style: const TextStyle(fontWeight: FontWeight.w800)),
                            ),
                            TextButton(
                              onPressed: () => ref.read(couponProvider.notifier).state = null,
                              child: Text(t('Remove'), style: const TextStyle(color: AppColors.red)),
                            ),
                          ]),
                  ),
                  if (q.freeAbove != null && q.freeAbove! > 0) ...[
                    const SizedBox(height: 12),
                    CardBox(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Icon(q.freeApplied ? Icons.celebration_outlined : Icons.local_shipping_outlined, color: AppColors.green, size: 20),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              q.freeApplied
                                  ? t('You got FREE delivery!')
                                  : '${t('Add more to get FREE delivery')}: ${money(q.freeAbove! - subtotal)}',
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                        ]),
                        const SizedBox(height: 8),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: LinearProgressIndicator(
                            value: (subtotal / q.freeAbove!).clamp(0.0, 1.0),
                            minHeight: 8,
                            color: AppColors.green,
                            backgroundColor: const Color(0xFFE3EDE4),
                          ),
                        ),
                      ]),
                    ),
                  ],
                  const SizedBox(height: 14),
                  CardBox(
                    child: Column(children: [
                      _row(t('Subtotal'), money(subtotal)),
                      if (discount > 0) _row(t('Discount'), '-${money(discount)}', color: AppColors.green),
                      _row(t('Delivery Charge'), q.freeApplied ? t('Free') : money(q.charge)),
                      const Divider(height: 20),
                      _row(t('Total'), money(total), bold: true),
                    ]),
                  ),
                  if (belowMin) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: const Color(0xFFFFF3E0), borderRadius: BorderRadius.circular(12)),
                      child: Row(children: [
                        const Icon(Icons.info_outline, color: AppColors.orange),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${t('Minimum order amount is')} ${money(q.minOrder)}. ${t('Add more items worth')} ${money(q.minOrder - subtotal)}',
                            style: const TextStyle(color: Color(0xFF8A4B00)),
                          ),
                        ),
                      ]),
                    ),
                  ],
                  const SizedBox(height: 100),
                ]),
              ),
              SafeArea(
                top: false,
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: const BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 10)]),
                  child: ElevatedButton(
                    onPressed: belowMin
                        ? null
                        : () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CheckoutScreen())),
                    child: Text('${t('Proceed to Checkout')} • ${money(total)}'),
                  ),
                ),
              ),
            ]),
    );
  }

  Widget _row(String l, String v, {bool bold = false, Color? color}) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(child: Text(l, style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w500, fontSize: bold ? 17 : 15))),
          Text(v, style: TextStyle(fontWeight: bold ? FontWeight.w900 : FontWeight.w700, fontSize: bold ? 18 : 15, color: color)),
        ]),
      );
}
