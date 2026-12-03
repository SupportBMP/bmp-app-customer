import 'dart:async';
import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:uuid/uuid.dart';

import '../api/bmp_api.dart';
import '../storage/cookies.dart';
import '../utils/json.dart';
import '../utils/launch.dart';
import '../widgets/toast.dart';
import 'notification_inbox.dart';

/// Runs in its own isolate when a message arrives while the app is in the
/// background or terminated. Messages with a `notification` block are drawn
/// by the OS itself (heads-up, on the high-importance `bmp_updates` channel
/// created in BmpApplication.kt); here we only add it to the bell's list.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await Firebase.initializeApp();
  await NotificationInbox.recordInBackground(message);
}

/// FCM device token lifecycle for Android and iOS (BMP-16).
///
/// * [init] once at startup: Firebase + refresh listener. If the Firebase
///   config files are missing it logs and stays off instead of crashing.
/// * [syncWithUser] whenever the signed-in user changes: asks for permission
///   and registers the token with BMP_BE (`POST /device-tokens`) for real,
///   signed-in users (not guests).
/// * [unregister] on logout, *before* the access token is dropped:
///   `DELETE /device-tokens`, then the token is deleted on the device so the
///   next account to sign in gets a fresh one.
///
/// * [attachRouter] once the router exists: notification taps (background
///   and terminated) open `data.route`; messages arriving while the app is
///   open show a tappable in-app banner (iOS shows the system banner).
///   Every message also goes into [NotificationInbox] (the header's bell).
///
/// Android stores the token on the user as `androidDeviceToken`: sent with
/// the OTP login, filled in on app start when empty, updated on refresh.
/// iOS registers through `POST /device-tokens`.
///
/// The backend upserts by token, so registering twice never duplicates.
class PushNotifications {
  PushNotifications._();

  static final PushNotifications instance = PushNotifications._();

  static const _installIdKey = 'pushInstallId';

  bool _enabled = false;
  GoRouter? _router;
  String? _pendingLink;
  AppLifecycleListener? _lifecycle;
  bool _signedIn = false;

  /// FCM token + access token last registered, to skip identical calls.
  String? _registeredToken;
  String? _registeredWith;
  Future<void>? _pending;

  bool get enabled => _enabled;

  FirebaseMessaging get _messaging => FirebaseMessaging.instance;

  Future<void> init() async {
    // The bell's list works even when Firebase is off (it stays empty).
    await NotificationInbox.instance.reload();
    // Messages that arrived while in the background were written to the
    // inbox file by the background isolate.
    _lifecycle ??= AppLifecycleListener(onResume: NotificationInbox.instance.reload);
    try {
      await Firebase.initializeApp();
    } catch (e) {
      // No google-services.json / GoogleService-Info.plist in this build.
      debugPrint('[push] disabled, Firebase is not configured: $e');
      return;
    }
    _enabled = true;
    FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
    _messaging.onTokenRefresh.listen((token) {
      if (!_signedIn) return;
      if (_isAndroid) {
        _saveAndroidDeviceToken(token);
      } else {
        _register(token);
      }
    });

    // iOS: show the system banner for messages that arrive in the foreground.
    try {
      await _messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );
    } catch (e) {
      debugPrint('[push] foreground presentation options failed: $e');
    }
    FirebaseMessaging.onMessage.listen(_onForegroundMessage);
    // Tapped while the app was in the background.
    FirebaseMessaging.onMessageOpenedApp.listen(_openMessage);
    // Tapped while the app was terminated: opened once the router is attached.
    try {
      final initial = await _messaging.getInitialMessage();
      if (initial != null) _openMessage(initial);
    } catch (e) {
      debugPrint('[push] getInitialMessage failed: $e');
    }
  }

  void attachRouter(GoRouter router) {
    _router = router;
    final pending = _pendingLink;
    _pendingLink = null;
    if (pending != null) {
      // After the first frame, so the initial route is in place to go back to.
      WidgetsBinding.instance.addPostFrameCallback((_) => openRoute(pending));
    }
  }

  void _onForegroundMessage(RemoteMessage message) {
    final item = InboxNotification.fromMessage(message);
    if (item == null) return;
    NotificationInbox.instance.add(item);
    // iOS already shows the system banner (presentation options above).
    if (!kIsWeb && Platform.isIOS) return;
    final route = item.route;
    Toast.notification(
      item.title,
      item.body,
      onOpen: () {
        NotificationInbox.instance.markRead(item.id);
        if (route != null) openRoute(route);
      },
    );
  }

  /// A tap on the system notification (app in background or killed).
  void _openMessage(RemoteMessage message) {
    final item = InboxNotification.fromMessage(message, read: true);
    if (item != null) NotificationInbox.instance.add(item);
    final route = InboxNotification.routeOf(message.data);
    if (route != null) openRoute(route);
  }

  /// Same rules as `goHref`: site paths and bookmypoojaonline.com URLs open
  /// in the app, other URLs open externally. Before the router exists the
  /// link is kept and opened by [attachRouter].
  void openRoute(String link) {
    if (link.startsWith('http')) {
      final uri = Uri.tryParse(link);
      final host = uri?.host ?? '';
      if (host == 'bookmypoojaonline.com' || host == 'www.bookmypoojaonline.com') {
        final path = uri!.path.isEmpty ? '/' : uri.path;
        final query = uri.hasQuery ? '?${uri.query}' : '';
        _push('$path$query');
        return;
      }
      openExternal(link);
      return;
    }
    _push(link.startsWith('/') ? link : '/$link');
  }

  void _push(String path) {
    final router = _router;
    if (router == null) {
      _pendingLink = path;
      return;
    }
    // Opening the same page again (e.g. a second update for the order on
    // screen) replaces it so it reloads instead of stacking duplicates.
    String? current;
    try {
      current = router.state.uri.toString();
    } catch (_) {}
    if (current == path) {
      router.pushReplacement(path);
    } else {
      router.push(path);
    }
  }

  /// [user] is `authProvider`'s value: null when signed out, `{}` when the
  /// profile could not be loaded (offline), `userType == 3` for guests.
  Future<void> syncWithUser(Json? user) async {
    final accessToken = Cookies.get('accessToken');
    _signedIn = user != null &&
        user.isNotEmpty &&
        intOf(user['userType']) != 3 &&
        accessToken != null &&
        accessToken.isNotEmpty;
    if (!_enabled || !_signedIn) return;
    // One sync at a time; the auth provider can emit twice around sign-in.
    _pending ??= (_isAndroid ? _syncAndroid(user!) : _syncToken())
        .whenComplete(() => _pending = null);
    await _pending;
  }

  bool get _isAndroid => !kIsWeb && Platform.isAndroid;

  /// This phone's FCM token on Android (null elsewhere, or if Firebase is
  /// off). Sent with `/auth/otp/verify` so the login saves it on the user.
  Future<String?> androidToken() async {
    if (!_enabled || !_isAndroid) return null;
    try {
      final token = await _messaging.getToken().timeout(const Duration(seconds: 5));
      if (kDebugMode) debugPrint('[push] FCM token: $token');
      return token;
    } catch (e) {
      debugPrint('[push] getToken failed: $e');
      return null;
    }
  }

  /// Android: login already saved the token. For users signed in before this
  /// build (or if that failed), fill `androidDeviceToken` when it is empty.
  Future<void> _syncAndroid(Json user) async {
    // Android 13+ needs the permission to *show* notifications; the token is
    // saved either way.
    try {
      await _messaging.requestPermission();
    } catch (e) {
      debugPrint('[push] requestPermission failed: $e');
    }
    final saved = str(user['androidDeviceToken']).trim();
    if (saved.isNotEmpty) {
      debugPrint('[push] androidDeviceToken already set on user');
      return;
    }
    final token = await androidToken();
    if (token != null) await _saveAndroidDeviceToken(token);
  }

  Future<void> _saveAndroidDeviceToken(String token) async {
    try {
      final res = await BmpApi.updateUser({'androidDeviceToken': token});
      debugPrint('[push] androidDeviceToken saved: ${obj(res.data)['statusCode']}');
    } catch (e) {
      debugPrint('[push] saving androidDeviceToken failed: $e');
    }
  }

  Future<void> _syncToken() async {
    try {
      final settings = await _messaging.requestPermission();
      final allowed = settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;
      if (!allowed) {
        debugPrint('[push] permission ${settings.authorizationStatus}, not registering');
        return;
      }
      final token = await _getToken();
      if (token != null) await _register(token);
    } catch (e) {
      debugPrint('[push] token sync failed: $e');
    }
  }

  /// On iOS the FCM token only exists once APNs has handed one over.
  Future<String?> _getToken() async {
    if (!kIsWeb && Platform.isIOS) {
      String? apns;
      for (var i = 0; i < 10 && apns == null; i++) {
        apns = await _messaging.getAPNSToken();
        if (apns == null) await Future<void>.delayed(const Duration(milliseconds: 500));
      }
      if (apns == null) {
        debugPrint('[push] no APNs token (simulator, or push capability missing)');
        return null;
      }
    }
    return _messaging.getToken();
  }

  Future<void> _register(String token) async {
    final accessToken = Cookies.get('accessToken');
    if (accessToken == null || accessToken.isEmpty) return;
    if (token == _registeredToken && accessToken == _registeredWith) return;
    try {
      final res = await BmpApi.registerDeviceToken({
        'token': token,
        'platform': Platform.isIOS ? 'ios' : 'android',
        'deviceId': _installId(),
        'appVersion': await _appVersion(),
      });
      if (intOf(obj(res.data)['statusCode']) == 200) {
        _registeredToken = token;
        _registeredWith = accessToken;
      } else {
        debugPrint('[push] register rejected: ${res.data}');
      }
    } catch (e) {
      // Retried on the next sign-in, app start or token refresh.
      debugPrint('[push] register failed: $e');
    }
  }

  /// Call with the access token that is about to be dropped.
  Future<void> unregister(String? accessToken) async {
    _signedIn = false;
    // The list belongs to the account that received it.
    await NotificationInbox.instance.clear();
    if (!_enabled) return;
    final token = _registeredToken;
    _registeredToken = null;
    _registeredWith = null;
    try {
      final current = token ?? await _messaging.getToken();
      if (current != null && accessToken != null && accessToken.isNotEmpty) {
        await BmpApi.removeDeviceToken(current, accessToken);
      }
    } catch (e) {
      debugPrint('[push] unregister failed: $e');
    }
    try {
      // A fresh token for whoever signs in next on this device.
      await _messaging.deleteToken();
    } catch (e) {
      debugPrint('[push] deleteToken failed: $e');
    }
  }

  String _installId() {
    var id = Cookies.prefs.getString(_installIdKey);
    if (id == null || id.isEmpty) {
      id = const Uuid().v4();
      Cookies.prefs.setString(_installIdKey, id);
    }
    return id;
  }

  Future<String> _appVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      return '${info.version}+${info.buildNumber}';
    } catch (_) {
      return '';
    }
  }
}
