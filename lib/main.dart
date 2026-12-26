import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/app_update/app_update_gate.dart';
import 'core/notifications/push_notifications.dart';
import 'core/state/app_state.dart';
import 'core/storage/cookies.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/splash_screen.dart';
import 'core/widgets/toast.dart';
import 'features/rating/rating_prompt.dart';
import 'router.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Cookies.init();
  await PushNotifications.instance.init();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const ProviderScope(child: BmpApp()));
}

class BmpApp extends ConsumerStatefulWidget {
  const BmpApp({super.key});

  @override
  ConsumerState<BmpApp> createState() => _BmpAppState();
}

class _BmpAppState extends ConsumerState<BmpApp> {
  /// Pings the router whenever sign-in state changes so its redirect re-runs
  /// (sign-in completes, logout, or an expired token).
  final _authChanges = ValueNotifier(0);
  late final GoRouter _router = buildRouter(ref, _authChanges);

  @override
  void initState() {
    super.initState();
    ref.listenManual(authProvider, (_, _) => _authChanges.value++);
    // Notification taps (incl. the one that launched the app) navigate here.
    PushNotifications.instance.attachRouter(_router);
    // Asks for a rating of the latest completed pooja on app open.
    RatingPrompt.instance.attachRouter(_router);
    // Registers / refreshes the FCM token for the signed-in user (BMP-16).
    ref.listenManual(
      authProvider,
      (_, next) => PushNotifications.instance.syncWithUser(next.value),
      fireImmediately: true,
    );
    ref.listenManual(
      authProvider,
      (_, next) => RatingPrompt.instance.onUserChanged(next.value),
      fireImmediately: true,
    );
  }

  @override
  void dispose() {
    _router.dispose();
    _authChanges.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'BookMyPooja',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      scaffoldMessengerKey: Toast.messengerKey,
      routerConfig: _router,
      builder: (context, child) => SplashOverlay(
        child: AppUpdateGate(child: child ?? const SizedBox.shrink()),
      ),
    );
  }
}
