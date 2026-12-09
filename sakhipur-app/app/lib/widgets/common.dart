import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/i18n.dart';
import '../core/theme.dart';
import '../core/utils.dart';
import '../providers.dart';

/// Image loaded from an admin-provided URL, cached on device, with safe fallbacks.
class NetImage extends StatelessWidget {
  final String url;
  final double? width, height;
  final BoxFit fit;
  final double radius;
  final IconData fallbackIcon;
  const NetImage(
    this.url, {
    super.key,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
    this.radius = 12,
    this.fallbackIcon = Icons.image_outlined,
  });

  @override
  Widget build(BuildContext context) {
    Widget ph(IconData i) => Container(
          width: width,
          height: height,
          color: AppColors.greenLight,
          child: Icon(i, color: AppColors.green.withOpacity(.45), size: 28),
        );
    final child = url.trim().isEmpty
        ? ph(fallbackIcon)
        : kIsWeb
            // Web: admin image links come from any host (often without CORS headers), so let the
            // browser draw them with a plain <img> element when a normal fetch is blocked.
            ? Image.network(
                url.trim(),
                width: width,
                height: height,
                fit: fit,
                webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
                loadingBuilder: (_, w, p) => p == null ? w : Container(width: width, height: height, color: const Color(0xFFEAF0EB)),
                errorBuilder: (_, __, ___) => ph(Icons.broken_image_outlined),
              )
            : CachedNetworkImage(
            imageUrl: url.trim(),
            width: width,
            height: height,
            fit: fit,
            memCacheWidth: width != null && width!.isFinite ? (width! * 2).round() : 600,
            placeholder: (_, __) => Container(width: width, height: height, color: const Color(0xFFEAF0EB)),
            errorWidget: (_, __, ___) => ph(Icons.broken_image_outlined),
          );
    return ClipRRect(borderRadius: BorderRadius.circular(radius), child: child);
  }
}

class SectionHeader extends StatelessWidget {
  final String title;
  final VoidCallback? onSeeAll;
  const SectionHeader(this.title, {super.key, this.onSeeAll});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
        child: Row(children: [
          Expanded(child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800))),
          if (onSeeAll != null)
            InkWell(
              onTap: onSeeAll,
              child: Text(t('See all'),
                  style: const TextStyle(color: AppColors.green, fontWeight: FontWeight.w700)),
            ),
        ]),
      );
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  const EmptyState({super.key, required this.icon, required this.message, this.actionLabel, this.onAction});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 64, color: AppColors.green.withOpacity(.35)),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted, fontSize: 15)),
            if (actionLabel != null) ...[
              const SizedBox(height: 16),
              SizedBox(width: 200, child: ElevatedButton(onPressed: onAction, child: Text(actionLabel!))),
            ],
          ]),
        ),
      );
}

class ErrorState extends StatelessWidget {
  final Object error;
  final VoidCallback? onRetry;
  const ErrorState({super.key, required this.error, this.onRetry});
  @override
  Widget build(BuildContext context) => EmptyState(
        icon: Icons.wifi_off_rounded,
        message: t('Something went wrong. Please try again.'),
        actionLabel: onRetry == null ? null : t('Retry'),
        onAction: onRetry,
      );
}

class Loading extends StatelessWidget {
  const Loading({super.key});
  @override
  Widget build(BuildContext context) =>
      const Center(child: CircularProgressIndicator(color: AppColors.green));
}

class QtyStepper extends StatelessWidget {
  final int qty;
  final ValueChanged<int> onChanged;
  const QtyStepper({super.key, required this.qty, required this.onChanged});
  @override
  Widget build(BuildContext context) {
    Widget btn(IconData i, VoidCallback f) => InkWell(
          onTap: f,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: AppColors.greenLight,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(i, size: 18, color: AppColors.green),
          ),
        );
    return Row(mainAxisSize: MainAxisSize.min, children: [
      btn(Icons.remove, () => onChanged(qty - 1)),
      SizedBox(
        width: 34,
        child: Text(num2(qty),
            textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
      ),
      btn(Icons.add, () => onChanged(qty + 1)),
    ]);
  }
}

class Pill extends StatelessWidget {
  final String text;
  final Color color;
  const Pill(this.text, {super.key, this.color = AppColors.green});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: color.withOpacity(.12), borderRadius: BorderRadius.circular(20)),
        child: Text(text, style: TextStyle(color: color, fontSize: 11.5, fontWeight: FontWeight.w700)),
      );
}

class CardBox extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  const CardBox({super.key, required this.child, this.padding = const EdgeInsets.all(12), this.onTap});
  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE6ECE7)),
            ),
            child: child,
          ),
        ),
      );
}

class PriceText extends StatelessWidget {
  final double price, oldPrice;
  final double size;
  const PriceText(this.price, {super.key, this.oldPrice = 0, this.size = 16});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Text(money(price),
            style: TextStyle(fontSize: size, fontWeight: FontWeight.w800, color: AppColors.green)),
        if (oldPrice > price) ...[
          const SizedBox(width: 6),
          Text(money(oldPrice),
              style: TextStyle(
                  fontSize: size * .75,
                  color: AppColors.muted,
                  decoration: TextDecoration.lineThrough)),
        ],
      ]);
}

/// Bangla / English text field with validator, used across forms.
class Field extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final IconData? icon;
  final bool obscure;
  final TextInputType? keyboard;
  final String? Function(String?)? validator;
  final int maxLines;
  final TextInputAction? action;
  final int? maxLength;
  final Widget? suffix;
  const Field({
    super.key,
    required this.controller,
    required this.label,
    this.icon,
    this.obscure = false,
    this.keyboard,
    this.validator,
    this.maxLines = 1,
    this.action,
    this.maxLength,
    this.suffix,
  });
  @override
  Widget build(BuildContext context) => TextFormField(
        controller: controller,
        obscureText: obscure,
        keyboardType: keyboard,
        validator: validator,
        maxLines: obscure ? 1 : maxLines,
        textInputAction: action,
        maxLength: maxLength,
        decoration: InputDecoration(
          labelText: label,
          counterText: '',
          prefixIcon: icon == null ? null : Icon(icon, color: AppColors.muted),
          suffixIcon: suffix,
        ),
      );
}

String? requiredValidator(String? v) =>
    (v == null || v.trim().isEmpty) ? t('This field is required') : null;

/// Logo mark (drawn with widgets, no asset needed).
class LogoMark extends ConsumerWidget {
  final double size;
  const LogoMark({super.key, this.size = 72});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Logo set by the admin (Settings > App logo URL); falls back to the built-in mark.
    final url = ref.watch(settingsProvider).valueOrNull?.appLogoUrl ?? '';
    if (url.startsWith('http')) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(size * .28),
        child: Image.network(
          url,
          width: size,
          height: size,
          fit: BoxFit.cover,
          webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
          errorBuilder: (_, __, ___) => _default(),
        ),
      );
    }
    return _default();
  }

  Widget _default() => Image.asset(
        'assets/logo.png',
        width: size,
        height: size,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: AppColors.green,
            borderRadius: BorderRadius.circular(size * .28),
          ),
          child: Icon(Icons.shopping_bag_rounded, color: Colors.white, size: size * .58),
        ),
      );
}

class BrandTitle extends StatelessWidget {
  final double size;
  const BrandTitle({super.key, this.size = 28});
  @override
  Widget build(BuildContext context) => RichText(
        text: TextSpan(
          style: TextStyle(fontSize: size, fontWeight: FontWeight.w900, height: 1.1),
          children: [
            TextSpan(text: appLang.value == 'bn' ? 'সখিপুর ' : 'Sakhipur ',
                style: const TextStyle(color: AppColors.green)),
            TextSpan(text: appLang.value == 'bn' ? 'মার্ট' : 'Mart',
                style: const TextStyle(color: AppColors.orange)),
          ],
        ),
      );
}
