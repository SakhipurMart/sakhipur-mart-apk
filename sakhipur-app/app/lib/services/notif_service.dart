import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

/// Registers the device's FCM token under users/{uid}/tokens/{token} so the
/// server can send order updates. Also subscribes to the "all" topic for offers.
class NotifService {
  static String? _token;

  /// Web push needs a VAPID key (Firebase Console > Project settings > Cloud Messaging >
  /// Web Push certificates). Build with --dart-define=WEB_VAPID_KEY=... to enable it on the web.
  static const _vapid = String.fromEnvironment('WEB_VAPID_KEY');

  static Future<void> init() async {
    if (kIsWeb && _vapid.isEmpty) return; // web push not configured -> skip silently
    final m = FirebaseMessaging.instance;
    try {
      await m.requestPermission();
      if (!kIsWeb) await m.subscribeToTopic('all'); // topics are not supported by the web SDK
      _token = await m.getToken(vapidKey: kIsWeb ? _vapid : null);
      await saveToken();
      m.onTokenRefresh.listen((t) {
        _token = t;
        saveToken();
      });
    } catch (_) {
      // Notifications are optional; never crash the app.
    }
  }

  static Future<void> saveToken() async {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null || _token == null) return;
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(u.uid)
          .collection('tokens')
          .doc(_token)
          .set({'token': _token, 'platform': kIsWeb ? 'web' : 'android', 'updatedAt': FieldValue.serverTimestamp()});
    } catch (_) {}
  }

  /// Call before sign-out so the old account stops receiving pushes on this phone.
  static Future<void> removeToken() async {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null || _token == null) return;
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(u.uid)
          .collection('tokens')
          .doc(_token)
          .delete();
    } catch (_) {}
  }
}
