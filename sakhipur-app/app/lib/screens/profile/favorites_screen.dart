import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n.dart';
import '../../models/models.dart';
import '../../providers.dart';
import '../../widgets/cards.dart';
import '../../widgets/common.dart';

class FavoritesScreen extends ConsumerWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favs = ref.watch(favoritesProvider);
    final products = (ref.watch(productsProvider).valueOrNull ?? <Product>[]).where((p) => favs.contains(p.id)).toList();
    final shopMap = {for (final s in ref.watch(shopsProvider).valueOrNull ?? <Shop>[]) s.id: s};
    return Scaffold(
      appBar: AppBar(title: Text(t('Favorites'))),
      body: products.isEmpty
          ? EmptyState(icon: Icons.favorite_border, message: t('No favorites yet'))
          : GridView.builder(
              padding: const EdgeInsets.all(16),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: .72),
              itemCount: products.length,
              itemBuilder: (_, i) {
                final p = products[i];
                final s = shopMap[p.shopId];
                return ProductCard(p: p, shopName: s?.name ?? '', shopOpen: s?.isOpenNow ?? true);
              },
            ),
    );
  }
}
