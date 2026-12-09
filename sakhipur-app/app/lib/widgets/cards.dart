import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/i18n.dart';
import '../core/theme.dart';
import '../core/utils.dart';
import '../models/models.dart';
import '../providers.dart';
import '../screens/catalog/product_screen.dart';
import '../screens/catalog/shop_screen.dart';
import 'common.dart';

class ProductCard extends ConsumerWidget {
  final Product p;
  final String shopName;
  final bool shopOpen;
  const ProductCard({super.key, required this.p, required this.shopName, this.shopOpen = true});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartProvider);
    final fav = ref.watch(favoritesProvider).contains(p.id);
    final hideShop = ref.watch(settingsProvider).valueOrNull?.hideShopNames ?? false;
    final inCart = cart.where((e) => e.productId == p.id).fold<int>(0, (s, e) => s + e.qty);
    return CardBox(
      padding: EdgeInsets.zero,
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProductScreen(productId: p.id))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Stack(children: [
          NetImage(p.image, width: double.infinity, height: 110, radius: 0, fallbackIcon: Icons.fastfood_outlined),
          if (p.hasDiscount)
            Positioned(
              top: 8,
              left: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(color: AppColors.orange, borderRadius: BorderRadius.circular(8)),
                child: Text('${digits('${p.discountPercent}%')} ${t('OFF')}',
                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w800)),
              ),
            ),
          Positioned(
            top: 4,
            right: 4,
            child: InkWell(
              onTap: () => ref.read(favoritesProvider.notifier).toggle(p.id),
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: const EdgeInsets.all(5),
                decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                child: Icon(fav ? Icons.favorite : Icons.favorite_border, size: 18, color: fav ? AppColors.red : AppColors.muted),
              ),
            ),
          ),
          if (!p.available)
            Positioned.fill(
              child: Container(
                color: Colors.white70,
                alignment: Alignment.center,
                child: Text(t('Out of stock'), style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.red)),
              ),
            ),
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
            if (shopName.isNotEmpty && !hideShop)
              Text(shopName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
          ]),
        ),
        const Spacer(),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 4, 6, 8),
          child: Row(children: [
            Expanded(child: p.isWeight ? Text('${money(p.price)}/${loc('কেজি', 'kg')}', style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.green)) : PriceText(p.price, oldPrice: p.oldPrice, size: 15)),
            if (p.available && shopOpen)
              InkWell(
                onTap: () {
                  if (p.isWeight) {
                    Navigator.of(context).push(MaterialPageRoute(builder: (_) => ProductScreen(productId: p.id)));
                    return;
                  }
                  ref.read(cartProvider.notifier).add(p, shopName);
                  toast(context, t('Added to cart'));
                },
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(color: AppColors.green, borderRadius: BorderRadius.circular(10)),
                  child: inCart > 0
                      ? Center(child: Text(num2(inCart), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)))
                      : const Icon(Icons.add, color: Colors.white),
                ),
              ),
          ]),
        ),
      ]),
    );
  }
}

class ShopCard extends StatelessWidget {
  final Shop s;
  final bool compact;
  const ShopCard({super.key, required this.s, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final open = s.isOpenNow;
    return CardBox(
      padding: EdgeInsets.zero,
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ShopScreen(shopId: s.id))),
      child: compact
          ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Stack(children: [
                NetImage(s.coverUrl.isNotEmpty ? s.coverUrl : s.logoUrl,
                    width: double.infinity, height: 80, radius: 0, fallbackIcon: Icons.storefront_outlined),
                Positioned(top: 6, right: 6, child: Pill(open ? t('Open') : t('Closed'), color: open ? AppColors.green : AppColors.red)),
              ]),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Row(children: [
                    const Icon(Icons.star_rounded, size: 15, color: AppColors.orange),
                    Text(digits(s.rating.toStringAsFixed(1)), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                    const SizedBox(width: 8),
                    Text('${num2(s.deliveryMinutes)} ${t('min')}', style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                  ]),
                ]),
              ),
            ])
          : Padding(
              padding: const EdgeInsets.all(10),
              child: Row(children: [
                NetImage(s.logoUrl, width: 64, height: 64, fallbackIcon: Icons.storefront_outlined),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                    if (s.address.isNotEmpty)
                      Text(s.address, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                    const SizedBox(height: 4),
                    Row(children: [
                      const Icon(Icons.star_rounded, size: 16, color: AppColors.orange),
                      Text(digits(s.rating.toStringAsFixed(1)), style: const TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(width: 10),
                      Text('${num2(s.deliveryMinutes)} ${t('min')}', style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                      const SizedBox(width: 10),
                      Pill(open ? t('Open') : t('Closed'), color: open ? AppColors.green : AppColors.red),
                    ]),
                  ]),
                ),
              ]),
            ),
    );
  }
}
