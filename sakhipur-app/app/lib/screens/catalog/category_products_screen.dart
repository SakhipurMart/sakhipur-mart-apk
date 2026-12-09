import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n.dart';
import '../../models/models.dart';
import '../../providers.dart';
import '../../widgets/cards.dart';
import '../../widgets/common.dart';

/// Shops and products inside one category.
class CategoryProductsScreen extends ConsumerStatefulWidget {
  final String categoryId;
  const CategoryProductsScreen({super.key, required this.categoryId});
  @override
  ConsumerState<CategoryProductsScreen> createState() => _CategoryProductsScreenState();
}

class _CategoryProductsScreenState extends ConsumerState<CategoryProductsScreen> {
  String _sort = 'default';

  @override
  Widget build(BuildContext context) {
    final categoryId = widget.categoryId;
    final cats = ref.watch(categoriesProvider).valueOrNull ?? [];
    final shops = ref.watch(shopsProvider);
    final products = ref.watch(productsProvider);
    final cat = cats.where((c) => c.id == categoryId).firstOrNull;

    return Scaffold(
      appBar: AppBar(title: Text(cat?.name ?? t('Categories'))),
      body: shops.when(
        loading: () => const Loading(),
        error: (e, _) => ErrorState(error: e, onRetry: () => ref.invalidate(shopsProvider)),
        data: (shopList) => products.when(
          loading: () => const Loading(),
          error: (e, _) => ErrorState(error: e, onRetry: () => ref.invalidate(productsProvider)),
          data: (prodList) {
            final shopMap = {for (final s in shopList) s.id: s};
            final catShops = shopList.where((s) => s.categoryIds.contains(categoryId)).toList();
            final catProducts = prodList.where((p) => p.categoryId == categoryId).toList();
            if (_sort == 'low') catProducts.sort((a, b) => a.price.compareTo(b.price));
            if (_sort == 'high') catProducts.sort((a, b) => b.price.compareTo(a.price));
            if (_sort == 'disc') catProducts.sort((a, b) => b.discountPercent.compareTo(a.discountPercent));
            if (catShops.isEmpty && catProducts.isEmpty) {
              return EmptyState(icon: Icons.inventory_2_outlined, message: t('Nothing here yet'));
            }
            return CustomScrollView(slivers: [
              if (catShops.isNotEmpty) ...[
                SliverToBoxAdapter(child: SectionHeader(t('Shops'))),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverList.separated(
                    itemCount: catShops.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, i) => ShopCard(s: catShops[i]),
                  ),
                ),
              ],
              if (catProducts.isNotEmpty) ...[
                SliverToBoxAdapter(child: SectionHeader(t('Products'))),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 44,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      children: [
                        for (final o in [
                          ['default', t('Default')],
                          ['low', t('Price: Low to High')],
                          ['high', t('Price: High to Low')],
                          ['disc', t('Biggest discount')],
                        ])
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(o[1]),
                              selected: _sort == o[0],
                              onSelected: (_) => setState(() => _sort = o[0]),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
                  sliver: SliverGrid(
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: .72,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (_, i) {
                        final p = catProducts[i];
                        final s = shopMap[p.shopId];
                        return ProductCard(p: p, shopName: s?.name ?? '', shopOpen: s?.isOpenNow ?? true);
                      },
                      childCount: catProducts.length,
                    ),
                  ),
                ),
              ],
            ]);
          },
        ),
      ),
    );
  }
}
