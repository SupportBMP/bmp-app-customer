import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:uuid/uuid.dart';

import '../config.dart';
import '../storage/cookies.dart';

/// Tells BMP_BE which app is calling, so Android-only / iOS-only coupons and
/// per-device limits work. Read there by `client-platform.utils.ts`; without
/// `X-App-Platform` the backend treats the caller as the website.
class ClientIdentity {
  ClientIdentity._();

  /// Not a `cookie:` key and not tied to the account: logout must keep it.
  static const deviceIdKey = 'device_id';

  static final _validDeviceId = RegExp(r'^[A-Za-z0-9_-]{8,128}$');
  static final _validBuild = RegExp(r'^\d{1,9}$');
  static final _api = Uri.parse(AppConfig.apiHost);

  /// Random ID made once per install. Synchronous on purpose: prefs updates
  /// its memory copy at once, so parallel first-launch calls share one ID.
  static String get deviceId {
    var id = Cookies.prefs.getString(deviceIdKey);
    if (id == null || !_validDeviceId.hasMatch(id)) {
      id = const Uuid().v4();
      Cookies.prefs.setString(deviceIdKey, id);
    }
    return id;
  }

  /// Null where the app isn't released (web, desktop builds).
  static String? get platform => switch (defaultTargetPlatform) {
        TargetPlatform.android => 'android',
        TargetPlatform.iOS => 'ios',
        _ => null,
      };

  static Future<String?> _build() async {
    try {
      final build = (await PackageInfo.fromPlatform()).buildNumber;
      return _validBuild.hasMatch(build) ? build : null;
    } catch (_) {
      return null;
    }
  }

  /// Whether [uri] is on BMP_BE. Third parties must never get the headers.
  static bool isBackend(Uri uri) => uri.scheme == _api.scheme && uri.host == _api.host && uri.port == _api.port;

  static Future<Map<String, String>> headers() async {
    final platform = ClientIdentity.platform;
    if (platform == null) return const {};
    return {
      'X-App-Platform': platform,
      'X-App-Build': ?await _build(),
      'X-Device-Id': deviceId,
    };
  }
}

/// Adds [ClientIdentity.headers] to BMP_BE requests only.
class ClientIdentityInterceptor extends Interceptor {
  @override
  Future<void> onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    if (ClientIdentity.isBackend(options.uri)) {
      options.headers.addAll(await ClientIdentity.headers());
    }
    handler.next(options);
  }
}

/// A Dio for BMP_BE calls that can't go through `ApiClient` (no session token
/// or their own timeouts). Use this, never a plain `Dio()`, for the backend.
Dio backendDio([BaseOptions? options]) => Dio(options)..interceptors.add(ClientIdentityInterceptor());
