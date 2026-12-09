import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/i18n.dart';
import '../../models/models.dart';
import '../../providers.dart';
import '../../widgets/cards.dart';
import '../../widgets/common.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});
  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _ctl = TextEditingController();
  Timer? _deb;
  String _q = '';
  List<String> _recent = [];

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (mounted) setState(() => _recent = p.getStringList('recent_search') ?? []);
    }).catchError((_) {});
  }

  Future<void> _saveRecent(String q) async {
    if (q.length < 2) return;
    _recent = [q, ..._recent.where((e) => e != q)].take(8).toList();
    try {
      (await SharedPreferences.getInstance()).setStringList('recent_search', _recent);
    } catch (_) {}
  }

  Future<void> _clearRecent() async {
    setState(() => _recent = []);
    try {
      (await SharedPreferences.getInstance()).remove('recent_search');
    } catch (_) {}
  }

  void _onChanged(String v) {
    _deb?.cancel();
    _deb = Timer(const Duration(milliseconds: 300), () {
      if (mounted) {
        setState(() => _q = v.trim().toLowerCase());
        _saveRecent(_q);
      }
    });
  }

  @override
  void dispose() {
    _deb?.cancel();
    _ctl.dispose();
    super.dispose();
  }

  bool _match(String q, List<String> fields) => fields.any((f) => f.toLowerCase().contains(q));

  @override
  Widget build(BuildContext context) {
    final shops = ref.watch(shopsProvider).valueOrNull ?? <Shop>[];
    final products = ref.watch(productsProvider).valueOrNull ?? <Product>[];
    final shopMap = {for (final s in shops) s.id: s};

    final foundShops = _q.isEmpty ? <Shop>[] : shops.where((s) => _match(_q, [s.nameBn, s.nameEn, s.address])).toList();
    final foundProducts =
        _q.isEmpty ? <Product>[] : products.where((p) => _match(_q, [p.nameBn, p.nameEn, p.descEn, p.descBn])).toList();

    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _ctl,
          onChanged: _onChanged,
          decoration: InputDecoration(
            hintText: t('Search shops and products'),
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _q.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () {
                      _ctl.clear();
                      setState(() => _q = '');
                    }),
            isDense: true,
          ),
        ),
      ),
      body: _q.isEmpty
          ? (_recent.isEmpty
              ? EmptyState(icon: Icons.search, message: t('Search shops and products'))
              : ListView(padding: const EdgeInsets.all(16), children: [
                  Row(children: [
                    Expanded(child: Text(t('Recent searches'), style: const TextStyle(fontWeight: FontWeight.w800))),
                    TextButton(onPressed: _clearRecent, child: Text(t('Clear'))),
                  ]),
                  Wrap(spacing: 8, runSpacing: 4, children: [
                    for (final r in _recent)
                      ActionChip(
                        label: Text(r),
                        onPressed: () {
                          _ctl.text = r;
                          setState(() => _q = r);
                        },
                      ),
                  ]),
                ]))
          : (foundShops.isEmpty && foundProducts.isEmpty)
              ? EmptyState(icon: Icons.search_off, message: t('No results found'))
              : CustomScrollView(slivers: [
                  if (foundShops.isNotEmpty) ...[
                    SliverToBoxAdapter(child: SectionHeader(t('Shops'))),
                    SliverPadding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      sliver: SliverList.separated(
                        itemCount: foundShops.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (_, i) => ShopCard(s: foundShops[i]),
                      ),
                    ),
                  ],
                  if (foundProducts.isNotEmpty) ...[
                    SliverToBoxAdapter(child: SectionHeader(t('Products'))),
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
                            final p = foundProducts[i];
                            final s = shopMap[p.shopId];
                            return ProductCard(p: p, shopName: s?.name ?? '', shopOpen: s?.isOpenNow ?? true);
                          },
                          childCount: foundProducts.length,
                        ),
                      ),
                    ),
                  ],
                ]),
    );
  }
}
