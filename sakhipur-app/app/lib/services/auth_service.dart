import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../core/config.dart';
import '../core/i18n.dart';
import '../core/utils.dart';
import 'api.dart';
import 'notif_service.dart';

class AuthService {
  static final _auth = FirebaseAuth.instance;
  static final _db = FirebaseFirestore.instance;

  static User? get user => _auth.currentUser;

  /// Login with email OR Bangladeshi phone number plus password.
  static Future<void> login(String idField, String password) async {
    final id = idField.trim();
    try {
      if (id.contains('@')) {
        await _auth.signInWithEmailAndPassword(email: id, password: password);
      } else {
        final phone = normalizePhone(id);
        if (phone == null) throw ApiException(t('Enter a valid phone number (01XXXXXXXXX)'));
        final r = await Api.phoneLogin(phone, password);
        if ((r['token'] ?? '').isNotEmpty) {
          await _auth.signInWithCustomToken(r['token']!);
        } else if ((r['email'] ?? '').isNotEmpty) {
          await _auth.signInWithEmailAndPassword(email: r['email']!, password: password);
        } else {
          throw ApiException(appLang.value == 'bn'
              ? 'ইমেইল/ফোন বা পাসওয়ার্ড ভুল।'
              : 'Wrong email/phone or password.');
        }
      }
    } on FirebaseAuthException catch (e) {
      throw ApiException(_msg(e));
    }
    await _afterLogin();
  }

  /// After the server created the verified account, sign in with the same credentials.
  static Future<void> loginAfterRegister(String email, String password) async {
    try {
      await _auth.signInWithEmailAndPassword(email: email.trim().toLowerCase(), password: password);
    } on FirebaseAuthException catch (e) {
      throw ApiException(_msg(e));
    }
    await _afterLogin();
  }

  /// Returns true if the profile still needs a phone number.
  static Future<bool> signInWithGoogle() async {
    try {
      final UserCredential res;
      if (kIsWeb) {
        // Web: Firebase's own popup flow (no google_sign_in plugin needed).
        res = await _auth.signInWithPopup(GoogleAuthProvider());
      } else {
        final g = GoogleSignIn(serverClientId: AppConfig.googleServerClientId);
        final acc = await g.signIn();
        if (acc == null) throw ApiException(''); // cancelled
        final a = await acc.authentication;
        final cred = GoogleAuthProvider.credential(idToken: a.idToken, accessToken: a.accessToken);
        res = await _auth.signInWithCredential(cred);
      }
      final u = res.user!;
      final ref = _db.collection('users').doc(u.uid);
      var snap = await ref.get();
      if (!snap.exists) {
        try {
          await Api.googleProfile();
        } catch (_) {
          await ref.set({
          'name': u.displayName ?? '',
          'email': u.email ?? '',
          'phone': '',
          'provider': 'google',
          'role': 'customer',
          'blocked': false,
          'createdAt': FieldValue.serverTimestamp(),
          });
        }
        snap = await ref.get();
      }
      await _afterLogin();
      final phone = (snap.data()?['phone'] ?? '').toString();
      return phone.isEmpty;
    } on FirebaseAuthException catch (e) {
      throw ApiException(_msg(e));
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException(t('Something went wrong. Please try again.'));
    }
  }

  static Future<void> savePhone(String phone) async {
    final u = _auth.currentUser;
    if (u == null) return;
    await _db.collection('users').doc(u.uid).update({'phone': phone});
  }

  static Future<void> updateProfile({required String name, required String phone}) async {
    final u = _auth.currentUser;
    if (u == null) return;
    await _db.collection('users').doc(u.uid).update({'name': name, 'phone': phone});
    await u.updateDisplayName(name);
  }

  static Future<void> _afterLogin() async {
    final u = _auth.currentUser;
    if (u == null) return;
    // Admin and rider accounts must not use the customer app.
    try {
      final tr = await u.getIdTokenResult(true);
      final role = (tr.claims?['role'] ?? '').toString();
      if (role == 'admin' || role == 'rider') {
        await _auth.signOut();
        if (!kIsWeb) { try { await GoogleSignIn().signOut(); } catch (_) {} }
        throw ApiException(appLang.value == 'bn'
            ? 'এই অ্যাকাউন্ট দিয়ে কাস্টমার অ্যাপে লগইন করা যাবে না।'
            : 'This account cannot be used in the customer app.');
      }
    } on ApiException {
      rethrow;
    } catch (_) {}
    // Blocked users are signed out immediately.
    try {
      final d = await _db.collection('users').doc(u.uid).get();
      if (d.data()?['blocked'] == true) {
        await _auth.signOut();
        throw ApiException(t('Something went wrong. Please try again.'));
      }
    } on ApiException {
      rethrow;
    } catch (_) {}
    await NotifService.saveToken();
  }

  static Future<void> logout() async {
    await NotifService.removeToken();
    try {
      if (!kIsWeb) await GoogleSignIn().signOut();
    } catch (_) {}
    await _auth.signOut();
  }

  static Future<void> deleteAccount() async {
    await Api.deleteAccount();
    try {
      if (!kIsWeb) await GoogleSignIn().signOut();
    } catch (_) {}
    await _auth.signOut();
  }

  static String _msg(FirebaseAuthException e) {
    switch (e.code) {
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
      case 'invalid-email':
        return appLang.value == 'bn'
            ? 'ইমেইল/ফোন বা পাসওয়ার্ড ভুল।'
            : 'Wrong email/phone or password.';
      case 'user-disabled':
        return appLang.value == 'bn'
            ? 'এই অ্যাকাউন্টটি বন্ধ করা আছে।'
            : 'This account has been disabled.';
      case 'too-many-requests':
        return appLang.value == 'bn'
            ? 'অনেকবার চেষ্টা হয়েছে। একটু পরে আবার চেষ্টা করুন।'
            : 'Too many attempts. Try again later.';
      case 'network-request-failed':
        return t('No internet connection');
      default:
        return t('Something went wrong. Please try again.');
    }
  }
}
