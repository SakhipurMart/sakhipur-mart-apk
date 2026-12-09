import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/config.dart';
import 'firebase_options.dart';
import 'core/i18n.dart';
import 'core/theme.dart';
import 'providers.dart';
import 'screens/auth/auth_screens.dart';
import 'screens/shell.dart';
import 'screens/splash.dart';
import 'services/notif_service.dart';
import 'services/stats_service.dart';

@pragma('vm:entry-point')
Future<void> _bgHandler(RemoteMessage message) async {
  await Firebase.initializeApp(options: AppFirebase.current);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: AppFirebase.current);
  if (!kIsWeb) FirebaseMessaging.onBackgroundMessage(_bgHandler);
  await loadLang();
  runApp(const ProviderScope(child: SakhipurMartApp()));
}

class SakhipurMartApp extends StatelessWidget {
  const SakhipurMartApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: appLang,
      builder: (_, lang, __) => MaterialApp(
        title: AppConfig.appName,
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        // Rebuild the whole tree when language changes.
        key: ValueKey(lang),
        // On the web, keep the phone-style layout centred instead of stretching it.
        builder: (context, child) {
          if (!kIsWeb || child == null) return child ?? const SizedBox.shrink();
          return ColoredBox(
            color: const Color(0xFFE9EFEA),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: ClipRect(child: child),
              ),
            ),
          );
        },
        home: const _Gate(),
      ),
    );
  }
}

class _Gate extends ConsumerStatefulWidget {
  const _Gate();
  @override
  ConsumerState<_Gate> createState() => _GateState();
}

class _GateState extends ConsumerState<_Gate> {
  bool _minSplash = true;
  bool _pinged = false;

  @override
  void initState() {
    super.initState();
    NotifService.init();
    Future.delayed(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _minSplash = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authStateProvider);
    if (_minSplash || auth.isLoading) return const SplashScreen();
    final user = auth.valueOrNull;
    // Count this app open (and mark the install as logged-in once the user signs in).
    ref.listen(authStateProvider, (prev, next) {
      final u = next.valueOrNull;
      final wasIn = prev?.valueOrNull != null;
      if (u != null && !wasIn) {
        StatsService.ping(force: true, signedIn: true);
      }
    });
    if (!_pinged && !auth.isLoading) {
      _pinged = true;
      StatsService.ping(signedIn: user != null);
    }
    if (user == null) return const LoginScreen();
    return const Shell();
  }
}
