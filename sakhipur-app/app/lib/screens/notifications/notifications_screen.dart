import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../models/models.dart';
import '../../providers.dart';
import '../../widgets/common.dart';
import '../orders/order_screens.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});
  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  @override
  void initState() {
    super.initState();
    // Mark everything as read shortly after opening.
    Future.delayed(const Duration(seconds: 2), _markRead);
  }

  Future<void> _markRead() async {
    final u = FirebaseAuth.instance.currentUser;
    final list = ref.read(notificationsProvider).valueOrNull ?? [];
    if (u == null || list.every((n) => n.read)) return;
    final batch = FirebaseFirestore.instance.batch();
    for (final n in list.where((n) => !n.read)) {
      batch.update(
          FirebaseFirestore.instance.collection('users').doc(u.uid).collection('notifications').doc(n.id), {'read': true});
    }
    try {
      await batch.commit();
    } catch (_) {}
  }

  CollectionReference<Map<String, dynamic>>? get _col {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) return null;
    return FirebaseFirestore.instance.collection('users').doc(u.uid).collection('notifications');
  }

  Future<void> _delete(String id) async {
    try {
      await _col?.doc(id).delete();
    } catch (_) {}
  }

  Future<void> _clearAll(List<NotificationItem> items) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(t('Delete all notifications?')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t('Cancel'))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(t('Delete'))),
        ],
      ),
    );
    if (ok != true) return;
    final col = _col;
    if (col == null) return;
    try {
      final batch = FirebaseFirestore.instance.batch();
      for (final n in items) {
        batch.delete(col.doc(n.id));
      }
      await batch.commit();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(notificationsProvider);
    final cur = list.valueOrNull ?? <NotificationItem>[];
    return Scaffold(
      appBar: AppBar(title: Text(t('Notifications')), actions: [
        if (cur.isNotEmpty)
          IconButton(
            tooltip: t('Delete all'),
            icon: const Icon(Icons.delete_sweep_outlined),
            onPressed: () => _clearAll(cur),
          ),
      ]),
      body: list.when(
        loading: () => const Loading(),
        error: (e, _) => ErrorState(error: e, onRetry: () => ref.invalidate(notificationsProvider)),
        data: (items) => items.isEmpty
            ? EmptyState(icon: Icons.notifications_off_outlined, message: t('No notifications'))
            : ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (_, i) {
                  final n = items[i];
                  return Dismissible(
                    key: ValueKey(n.id),
                    direction: DismissDirection.horizontal,
                    background: Container(
                      decoration: BoxDecoration(color: Colors.red.shade400, borderRadius: BorderRadius.circular(14)),
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: const Icon(Icons.delete_outline, color: Colors.white),
                    ),
                    secondaryBackground: Container(
                      decoration: BoxDecoration(color: Colors.red.shade400, borderRadius: BorderRadius.circular(14)),
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: const Icon(Icons.delete_outline, color: Colors.white),
                    ),
                    onDismissed: (_) => _delete(n.id),
                    child: CardBox(
                    onTap: n.orderId.isEmpty
                        ? null
                        : () => Navigator.of(context)
                            .push(MaterialPageRoute(builder: (_) => OrderDetailScreen(orderId: n.orderId))),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      CircleAvatar(
                        backgroundColor: n.read ? const Color(0xFFEFF3F0) : AppColors.greenLight,
                        child: Icon(n.orderId.isEmpty ? Icons.campaign_outlined : Icons.local_shipping_outlined,
                            color: AppColors.green),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(n.title, style: TextStyle(fontWeight: n.read ? FontWeight.w600 : FontWeight.w800)),
                          if (n.body.isNotEmpty) Text(n.body, style: const TextStyle(color: AppColors.muted)),
                          if (n.imageUrl.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: Image.network(
                                  n.imageUrl,
                                  width: double.infinity,
                                  fit: BoxFit.cover,
                                  webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
                                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                                ),
                              ),
                            ),
                          if (n.createdAt != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(formatDate(n.createdAt!), style: const TextStyle(fontSize: 11.5, color: AppColors.muted)),
                            ),
                        ]),
                      ),
                    ]),
                    ),
                  );
                },
              ),
      ),
    );
  }
}
