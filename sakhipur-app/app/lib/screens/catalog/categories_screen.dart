import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n.dart';
import '../../providers.dart';
import '../../widgets/common.dart';
import '../home/home_screen.dart';
import 'category_products_screen.dart';

class CategoriesScreen extends ConsumerWidget {
  const CategoriesScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cats = ref.watch(categoriesProvider);
    return Scaffold(
      appBar: AppBar(title: Text(t('Categories'))),
      body: cats.when(
        loading: () => const Loading(),
        error: (e, _) => ErrorState(error: e, onRetry: () => ref.invalidate(categoriesProvider)),
        data: (list) => list.isEmpty
            ? EmptyState(icon: Icons.category_outlined, message: t('Nothing here yet'))
            : GridView.count(
                padding: const EdgeInsets.all(16),
                crossAxisCount: 3,
                mainAxisSpacing: 14,
                crossAxisSpacing: 8,
                childAspectRatio: .85,
                children: [
                  for (final c in list)
                    InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => Navigator.of(context)
                          .push(MaterialPageRoute(builder: (_) => CategoryProductsScreen(categoryId: c.id))),
                      child: CategoryIcon(c: c),
                    ),
                ],
              ),
      ),
    );
  }
}
