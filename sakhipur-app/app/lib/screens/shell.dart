import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/config.dart';
import '../core/i18n.dart';
import '../core/theme.dart';
import '../core/utils.dart';
import '../providers.dart';
import '../widgets/common.dart';
import 'cart/cart_screen.dart';
import 'catalog/categories_screen.dart';
import 'catalog/search_screen.dart';
import 'home/home_screen.dart';
import 'orders/order_screens.dart';
import 'profile/profile_screen.dart';

class Shell extends ConsumerStatefulWidget {
  const Shell({super.key});
  @override
  ConsumerState<Shell> createState() => _ShellState();
}

class _ShellState extends ConsumerState<Shell> {
  int _index = 0;
  bool _updateAsked = false;
  bool _webBannerHidden = false;
  int _seenFor = 0; // latest build number whose first-seen time is loaded
  int _seenMs = 0; // when this phone first learned about that build (fallback clock)

  Future<void> _loadSeen(int latest) async {
    try {
      final p = await SharedPreferences.getInstance();
      final k = 'upd_seen_$latest';
      var v = p.getInt(k);
      if (v == null) {
        v = DateTime.now().millisecondsSinceEpoch;
        await p.setInt(k, v);
      }
      if (mounted) setState(() => _seenMs = v!);
    } catch (_) {
      if (mounted) setState(() => _seenMs = DateTime.now().millisecondsSinceEpoch);
    }
  }

  @override
  void initState() {
    super.initState();
    // Foreground push: show a small banner.
    if (!kIsWeb) {
      FirebaseMessaging.onMessage.listen((m) {
        final n = m.notification;
        if (n != null && mounted) toast(context, '${n.title ?? ''} ${n.body ?? ''}'.trim());
      });
    }
  }

  void goTo(int i) => setState(() => _index = i);

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider).valueOrNull;
    final cartCount = ref.watch(cartCountProvider);

    // Keep cart prices in sync with the admin's latest catalogue.
    ref.listen(productsProvider, (_, next) {
      final list = next.valueOrNull;
      if (list != null) ref.read(cartProvider.notifier).syncWith(list);
    });

    // Update policy: a newer build exists -> reminder for N days, then mandatory.
    var daysLeft = 9999;
    if (!kIsWeb && settings != null && settings.latestVersionCode > AppConfig.buildCode) {
      if (_seenFor != settings.latestVersionCode) {
        _seenFor = settings.latestVersionCode;
        _seenMs = 0;
        _loadSeen(settings.latestVersionCode);
      }
      final now = DateTime.now().millisecondsSinceEpoch;
      final released = settings.latestReleasedAt > 0 ? settings.latestReleasedAt : (_seenMs > 0 ? _seenMs : now);
      final deadline = released + settings.updateGraceDays * 86400000;
      final left = ((deadline - now) / 86400000).ceil();
      daysLeft = left < 0 ? 0 : left;
    }
    final hasLink = settings != null && (settings.updateUrl.isNotEmpty || settings.apkUrl.isNotEmpty);

    if (!kIsWeb && settings != null && settings.latestVersionCode > AppConfig.buildCode && daysLeft > 0 && hasLink && !_updateAsked) {
      _updateAsked = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(t('Update available')),
            content: Text('${t('A new version of Sakhipur Mart is ready with improvements.')}\n\n'
                '${t('Please update within')} ${digits('$daysLeft')} ${t('day(s). After that the app will not open without the update.')}'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: Text(t('Later'))),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  openUrl(settings.updateUrl.isNotEmpty ? settings.updateUrl : settings.apkUrl);
                },
                child: Text(t('Update now')),
              ),
            ],
          ),
        );
      });
    }

    if (settings != null && settings.maintenance) {
      return _Blocked(
        icon: Icons.construction_rounded,
        message: settings.closedMessage.isNotEmpty
            ? settings.closedMessage
            : t('Under maintenance. Please try again later.'),
      );
    }

    if (!kIsWeb && settings != null && (settings.minVersionCode > AppConfig.buildCode || (settings.latestVersionCode > AppConfig.buildCode && daysLeft == 0))) {
      return _Blocked(
        icon: Icons.system_update_rounded,
        message: t('A new version of the app is available. Please update to continue.'),
        actionLabel: (settings.updateUrl.isNotEmpty || settings.apkUrl.isNotEmpty) ? t('Update now') : null,
        onAction: () => openUrl(settings.updateUrl.isNotEmpty ? settings.updateUrl : settings.apkUrl),
      );
    }

    final pages = <Widget>[
      HomeScreen(onOpenCategories: () => goTo(1), onOpenSearch: () => goTo(2)),
      const CategoriesScreen(),
      const SearchScreen(),
      const OrdersScreen(),
      const ProfileScreen(),
    ];

    return Scaffold(
      body: Column(children: [
        if (kIsWeb && !_webBannerHidden && settings != null && (settings.updateUrl.isNotEmpty || settings.apkUrl.isNotEmpty))
          _AppPromoBanner(
            text: settings.appOfferText.isNotEmpty
                ? settings.appOfferText
                : t('Get the app – enjoy exciting offers & coupons only for app users!'),
            onDownload: () => openUrl(settings.updateUrl.isNotEmpty ? settings.updateUrl : settings.apkUrl),
            onClose: () => setState(() => _webBannerHidden = true),
          ),
        if (settings != null && !settings.serviceOpen)
          Container(
            width: double.infinity,
            color: AppColors.orange,
            padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 6, 16, 6),
            child: Text(
              settings.closedMessage.isNotEmpty ? settings.closedMessage : t('Service is currently closed'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
            ),
          ),
        Expanded(child: IndexedStack(index: _index, children: pages)),
      ]),
      floatingActionButton: cartCount > 0 && _index != 3 && _index != 4
          ? FloatingActionButton.extended(
              backgroundColor: AppColors.green,
              foregroundColor: Colors.white,
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CartScreen())),
              icon: Badge(label: Text(num2(cartCount)), child: const Icon(Icons.shopping_cart_outlined)),
              label: Text(t('View Cart')),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: goTo,
        destinations: [
          NavigationDestination(icon: const Icon(Icons.home_outlined), selectedIcon: const Icon(Icons.home), label: t('Home')),
          NavigationDestination(icon: const Icon(Icons.grid_view_outlined), selectedIcon: const Icon(Icons.grid_view_rounded), label: t('Categories')),
          NavigationDestination(icon: const Icon(Icons.search), selectedIcon: const Icon(Icons.search), label: t('Search')),
          NavigationDestination(icon: const Icon(Icons.receipt_long_outlined), selectedIcon: const Icon(Icons.receipt_long), label: t('Orders')),
          NavigationDestination(icon: const Icon(Icons.person_outline), selectedIcon: const Icon(Icons.person), label: t('Profile')),
        ],
      ),
    );
  }
}

class _Blocked extends StatelessWidget {
  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  const _Blocked({required this.icon, required this.message, this.actionLabel, this.onAction});
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          EmptyState(icon: icon, message: message),
          if (actionLabel != null)
            Padding(
              padding: const EdgeInsets.all(20),
              child: ElevatedButton(onPressed: onAction, child: Text(actionLabel!)),
            ),
        ]),
      );
}

/// Shown only on the web version: invites visitors to install the Android app.
class _AppPromoBanner extends StatelessWidget {
  final String text;
  final VoidCallback onDownload, onClose;
  const _AppPromoBanner({required this.text, required this.onDownload, required this.onClose});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(colors: [AppColors.green, Color(0xFF0F6B22)]),
        ),
        padding: EdgeInsets.fromLTRB(12, MediaQuery.of(context).padding.top + 8, 4, 8),
        child: Row(children: [
          const Text('📱', style: TextStyle(fontSize: 22)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12.5, height: 1.3)),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: onDownload,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.orange,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              minimumSize: const Size(0, 34),
            ),
            child: Text(t('Download app'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5)),
          ),
          IconButton(
            onPressed: onClose,
            icon: const Icon(Icons.close, color: Colors.white, size: 18),
            visualDensity: VisualDensity.compact,
          ),
        ]),
      );
}
