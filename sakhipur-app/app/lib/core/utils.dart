import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import 'i18n.dart';
import 'theme.dart';

const _bnDigits = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];

/// Convert ASCII digits to Bangla digits when the UI language is Bangla.
String digits(String s) {
  if (appLang.value != 'bn') return s;
  final b = StringBuffer();
  for (final ch in s.runes) {
    final c = String.fromCharCode(ch);
    final i = '0123456789'.indexOf(c);
    b.write(i >= 0 ? _bnDigits[i] : c);
  }
  return b.toString();
}

String money(num v) {
  final isInt = v == v.roundToDouble();
  final s = isInt ? v.toInt().toString() : v.toStringAsFixed(2);
  return digits('৳$s');
}

String num2(num v) => digits(v.toString());

String formatDate(DateTime d) =>
    digits(DateFormat('dd MMM yyyy, hh:mm a').format(d.toLocal()));

double toDouble(dynamic v, [double d = 0]) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v) ?? d;
  return d;
}

int toInt(dynamic v, [int d = 0]) {
  if (v is num) return v.toInt();
  if (v is String) return int.tryParse(v) ?? d;
  return d;
}

DateTime? toDate(dynamic v) {
  if (v == null) return null;
  try {
    // Firestore Timestamp has toDate()
    return (v as dynamic).toDate() as DateTime;
  } catch (_) {
    if (v is String) return DateTime.tryParse(v);
    return null;
  }
}

bool isValidEmail(String s) =>
    RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s.trim());

/// Bangladesh mobile number: 01XXXXXXXXX (also accepts +880 / 880 prefix).
String? normalizePhone(String raw) {
  var s = raw.replaceAll(RegExp(r'[\s\-]'), '');
  if (s.startsWith('+880')) s = '0${s.substring(4)}';
  if (s.startsWith('880') && s.length == 13) s = '0${s.substring(3)}';
  return RegExp(r'^01[3-9]\d{8}$').hasMatch(s) ? s : null;
}

void toast(BuildContext context, String msg, {bool error = false}) {
  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(
    content: Text(msg),
    behavior: SnackBarBehavior.floating,
    backgroundColor: error ? AppColors.red : AppColors.greenDark,
  ));
}

Future<void> callPhone(String phone) async {
  final uri = Uri(scheme: 'tel', path: phone);
  await launchUrl(uri);
}

Future<void> openUrl(String url) async {
  final u = Uri.tryParse(url.trim());
  if (u == null || !(u.scheme == 'https' || u.scheme == 'http')) return;
  try {
    await launchUrl(u, mode: LaunchMode.externalApplication);
  } catch (_) {}
}

Future<void> openWhatsApp(String phone) async {
  var p = phone.replaceAll(RegExp(r'[^0-9]'), '');
  if (p.startsWith('0')) p = '88$p';
  await launchUrl(Uri.parse('https://wa.me/$p'), mode: LaunchMode.externalApplication);
}

Future<bool> confirm(BuildContext context, String message) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(t('No'))),
        TextButton(onPressed: () => Navigator.pop(c, true), child: Text(t('Yes'))),
      ],
    ),
  );
  return r ?? false;
}
