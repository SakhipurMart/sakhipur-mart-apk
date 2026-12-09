import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../models/models.dart';
import '../../providers.dart';
import '../../widgets/cards.dart';
import '../../widgets/common.dart';

class ShopScreen extends ConsumerWidget {
  final String shopId;
  const ShopScreen({super.key, required this.shopId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shops = ref.watch(shopsProvider);
    final products = ref.watch(productsProvider);
    final cats = ref.watch(categoriesProvider).valueOrNull ?? [];

    return Scaffold(
      body: shops.when(
        loading: () => const Loading(),
        error: (e, _) => ErrorState(error: e, onRetry: () => ref.invalidate(shopsProvider)),
        data: (list) {
          final s = list.where((e) => e.id == shopId).firstOrNull;
          if (s == null) return EmptyState(icon: Icons.storefront_outlined, message: t('Nothing here yet'));
          final prods = (products.valueOrNull ?? []).where((p) => p.shopId == shopId).toList();
          final open = s.isOpenNow;
          final catIds = prods.map((p) => p.categoryId).toSet();
          final shopCats = cats.where((c) => catIds.contains(c.id)).toList();

          return DefaultTabController(
            length: shopCats.length + 1,
            child: NestedScrollView(
              headerSliverBuilder: (_, __) => [
                SliverAppBar(
                  pinned: true,
                  expandedHeight: 190,
                  backgroundColor: Colors.white,
                  flexibleSpace: FlexibleSpaceBar(
                    background: Stack(fit: StackFit.expand, children: [
                      NetImage(s.coverUrl.isNotEmpty ? s.coverUrl : s.logoUrl, radius: 0, fallbackIcon: Icons.storefront_outlined),
                      Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.transparent, Colors.black54],
                          ),
                        ),
                      ),
                    ]),
                  ),
                  title: Text(s.name),
                ),
                SliverToBoxAdapter(
                  child: Container(
                    color: Colors.white,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(child: Text(s.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
                        Pill(open ? t('Open') : t('Closed'), color: open ? AppColors.green : AppColors.red),
                      ]),
                      const SizedBox(height: 6),
                      Wrap(spacing: 14, runSpacing: 4, children: [
                        Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.star_rounded, size: 18, color: AppColors.orange),
                          Text(' ${digits(s.rating.toStringAsFixed(1))} (${num2(s.ratingCount)})'),
                        ]),
                        Row(mainAxisSize: MainAxisSize.min, children: [
                          const Icon(Icons.timer_outlined, size: 17, color: AppColors.muted),
                          Text(' ${num2(s.deliveryMinutes)} ${t('min')}'),
                        ]),
                        if (s.openTime.isNotEmpty && s.closeTime.isNotEmpty)
                          Row(mainAxisSize: MainAxisSize.min, children: [
                            const Icon(Icons.schedule, size: 17, color: AppColors.muted),
                            Text(' ${digits(s.openTime)} - ${digits(s.closeTime)}'),
                          ]),
                      ]),
                      if (s.address.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Row(children: [
                          const Icon(Icons.location_on_outlined, size: 17, color: AppColors.muted),
                          const SizedBox(width: 4),
                          Expanded(child: Text(s.address, style: const TextStyle(color: AppColors.muted))),
                        ]),
                      ],
                      if (!open) ...[
                        const SizedBox(height: 8),
                        Text(t('This shop is closed now'), style: const TextStyle(color: AppColors.red, fontWeight: FontWeight.w700)),
                      ],
                    ]),
                  ),
                ),
                SliverPersistentHeader(
                  pinned: true,
                  delegate: _TabsDelegate(TabBar(
                    isScrollable: true,
                    labelColor: AppColors.green,
                    indicatorColor: AppColors.green,
                    unselectedLabelColor: AppColors.muted,
                    tabs: [Tab(text: t('All')), for (final c in shopCats) Tab(text: c.name)],
                  )),
                ),
              ],
              body: TabBarView(children: [
                _Grid(products: prods, shop: s),
                for (final c in shopCats) _Grid(products: prods.where((p) => p.categoryId == c.id).toList(), shop: s),
              ]),
            ),
          );
        },
      ),
    );
  }
}

class _TabsDelegate extends SliverPersistentHeaderDelegate {
  final TabBar bar;
  _TabsDelegate(this.bar);
  @override
  double get minExtent => bar.preferredSize.height;
  @override
  double get maxExtent => bar.preferredSize.height;
  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) =>
      Container(color: Colors.white, child: bar);
  @override
  bool shouldRebuild(covariant _TabsDelegate old) => false;
}

class _Grid extends StatelessWidget {
  final List<Product> products;
  final Shop shop;
  const _Grid({required this.products, required this.shop});
  @override
  Widget build(BuildContext context) {
    if (products.isEmpty) return EmptyState(icon: Icons.inventory_2_outlined, message: t('Nothing here yet'));
    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: .72,
      ),
      itemCount: products.length,
      itemBuilder: (_, i) => ProductCard(p: products[i], shopName: shop.name, shopOpen: shop.isOpenNow),
    );
  }
}
