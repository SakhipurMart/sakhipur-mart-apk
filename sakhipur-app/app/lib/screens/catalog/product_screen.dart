import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n.dart';
import '../../models/models.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../providers.dart';
import '../../widgets/common.dart';
import '../cart/checkout_screen.dart';
import 'shop_screen.dart';

class ProductScreen extends ConsumerStatefulWidget {
  final String productId;
  const ProductScreen({super.key, required this.productId});
  @override
  ConsumerState<ProductScreen> createState() => _ProductScreenState();
}

class _ProductScreenState extends ConsumerState<ProductScreen> {
  int _qty = 1;
  int _grams = 0;
  int _img = 0;
  bool _custom = false; // customer is typing their own amount
  bool _customKg = false; // custom amount unit: false = grams, true = kg
  final _customCtrl = TextEditingController();

  @override
  void dispose() {
    _customCtrl.dispose();
    super.dispose();
  }

  static String _ascii(String s) =>
      s.replaceAllMapped(RegExp('[০-৯]'), (m) => '০১২৩৪৫৬৭৮৯'.indexOf(m[0]!).toString()).replaceAll(',', '.');

  @override
  Widget build(BuildContext context) {
    final products = ref.watch(productsProvider);
    final shops = ref.watch(shopsProvider).valueOrNull ?? [];

    return Scaffold(
      appBar: AppBar(),
      body: products.when(
        loading: () => const Loading(),
        error: (e, _) => ErrorState(error: e, onRetry: () => ref.invalidate(productsProvider)),
        data: (list) {
          final p = list.where((e) => e.id == widget.productId).firstOrNull;
          if (p == null) return EmptyState(icon: Icons.inventory_2_outlined, message: t('Nothing here yet'));
          final shop = shops.where((s) => s.id == p.shopId).firstOrNull;
          final open = shop?.isOpenNow ?? true;
          final canBuyBase = p.available && open;
          final canBuy = canBuyBase && (!p.isWeight || p.allowsGrams(_grams));
          final imgs = p.images.isEmpty ? [''] : p.images;
          if (p.isWeight) {
            if (p.weightOptions.isEmpty) _custom = true; // custom-only product
            if (_custom) {
              final v = double.tryParse(_ascii(_customCtrl.text.trim())) ?? 0;
              _grams = (v * (_customKg ? 1000 : 1)).round();
            } else if (!p.weightOptions.contains(_grams)) {
              _grams = p.weightOptions.contains(500) ? 500 : p.weightOptions.first;
            }
          }
          final gramsOk = !p.isWeight || p.allowsGrams(_grams);
          final unitPrice = gramsOk ? p.packPrice(p.isWeight ? _grams : 0) : 0.0;

          return Column(children: [
            Expanded(
              child: ListView(children: [
                SizedBox(
                  height: 260,
                  child: PageView.builder(
                    itemCount: imgs.length,
                    onPageChanged: (i) => setState(() => _img = i),
                    itemBuilder: (_, i) =>
                        NetImage(imgs[i], width: double.infinity, height: 260, radius: 0, fallbackIcon: Icons.fastfood_outlined),
                  ),
                ),
                if (imgs.length > 1)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      for (var i = 0; i < imgs.length; i++)
                        Container(
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: i == _img ? 16 : 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: i == _img ? AppColors.green : const Color(0xFFCBD8CD),
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                    ]),
                  ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(p.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                    if (p.unit.isNotEmpty) Text(p.unit, style: const TextStyle(color: AppColors.muted)),
                    const SizedBox(height: 10),
                    Row(children: [
                      PriceText(unitPrice, oldPrice: p.isWeight ? 0 : p.oldPrice, size: 24),
                      const SizedBox(width: 10),
                      if (p.hasDiscount) Pill('${digits('${p.discountPercent}%')} ${t('OFF')}', color: AppColors.orange),
                    ]),
                    if (p.isWeight) ...[
                      Text('${money(p.price)} / ${loc('কেজি', 'kg')}', style: const TextStyle(color: AppColors.muted)),
                      const SizedBox(height: 12),
                      Text(t('Choose amount'), style: const TextStyle(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 8),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final g in p.weightOptions)
                          ChoiceChip(
                            label: Text('${gramsLabel(g)} • ${money(p.packPrice(g))}'),
                            selected: !_custom && _grams == g,
                            selectedColor: AppColors.green.withOpacity(0.18),
                            onSelected: (_) => setState(() {
                              _custom = false;
                              _grams = g;
                            }),
                          ),
                        if (p.customWeight)
                          ChoiceChip(
                            label: Text('✎ ${t('Enter amount')}'),
                            selected: _custom,
                            selectedColor: AppColors.green.withOpacity(0.18),
                            onSelected: (_) => setState(() => _custom = true),
                          ),
                      ]),
                      if (_custom) ...[
                        const SizedBox(height: 10),
                        Row(children: [
                          Expanded(
                            child: TextField(
                              controller: _customCtrl,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              onChanged: (_) => setState(() {}),
                              decoration: InputDecoration(
                                hintText: _customKg ? t('e.g. 1.5') : t('e.g. 700'),
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          SegmentedButton<bool>(
                            showSelectedIcon: false,
                            segments: [
                              ButtonSegment(value: false, label: Text(loc('গ্রাম', 'g'))),
                              ButtonSegment(value: true, label: Text(loc('কেজি', 'kg'))),
                            ],
                            selected: {_customKg},
                            onSelectionChanged: (s) => setState(() => _customKg = s.first),
                          ),
                        ]),
                        const SizedBox(height: 6),
                        Text(
                          gramsOk
                              ? '${gramsLabel(_grams)} = ${money(unitPrice)}'
                              : '${t('Minimum')} ${gramsLabel(p.customMinGrams)}, ${t('maximum')} ${gramsLabel(Product.maxGrams)}, ${t('in steps of 10 g')}',
                          style: TextStyle(color: gramsOk ? AppColors.green : AppColors.red, fontWeight: FontWeight.w700, fontSize: 13),
                        ),
                      ],
                    ],
                    const SizedBox(height: 14),
                    if (!p.available) Text(t('Out of stock'), style: const TextStyle(color: AppColors.red, fontWeight: FontWeight.w800)),
                    if (p.available && !open)
                      Text(t('This shop is closed now'), style: const TextStyle(color: AppColors.red, fontWeight: FontWeight.w800)),
                    if (p.desc.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(t('Description'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                      const SizedBox(height: 4),
                      Text(p.desc, style: const TextStyle(height: 1.45, color: AppColors.muted)),
                    ],
                    if (shop != null) ...[
                      const SizedBox(height: 16),
                      CardBox(
                        onTap: () => Navigator.of(context)
                            .push(MaterialPageRoute(builder: (_) => ShopScreen(shopId: shop.id))),
                        child: Row(children: [
                          NetImage(shop.logoUrl, width: 46, height: 46, fallbackIcon: Icons.storefront_outlined),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              if (!(ref.watch(settingsProvider).valueOrNull?.hideShopNames ?? false))
                                Text('${t('Shop')}: ${shop.name}', style: const TextStyle(fontWeight: FontWeight.w800)),
                              Row(children: [
                                const Icon(Icons.star_rounded, size: 15, color: AppColors.orange),
                                Text(digits(shop.rating.toStringAsFixed(1))),
                              ]),
                            ]),
                          ),
                          const Icon(Icons.chevron_right),
                        ]),
                      ),
                    ],
                  ]),
                ),
              ]),
            ),
            SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: const BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 10)]),
                child: Row(children: [
                  QtyStepper(qty: _qty, onChanged: (v) => setState(() => _qty = v.clamp(1, 99))),
                  const SizedBox(width: 14),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: !canBuy
                          ? null
                          : () {
                              ref.read(cartProvider.notifier).add(p, shop?.name ?? '', qty: _qty, grams: p.isWeight ? _grams : 0);
                              toast(context, t('Added to cart'));
                              Navigator.of(context).pop();
                            },
                      child: Text(t('Add to Cart'), textAlign: TextAlign.center),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: !canBuy
                          ? null
                          : () {
                              ref.read(cartProvider.notifier).add(p, shop?.name ?? '', qty: _qty, grams: p.isWeight ? _grams : 0);
                              Navigator.of(context)
                                  .push(MaterialPageRoute(builder: (_) => const CheckoutScreen()));
                            },
                      child: Text('${t('Buy Now')} • ${money(unitPrice * _qty)}', textAlign: TextAlign.center),
                    ),
                  ),
                ]),
              ),
            ),
          ]);
        },
      ),
    );
  }
}
