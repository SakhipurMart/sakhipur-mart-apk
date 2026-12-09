import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/delivery.dart';
import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../providers.dart';
import '../../widgets/cards.dart';
import '../../widgets/common.dart';
import '../catalog/category_products_screen.dart';
import '../catalog/product_screen.dart';
import '../catalog/shop_screen.dart';
import '../notifications/notifications_screen.dart';
import '../orders/order_screens.dart';
import '../profile/address_screens.dart';

class HomeScreen extends ConsumerWidget {
  final VoidCallback onOpenCategories, onOpenSearch;
  const HomeScreen({super.key, required this.onOpenCategories, required this.onOpenSearch});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cats = ref.watch(categoriesProvider);
    final shops = ref.watch(shopsProvider);
    final products = ref.watch(productsProvider);
    final banners = ref.watch(bannersProvider);
    final showShops = (ref.watch(settingsProvider).valueOrNull?.showHomeShops ?? true) && (shops.valueOrNull?.isNotEmpty ?? false);
    final active = (ref.watch(ordersProvider).valueOrNull ?? <OrderModel>[]).where((o) => o.isActive).toList();
    final unread = ref.watch(notificationsProvider).valueOrNull?.where((n) => !n.read).length ?? 0;

    return RefreshIndicator(
      color: AppColors.green,
      onRefresh: () async {
        ref.invalidate(categoriesProvider);
        ref.invalidate(shopsProvider);
        ref.invalidate(productsProvider);
        ref.invalidate(bannersProvider);
        await Future.delayed(const Duration(milliseconds: 600));
      },
      child: CustomScrollView(slivers: [
        SliverToBoxAdapter(child: _Header(unread: unread, onSearch: onOpenSearch)),
        if (active.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: CardBox(
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => OrderDetailScreen(orderId: active.first.id))),
                child: Row(children: [
                  const Icon(Icons.delivery_dining, color: AppColors.orange, size: 30),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${t('Order')} #${active.first.orderNo}', style: const TextStyle(fontWeight: FontWeight.w800)),
                      Text(statusLabel(active.first.status), style: const TextStyle(color: AppColors.muted)),
                    ]),
                  ),
                  Text(t('Track'), style: const TextStyle(color: AppColors.green, fontWeight: FontWeight.w800)),
                  const Icon(Icons.chevron_right, color: AppColors.green),
                ]),
              ),
            ),
          ),
        SliverToBoxAdapter(
          child: banners.maybeWhen(
            data: (b) => b.isEmpty ? const SizedBox(height: 4) : _BannerCarousel(items: b),
            orElse: () => const SizedBox(height: 4),
          ),
        ),
        SliverToBoxAdapter(
          child: cats.when(
            loading: () => const SizedBox(height: 110, child: Loading()),
            error: (e, _) => ErrorState(error: e, onRetry: () => ref.invalidate(categoriesProvider)),
            data: (list) => list.isEmpty ? const SizedBox() : _CategoryGrid(list: list, onMore: onOpenCategories),
          ),
        ),
        if (showShops) SliverToBoxAdapter(child: SectionHeader(t('Featured Shops'))),
        if (showShops)
        SliverToBoxAdapter(
          child: shops.when(
            loading: () => const SizedBox(height: 160, child: Loading()),
            error: (e, _) => ErrorState(error: e, onRetry: () => ref.invalidate(shopsProvider)),
            data: (list) {
              final f = list.where((s) => s.featured).toList();
              final show = f.isNotEmpty ? f : list;
              if (show.isEmpty) return Padding(padding: const EdgeInsets.all(24), child: Center(child: Text(t('Nothing here yet'))));
              return SizedBox(
                height: 168,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  itemCount: show.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 12),
                  itemBuilder: (_, i) => SizedBox(width: 170, child: ShopCard(s: show[i], compact: true)),
                ),
              );
            },
          ),
        ),
        SliverToBoxAdapter(child: SectionHeader(t('Popular Products'))),
        products.when(
          loading: () => const SliverToBoxAdapter(child: SizedBox(height: 200, child: Loading())),
          error: (e, _) => SliverToBoxAdapter(child: ErrorState(error: e, onRetry: () => ref.invalidate(productsProvider))),
          data: (list) {
            final shopMap = {for (final s in shops.valueOrNull ?? <Shop>[]) s.id: s};
            // Every listed product appears on Home (with or without a shop); popular / featured first.
            final show = [...list]..sort((a, b) => ((b.featured ? 2 : 0) + (b.popular ? 1 : 0)).compareTo((a.featured ? 2 : 0) + (a.popular ? 1 : 0)));
            if (show.isEmpty) {
              return SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.all(24), child: Center(child: Text(t('Nothing here yet')))));
            }
            return SliverPadding(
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
                    final p = show[i];
                    final s = shopMap[p.shopId];
                    return ProductCard(p: p, shopName: s?.name ?? '', shopOpen: s?.isOpenNow ?? true);
                  },
                  childCount: show.length,
                ),
              ),
            );
          },
        ),
      ]),
    );
  }
}

class _Header extends ConsumerWidget {
  final int unread;
  final VoidCallback onSearch;
  const _Header({required this.unread, required this.onSearch});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final addrs = ref.watch(addressesProvider).valueOrNull ?? [];
    final zones = ref.watch(zonesProvider).valueOrNull ?? [];
    final selId = ref.watch(selectedAddressIdProvider);
    AddressModel? a;
    if (addrs.isNotEmpty) {
      a = addrs.firstWhere((e) => e.id == selId, orElse: () => addrs.first);
    }
    final place = a == null
        ? t('Select area')
        : (a.zoneId.isNotEmpty ? zonePath(a.zoneId, zones) : a.zoneText);

    return Container(
      padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 10, 16, 16),
      decoration: const BoxDecoration(
        gradient: LinearGradient(colors: [AppColors.greenDark, AppColors.green], begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      child: Column(children: [
        Row(children: [
          const Icon(Icons.location_on, color: Colors.white),
          const SizedBox(width: 6),
          Expanded(
            child: InkWell(
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AddressListScreen())),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t('Deliver to'), style: const TextStyle(color: Colors.white70, fontSize: 11.5)),
                Text(place.isEmpty ? t('Select area') : place,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15.5)),
              ]),
            ),
          ),
          InkWell(
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificationsScreen())),
            child: Badge(
              isLabelVisible: unread > 0,
              label: Text('$unread'),
              child: const Icon(Icons.notifications_none_rounded, color: Colors.white, size: 28),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        InkWell(
          onTap: onSearch,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
            child: Row(children: [
              const Icon(Icons.search, color: AppColors.muted),
              const SizedBox(width: 8),
              Text(t('Search anything...'), style: const TextStyle(color: AppColors.muted)),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _BannerCarousel extends StatefulWidget {
  final List<BannerItem> items;
  const _BannerCarousel({required this.items});
  @override
  State<_BannerCarousel> createState() => _BannerCarouselState();
}

class _BannerCarouselState extends State<_BannerCarousel> {
  final _ctl = PageController(viewportFraction: .92);
  Timer? _timer;
  int _i = 0;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || widget.items.length < 2 || !_ctl.hasClients) return;
      _ctl.animateToPage((_i + 1) % widget.items.length,
          duration: const Duration(milliseconds: 400), curve: Curves.easeOut);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ctl.dispose();
    super.dispose();
  }

  void _open(BannerItem b) {
    Widget? page;
    if (b.linkType == 'shop') page = ShopScreen(shopId: b.linkId);
    if (b.linkType == 'product') page = ProductScreen(productId: b.linkId);
    if (b.linkType == 'category') page = CategoryProductsScreen(categoryId: b.linkId);
    if (page != null) Navigator.of(context).push(MaterialPageRoute(builder: (_) => page!));
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      const SizedBox(height: 14),
      SizedBox(
        height: 150,
        child: PageView.builder(
          controller: _ctl,
          itemCount: widget.items.length,
          onPageChanged: (i) => setState(() => _i = i),
          itemBuilder: (_, i) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5),
            child: GestureDetector(
              onTap: () => _open(widget.items[i]),
              child: NetImage(widget.items[i].imageUrl, width: double.infinity, height: 150, radius: 16),
            ),
          ),
        ),
      ),
      if (widget.items.length > 1)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < widget.items.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: i == _i ? 18 : 6,
                height: 6,
                decoration: BoxDecoration(
                  color: i == _i ? AppColors.green : const Color(0xFFCBD8CD),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
          ]),
        ),
    ]);
  }
}

/// One row of categories that slides sideways (right to left), never wraps downward.
class _CategoryGrid extends StatelessWidget {
  final List<Category> list;
  final VoidCallback onMore;
  const _CategoryGrid({required this.list, required this.onMore});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: SizedBox(
        height: 96,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          itemCount: list.length,
          separatorBuilder: (_, __) => const SizedBox(width: 6),
          itemBuilder: (_, i) {
            final c = list[i];
            return SizedBox(
              width: 76,
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => CategoryProductsScreen(categoryId: c.id))),
                child: CategoryIcon(c: c),
              ),
            );
          },
        ),
      ),
    );
  }
}

class CategoryIcon extends StatelessWidget {
  final Category c;
  const CategoryIcon({super.key, required this.c});
  @override
  Widget build(BuildContext context) => Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Container(
          width: 58,
          height: 58,
          decoration: BoxDecoration(color: AppColors.greenLight, borderRadius: BorderRadius.circular(18)),
          alignment: Alignment.center,
          child: c.iconUrl.isNotEmpty
              ? NetImage(c.iconUrl, width: 58, height: 58, radius: 18)
              : Text(c.emoji.isNotEmpty ? c.emoji : '🛒', style: const TextStyle(fontSize: 28)),
        ),
        const SizedBox(height: 6),
        Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
      ]);
}
