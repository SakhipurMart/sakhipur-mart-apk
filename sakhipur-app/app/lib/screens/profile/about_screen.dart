import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/i18n.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../providers.dart';
import '../../widgets/common.dart';

class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(aboutProvider).valueOrNull ?? const AboutContent();
    final bn = appLang.value == 'bn';
    final tagline = (bn ? a.taglineBn : a.taglineEn).isNotEmpty
        ? (bn ? a.taglineBn : a.taglineEn)
        : t('Shop Local. Delivered to Your Door.');
    final body = (bn ? a.bodyBn : a.bodyEn).isNotEmpty ? (bn ? a.bodyBn : a.bodyEn) : (bn ? a.bodyEn : a.bodyBn);
    return Scaffold(
      appBar: AppBar(title: Text(t('About'))),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Center(child: const BrandTitle(size: 26)),
        const SizedBox(height: 6),
        Center(child: Text(tagline, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted))),
        const SizedBox(height: 20),
        if (a.photoUrl.isNotEmpty)
          Center(child: NetImage(a.photoUrl, width: 130, height: 130, radius: 65, fallbackIcon: Icons.person)),
        const SizedBox(height: 12),
        Center(child: Text(a.ownerName, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
        if (a.ownerRole.isNotEmpty)
          Center(child: Text(a.ownerRole, style: const TextStyle(color: AppColors.green, fontWeight: FontWeight.w700))),
        if (body.isNotEmpty) ...[
          const SizedBox(height: 18),
          CardBox(child: Text(body, style: const TextStyle(height: 1.55))),
        ],
        const SizedBox(height: 14),
        for (final row in [
          [Icons.phone_outlined, a.phone],
          [Icons.mail_outline, a.email],
          [Icons.language, a.website],
          [Icons.facebook_outlined, a.facebook],
        ])
          if ((row[1] as String).isNotEmpty)
            ListTile(
              dense: true,
              leading: Icon(row[0] as IconData, color: AppColors.green),
              title: SelectableText(row[1] as String),
            ),
        const SizedBox(height: 14),
        Center(child: Text('${t('Developer')}: Techfix · Md Shamim', style: const TextStyle(color: AppColors.muted, fontSize: 12))),
      ]),
    );
  }
}
