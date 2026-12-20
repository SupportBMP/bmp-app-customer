import 'dart:io';

import 'package:bmp_app/core/api/api_client.dart';
import 'package:bmp_app/core/api/bmp_api.dart';
import 'package:bmp_app/core/api/client_identity.dart';
import 'package:bmp_app/core/config.dart';
import 'package:bmp_app/core/state/app_state.dart';
import 'package:bmp_app/core/storage/cookies.dart';
import 'package:bmp_app/features/festival/festival_state.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/fake_http.dart';
import '../../helpers/harness.dart';

const names = ['X-App-Platform', 'X-App-Build', 'X-Device-Id'];

/// The pattern BMP_BE's client-platform.utils.ts accepts.
final backendDeviceId = RegExp(r'^[A-Za-z0-9_-]{8,128}$');

void setBuild(String build) => PackageInfo.setMockInitialValues(
      appName: 'BookMyPooja',
      packageName: 'com.bookmypooja.app',
      version: '1.0.8',
      buildNumber: build,
      buildSignature: '',
    );

/// What a fresh app process does: drop everything in memory, read the disk.
Future<void> restartApp() async {
  SharedPreferences.resetStatic();
  await Cookies.init();
}

Future<String> sentDeviceId() async {
  await BmpApi.footer();
  return FakeApi.last.headers['X-Device-Id'] as String;
}

void main() {
  // The app's own interceptors run first here, so headers are visible.
  setUpAll(() => setUpHarness(fakeApiFirst: false));
  setUp(() async {
    await resetHarness();
    setBuild('7');
    FakeHttpOverrides.requests.clear();
  });
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('every coupon, order and login call carries all three headers', () async {
    await BmpApi.applyCouponToCart('C', {});
    await BmpApi.removeCouponFromCart('C', {});
    await BmpApi.validateCoupon({});
    await BmpApi.createPaymentOrder(receipt: '', cartId: 'C', type: 'full', amount: 1);
    await BmpApi.createRemainingPaymentOrder('R');
    await BmpApi.verifyPhoneOtp('+91-9', '1', null);
    await BmpApi.verifyEmailOtp('a@b.c', '1', null);
    await BmpApi.guestLogin();
    await BmpApi.userDetails('T');
    await BmpApi.updateCart('C', {});
    await BmpApi.postGlobalLeadCapture({});
    expect(FakeApi.calls, hasLength(11));
    for (final c in FakeApi.calls) {
      expect(c.headers['X-App-Platform'], 'android', reason: '$c');
      expect(c.headers['X-App-Build'], '7', reason: '$c');
      expect(c.headers['X-Device-Id'], matches(backendDeviceId), reason: '$c');
      expect(c.headers['X-Client-Type'], 'website', reason: '$c');
    }
  });

  test('the platform is the device the app runs on', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await BmpApi.footer();
    expect(FakeApi.last.headers['X-App-Platform'], 'ios');
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    expect(await ClientIdentity.headers(), isEmpty);
  });

  test('a build number that is not digits is left out', () async {
    setBuild('1.0.8');
    final h = await ClientIdentity.headers();
    expect(h.keys, ['X-App-Platform', 'X-Device-Id']);
  });

  test('calls outside the shared client carry the headers too', () async {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    await c.read(festivalExperienceProvider(const FxKey('home')).future);
    await c.read(festivalLandingProvider('diwali').future);
    await BmpApi.footer(); // also fetches a session token
    for (final path in ['/festival-experience/resolve', '/festival-experience/landing/diwali', '/auth/session/init']) {
      final request = FakeHttpOverrides.requests.firstWhere((r) => r.uri.path == path);
      for (final n in names) {
        expect(request.headers.value(n), isNotEmpty, reason: '$path $n');
      }
      expect(request.headers.value('X-Device-Id'), ClientIdentity.deviceId);
    }
  });

  group('third parties never get the headers', () {
    for (final url in [
      'https://api.razorpay.com/v1/orders',
      'https://abc.api.sanity.io/v1/data/query',
      'https://api.postalpincode.in/pincode/560038',
      'https://maps.googleapis.com/maps/api/geocode/json',
      'https://api.bookmypoojaonline.com.evil.test/orders',
      'https://example.com/?next=https://api.bookmypoojaonline.com/',
      'http://api.bookmypoojaonline.com/orders',
    ]) {
      test(url, () async {
        await ApiClient.instance.get(url);
        await backendDio().get<Object>(url);
        expect(FakeApi.last.headers.keys.map((k) => k.toLowerCase()), isNot(anyElement(startsWith('x-app-'))));
        expect(FakeApi.last.headers.containsKey('X-Device-Id'), isFalse);
        final raw = FakeHttpOverrides.requests.lastWhere((r) => r.uri.toString() == url);
        for (final n in names) {
          expect(raw.headers.value(n), isNull);
        }
      });
    }

    test('nor does the website relay', () async {
      await BmpApi.sendPhoneOtp('+91-9');
      expect(FakeApi.last.uri.toString(), startsWith(AppConfig.siteUrl));
      expect(FakeApi.last.headers.containsKey('X-Device-Id'), isFalse);
    });
  });

  test('no file builds its own Dio for the backend', () {
    // address_widgets calls only Google and postalpincode.in.
    const allowed = ['lib/core/api/client_identity.dart', 'lib/features/address/address_widgets.dart'];
    final offenders = [
      for (final f in Directory('lib').listSync(recursive: true).whereType<File>())
        if (f.path.endsWith('.dart') && !allowed.contains(f.path))
          if (RegExp(r'\bDio\(').hasMatch(f.readAsStringSync())) f.path,
    ];
    expect(offenders, isEmpty, reason: 'use ApiClient or backendDio()');
  });

  group('device ID', () {
    test('parallel first-launch requests share one ID', () async {
      expect(Cookies.prefs.getString(ClientIdentity.deviceIdKey), isNull);
      await Future.wait([for (var i = 0; i < 8; i++) BmpApi.footer()]);
      expect(FakeApi.calls, hasLength(8));
      expect(FakeApi.calls.map((c) => c.headers['X-Device-Id']).toSet(), hasLength(1));
    });

    test('stays the same after a restart', () async {
      final before = await sentDeviceId();
      await restartApp();
      expect(await sentDeviceId(), before);
    });

    test('stays the same after logout, a restart and another login', () async {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(authProvider.notifier).setToken('first');
      final before = await sentDeviceId();
      c.read(authProvider.notifier).logout();
      expect(Cookies.get('accessToken'), isNull);
      expect(await sentDeviceId(), before);
      await restartApp();
      c.read(authProvider.notifier).setToken('second');
      expect(await sentDeviceId(), before);
    });

    test('a stored ID the backend would reject is replaced', () async {
      await Cookies.prefs.setString(ClientIdentity.deviceIdKey, 'bad id!');
      expect(ClientIdentity.deviceId, matches(backendDeviceId));
    });
  });
}
