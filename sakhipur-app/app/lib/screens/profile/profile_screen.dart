import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../core/utils.dart';
import '../../models/models.dart';
import '../../providers.dart';
import '../../services/api.dart';
import '../../services/auth_service.dart';
import '../../widgets/common.dart';
import '../notifications/notifications_screen.dart';
import 'address_screens.dart';
import 'about_screen.dart';
import 'favorites_screen.dart';
import '../orders/order_screens.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(userDocProvider).valueOrNull;
    final authUser = ref.watch(authStateProvider).valueOrNull;
    final settings = ref.watch(settingsProvider).valueOrNull ?? const AppSettings();
    final name = (me?['name'] ?? authUser?.displayName ?? '').toString();
    final phone = (me?['phone'] ?? '').toString();
    final email = (me?['email'] ?? authUser?.email ?? '').toString();

    Widget tile(IconData i, String label, VoidCallback onTap, {Color? color}) => ListTile(
          leading: Icon(i, color: color ?? AppColors.green),
          title: Text(label, style: TextStyle(fontWeight: FontWeight.w600, color: color)),
          trailing: const Icon(Icons.chevron_right),
          onTap: onTap,
        );

    return Scaffold(
      appBar: AppBar(title: Text(t('Profile'))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        CardBox(
          child: Row(children: [
            CircleAvatar(
              radius: 32,
              backgroundColor: AppColors.greenLight,
              child: Text(name.isNotEmpty ? name.characters.first.toUpperCase() : '?',
                  style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: AppColors.green)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                if (phone.isNotEmpty) Text(digits(phone), style: const TextStyle(color: AppColors.muted)),
                if (email.isNotEmpty) Text(email, style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
              ]),
            ),
            IconButton(
              icon: const Icon(Icons.edit_outlined, color: AppColors.green),
              onPressed: () => _editProfile(context, name, phone),
            ),
          ]),
        ),
        const SizedBox(height: 14),
        CardBox(
          padding: EdgeInsets.zero,
          child: Column(children: [
            tile(Icons.location_on_outlined, t('My Addresses'),
                () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AddressListScreen()))),
            const Divider(height: 1),
            tile(Icons.favorite_border, t('Favorites'),
                () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const FavoritesScreen()))),
            const Divider(height: 1),
            tile(Icons.notifications_none, t('Notifications'),
                () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificationsScreen()))),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.language, color: AppColors.green),
              title: Text(t('Language'), style: const TextStyle(fontWeight: FontWeight.w600)),
              trailing: SegmentedButton<String>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 'bn', label: Text('বাংলা')),
                  ButtonSegment(value: 'en', label: Text('EN')),
                ],
                selected: {appLang.value},
                onSelectionChanged: (s) => setLang(s.first),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 14),
        CardBox(
          padding: EdgeInsets.zero,
          child: Column(children: [
            if (settings.supportPhone.isNotEmpty) ...[
              tile(Icons.call_outlined, t('Call support'), () => callPhone(settings.supportPhone)),
              const Divider(height: 1),
            ],
            if (settings.whatsapp.isNotEmpty) ...[
              tile(Icons.chat_outlined, t('WhatsApp support'), () => openWhatsApp(settings.whatsapp)),
              const Divider(height: 1),
            ],
            tile(Icons.info_outline, t('About'),
                () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AboutScreen()))),
          ]),
        ),
        const SizedBox(height: 14),
        CardBox(
          padding: EdgeInsets.zero,
          child: Column(children: [
            tile(Icons.logout, t('Logout'), () async {
              if (await confirm(context, t('Log out of your account?'))) {
                ref.read(cartProvider.notifier).clear();
                await AuthService.logout();
              }
            }, color: AppColors.red),
            const Divider(height: 1),
            tile(Icons.delete_forever_outlined, t('Delete account'), () async {
              if (await confirm(context, t('This permanently deletes your account. Continue?'))) {
                try {
                  await AuthService.deleteAccount();
                } on ApiException catch (e) {
                  if (context.mounted) toast(context, e.message, error: true);
                }
              }
            }, color: AppColors.red),
          ]),
        ),
        const SizedBox(height: 20),
        Center(child: Text('${t('Version')} 1.0.0', style: const TextStyle(color: AppColors.muted, fontSize: 12))),
      ]),
    );
  }

  void _editProfile(BuildContext context, String name, String phone) {
    final n = TextEditingController(text: name);
    final p = TextEditingController(text: phone);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (c) => Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(c).viewInsets.bottom + 20),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(t('Edit profile'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 16),
          Field(controller: n, label: t('Full name'), icon: Icons.person_outline),
          const SizedBox(height: 12),
          Field(controller: p, label: t('Phone number'), icon: Icons.phone_outlined, keyboard: TextInputType.phone),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: () async {
              final ph = normalizePhone(p.text);
              if (n.text.trim().length < 2) {
                toast(c, t('Enter your name'), error: true);
                return;
              }
              if (ph == null) {
                toast(c, t('Enter a valid phone number (01XXXXXXXXX)'), error: true);
                return;
              }
              await AuthService.updateProfile(name: n.text.trim(), phone: ph);
              if (c.mounted) {
                Navigator.pop(c);
                toast(context, t('Saved'));
              }
            },
            child: Text(t('Save')),
          ),
        ]),
      ),
    );
  }
}
