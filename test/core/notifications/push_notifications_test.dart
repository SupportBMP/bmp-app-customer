import 'package:bmp_app/core/notifications/push_notifications.dart';
import 'package:bmp_app/core/storage/cookies.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import '../../helpers/harness.dart';

/// Firebase has no platform implementation in tests, which is exactly the
/// "build without google-services.json" case: push must switch itself off
/// and every call must be a harmless no-op.
void main() {
  setUpAll(setUpHarness);
  setUp(resetHarness);

  final push = PushNotifications.instance;

  test('init disables push when Firebase is unavailable', () async {
    await push.init();
    expect(push.enabled, isFalse);
  });

  test('androidToken is null while disabled', () async {
    expect(await push.androidToken(), isNull);
  });

  test('syncWithUser is a no-op for any user while disabled', () async {
    Cookies.set('accessToken', 't');
    await push.syncWithUser(null);
    await push.syncWithUser(const {});
    await push.syncWithUser({'userType': 3});
    await push.syncWithUser({'userType': 1});
    expect(FakeApi.calls, isEmpty);
  });

  test('unregister makes no API call while disabled', () async {
    await push.unregister('t');
    await push.unregister(null);
    expect(FakeApi.calls, isEmpty);
  });

  testWidgets('attachRouter accepts the app router', (tester) async {
    final router = GoRouter(routes: [GoRoute(path: '/', builder: (_, _) => const SizedBox())]);
    addTearDown(router.dispose);
    push.attachRouter(router);
    await tester.pump();
  });

  test('the background handler is a top-level entry point', () {
    expect(firebaseMessagingBackgroundHandler, isA<Function>());
  });
}
