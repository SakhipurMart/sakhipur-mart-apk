import 'dart:math';

import 'package:flutter/foundation.dart' show kIsWeb;

import 'package:shared_preferences/shared_preferences.dart';

import '../core/config.dart';
import 'api.dart';

/// Anonymous "app opened" counter for the admin App Stats page.
/// One random id per install; no personal data is sent.
class StatsService {
  static const _kId = 'device_id';
  static const _kLast = 'stats_last_ping';
  static String get version => '1.0.${AppConfig.buildCode}';

  static Future<String> _deviceId(SharedPreferences p) async {
    var id = p.getString(_kId);
    if (id == null || id.length < 16) {
      final r = Random.secure();
      const chars = 'abcdefghijklmnopqrstuvwxyz0123456789';
      id = List.generate(32, (_) => chars[r.nextInt(chars.length)]).join();
      await p.setString(_kId, id);
    }
    return id;
  }

  /// Call on app start and after login. Throttled to once per 30 minutes unless [force].
  static Future<void> ping({bool force = false, bool signedIn = false}) async {
    try {
      final p = await SharedPreferences.getInstance();
      final now = DateTime.now().millisecondsSinceEpoch;
      final last = p.getInt(_kLast) ?? 0;
      if (!force && now - last < 30 * 60 * 1000) return;
      await p.setInt(_kLast, now);
      final id = await _deviceId(p);
      await Api.post('/api/stats/ping', {'deviceId': id, 'app': 'customer', 'version': version, 'platform': kIsWeb ? 'web' : 'android'},
          auth: signedIn);
    } catch (_) {}
  }
}
