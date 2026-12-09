import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

/// Firebase config. Android keeps the google-services values inline (no Gradle plugin).
/// The web build uses the web app registered in the same Firebase project.
class AppFirebase {
  static const android = FirebaseOptions(
    apiKey: 'AIzaSyCkhiafwD_yIKQY4pcEv43Pv58vhVGx8CY',
    appId: '1:217306973161:android:62b709513a6da2efce8178',
    messagingSenderId: '217306973161',
    projectId: 'sakhipur-mart',
    storageBucket: 'sakhipur-mart.firebasestorage.app',
  );

  /// Web app (Firebase Console > Project settings > Your apps > Web). If Sign-in fails with
  /// "api-key-not-valid", paste that web app's apiKey here (or pass --dart-define=WEB_API_KEY=...).
  static const _webKey = String.fromEnvironment('WEB_API_KEY', defaultValue: 'AIzaSyCkhiafwD_yIKQY4pcEv43Pv58vhVGx8CY');
  static const web = FirebaseOptions(
    apiKey: _webKey,
    appId: '1:217306973161:web:c1867fe42d3bfca9ce8178',
    messagingSenderId: '217306973161',
    projectId: 'sakhipur-mart',
    authDomain: 'sakhipur-mart.firebaseapp.com',
    storageBucket: 'sakhipur-mart.firebasestorage.app',
  );

  static FirebaseOptions get current => kIsWeb ? web : android;
}
