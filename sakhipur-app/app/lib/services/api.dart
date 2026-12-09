import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import '../core/config.dart';
import '../core/i18n.dart';

class ApiException implements Exception {
  final String message;
  final int status;
  ApiException(this.message, [this.status = 0]);
  @override
  String toString() => message;
}

/// Thin client for the serverless API (hosted with the admin panel).
/// Server decides all prices; the app only sends product ids and quantities.
class Api {
  static Uri _u(String path) => Uri.parse('${AppConfig.apiBaseUrl}$path');

  static Future<Map<String, dynamic>> post(
    String path,
    Map<String, dynamic> body, {
    bool auth = false,
  }) async {
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (auth) {
      String? token;
      try {
        token = await FirebaseAuth.instance.currentUser?.getIdToken();
      } catch (_) {
        throw ApiException(t('No internet connection'));
      }
      if (token == null) {
        throw ApiException(appLang.value == 'bn' ? 'আবার লগইন করুন।' : 'Please log in again.', 401);
      }
      headers['Authorization'] = 'Bearer $token';
    }
    // The free Suga server falls asleep when idle: the first request can get a 502/503 page while it wakes up.
    // Those answers never reach our code, so retrying is safe (even for placing an order).
    const waits = [Duration(seconds: 4), Duration(seconds: 8)];
    for (var attempt = 0; ; attempt++) {
      try {
        final res = await http
            .post(_u(path), headers: headers, body: jsonEncode(body))
            .timeout(const Duration(seconds: 30));
        if ((res.statusCode == 502 || res.statusCode == 503) && attempt < waits.length) {
          await Future.delayed(waits[attempt]);
          continue;
        }
        Map<String, dynamic> data = {};
        try {
          final d = jsonDecode(utf8.decode(res.bodyBytes));
          if (d is Map<String, dynamic>) data = d;
        } catch (_) {}
        if (res.statusCode >= 200 && res.statusCode < 300) return data;
        final bn = (data['messageBn'] ?? '').toString();
        final en = (data['message'] ?? '').toString();
        var msg = appLang.value == 'bn' && bn.isNotEmpty ? bn : en;
        if (msg.isEmpty) {
          // No JSON message from our server: show the HTTP code so the cause can be found quickly.
          msg = appLang.value == 'bn'
              ? 'সার্ভারে সমস্যা (${res.statusCode})। একটু পরে আবার চেষ্টা করুন।'
              : 'Server problem (${res.statusCode}). Please try again in a moment.';
        }
        throw ApiException(msg, res.statusCode);
      } on ApiException {
        rethrow;
      } catch (_) {
        throw ApiException(t('No internet connection'));
      }
    }
  }

  // ---- OTP / auth ----
  static Future<void> sendOtp(String email, String purpose) =>
      post('/api/auth/otp/send', {'email': email.trim().toLowerCase(), 'purpose': purpose});

  static Future<void> register({
    required String name,
    required String phone,
    required String email,
    required String password,
    required String code,
  }) =>
      post('/api/auth/register', {
        'name': name.trim(),
        'phone': phone,
        'email': email.trim().toLowerCase(),
        'password': password,
        'code': code,
      });

  /// Phone + password login. Preferred: server returns a custom token (email never revealed).
  /// Falls back to the older `/api/auth/resolve` (phone -> email) if the server has no phone-login yet.
  /// Returns {'token': ...} or {'email': ...}.
  static Future<Map<String, String>> phoneLogin(String phone, String password) async {
    try {
      final r = await post('/api/auth/phone-login', {'phone': phone, 'password': password});
      return {'token': (r['token'] ?? '').toString()};
    } on ApiException catch (e) {
      if (e.status != 404) rethrow;
    }
    final r = await post('/api/auth/resolve', {'phone': phone});
    return {'email': (r['email'] ?? '').toString()};
  }

  /// Creates users/{uid} for a first-time Google sign-in (Firestore rules forbid client creates).
  static Future<void> googleProfile() => post('/api/auth/google-profile', {}, auth: true);

  static Future<void> resetPassword(String email, String code, String newPassword) =>
      post('/api/auth/reset-password', {
        'email': email.trim().toLowerCase(),
        'code': code,
        'newPassword': newPassword,
      });

  // ---- orders ----
  static Future<Map<String, dynamic>> validateCoupon(
          String code, List<Map<String, dynamic>> items) =>
      post('/api/orders/coupons/validate', {'code': code, 'items': items}, auth: true);

  static Future<Map<String, dynamic>> placeOrder(Map<String, dynamic> payload) =>
      post('/api/orders/place', payload, auth: true);

  static Future<void> cancelOrder(String orderId) =>
      post('/api/orders/cancel', {'orderId': orderId}, auth: true);

  static Future<void> reviewOrder(String orderId, int rating, String comment) =>
      post('/api/orders/review', {'orderId': orderId, 'rating': rating, 'comment': comment}, auth: true);

  static Future<void> deleteAccount() => post('/api/auth/delete-account', {}, auth: true);
}
