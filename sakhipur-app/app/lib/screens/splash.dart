import 'package:flutter/material.dart';

import '../core/i18n.dart';
import '../core/theme.dart';
import '../widgets/common.dart';

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const LogoMark(size: 96),
            const SizedBox(height: 14),
            const BrandTitle(size: 34),
            const SizedBox(height: 8),
            Text(t('Shop Local. Delivered to Your Door.'),
                style: const TextStyle(color: AppColors.muted, fontStyle: FontStyle.italic)),
            const SizedBox(height: 36),
            const SizedBox(
              width: 26,
              height: 26,
              child: CircularProgressIndicator(strokeWidth: 3, color: AppColors.green),
            ),
          ]),
        ),
      );
}
