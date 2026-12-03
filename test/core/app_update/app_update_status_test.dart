import 'package:bmp_app/core/app_update/app_update_status.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/harness.dart';

void main() {
  setUpAll(setUpHarness);
  setUp(resetHarness);

  group('AppUpdateStatus.fromJson', () {
    test('reads every field', () {
      final s = AppUpdateStatus.fromJson({
        'maintenance': true,
        'maintenanceMessage': 'Back soon',
        'updateAvailable': true,
        'forceUpdate': true,
        'updateMessage': 'Please update',
        'latestVersion': '1.2.0',
        'storeUrl': 'https://play.google.com/x',
      });
      expect(s.maintenance, isTrue);
      expect(s.maintenanceMessage, 'Back soon');
      expect(s.updateAvailable, isTrue);
      expect(s.forceUpdate, isTrue);
      expect(s.updateMessage, 'Please update');
      expect(s.latestVersion, '1.2.0');
      expect(s.storeUrl, 'https://play.google.com/x');
    });

    test('anything but literal true is false; missing strings are empty', () {
      final s = AppUpdateStatus.fromJson({'maintenance': 'true', 'forceUpdate': 1, 'latestVersion': 12});
      expect(s.maintenance, isFalse);
      expect(s.forceUpdate, isFalse);
      expect(s.updateAvailable, isFalse);
      expect(s.maintenanceMessage, '');
      expect(s.updateMessage, '');
      expect(s.storeUrl, '');
      expect(s.latestVersion, '12');
    });
  });

  test('fetch never throws and is null off Android/iOS', () async {
    FakeApi.on('/pooja-global/app-config', {'forceUpdate': true});
    expect(await AppUpdateStatus.fetch(), isNull);
  });
}
