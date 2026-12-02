import 'package:bmp_app/core/app_update/app_update_gate.dart';
import 'package:bmp_app/core/app_update/app_update_status.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/harness.dart';

AppUpdateStatus status({
  bool maintenance = false,
  bool force = false,
  bool available = false,
  String version = '',
}) =>
    AppUpdateStatus(
      maintenance: maintenance,
      maintenanceMessage: 'We are polishing the diyas',
      updateAvailable: available,
      forceUpdate: force,
      updateMessage: 'A better app awaits',
      latestVersion: version,
      storeUrl: 'https://play.google.com/store/apps/details?id=x',
    );

void main() {
  setUpAll(setUpHarness);
  setUp(resetHarness);
  tearDown(() => AppUpdateGate.fetchStatus = AppUpdateStatus.fetch);

  Future<void> pumpGate(WidgetTester tester, List<AppUpdateStatus?> answers) async {
    var i = 0;
    AppUpdateGate.fetchStatus = () async => answers[i < answers.length ? i++ : answers.length - 1];
    await pumpWidget(tester, const AppUpdateGate(child: Text('App content')));
    await pumpFrames(tester, frames: 10);
  }

  testWidgets('no status (offline / check failed) shows the app', (tester) async {
    await pumpGate(tester, [null]);
    expect(find.text('App content'), findsOneWidget);
    expect(find.text('Under Maintenance'), findsNothing);
    expect(find.text('Update Required'), findsNothing);
    await unmount(tester);
  });

  testWidgets('maintenance blocks with a Retry that re-checks', (tester) async {
    await pumpGate(tester, [status(maintenance: true), status()]);
    expect(find.text('Under Maintenance'), findsOneWidget);
    expect(find.text('We are polishing the diyas'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await pumpFrames(tester, frames: 15);
    expect(find.text('Under Maintenance'), findsNothing);
    await unmount(tester);
  });

  testWidgets('a failed retry keeps the block up', (tester) async {
    await pumpGate(tester, [status(maintenance: true), null]);
    await tester.tap(find.text('Retry'));
    await pumpFrames(tester, frames: 15);
    expect(find.text('Under Maintenance'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('force update blocks and opens the store', (tester) async {
    await pumpGate(tester, [status(force: true)]);
    expect(find.text('Update Required'), findsOneWidget);
    expect(find.text('A better app awaits'), findsOneWidget);
    await tester.tap(find.text('Update Now'));
    await tester.pump();
    expect(launcher.launched, ['https://play.google.com/store/apps/details?id=x']);
    await unmount(tester);
  });

  testWidgets('optional update card: Update opens the store, Later dismisses', (tester) async {
    await pumpGate(tester, [status(available: true, version: '1.2.0')]);
    expect(find.text('Update Available (v1.2.0)'), findsOneWidget);
    expect(find.text('App content'), findsOneWidget);
    await tester.tap(find.text('Update'));
    await tester.pump();
    expect(launcher.launched, hasLength(1));
    await tester.tap(find.text('Later'));
    await pumpFrames(tester);
    expect(find.textContaining('Update Available'), findsNothing);
    await unmount(tester);
  });

  testWidgets('update card without a version', (tester) async {
    await pumpGate(tester, [status(available: true)]);
    expect(find.text('Update Available'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('returning to the app re-checks when blocked', (tester) async {
    var calls = 0;
    AppUpdateGate.fetchStatus = () async {
      calls++;
      return calls == 1 ? status(force: true) : status();
    };
    await pumpWidget(tester, const AppUpdateGate(child: Text('App content')));
    await pumpFrames(tester, frames: 10);
    expect(find.text('Update Required'), findsOneWidget);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await pumpFrames(tester, frames: 15);
    expect(calls, 2);
    expect(find.text('Update Required'), findsNothing);
    await unmount(tester);
  });

  testWidgets('resuming soon after a clean check does not re-check', (tester) async {
    var calls = 0;
    AppUpdateGate.fetchStatus = () async {
      calls++;
      return status();
    };
    await pumpWidget(tester, const AppUpdateGate(child: Text('App content')));
    await pumpFrames(tester, frames: 5);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await pumpFrames(tester, frames: 5);
    expect(calls, 1);
    await unmount(tester);
  });
}
