import 'package:bmp_app/core/storage/cookies.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../helpers/harness.dart';

void main() {
  setUpAll(setUpHarness);
  setUp(resetHarness);

  test('set lower-cases ordinary values and persists them to prefs', () async {
    Cookies.set('location_name', 'Bangalore');
    expect(Cookies.get('location_name'), 'bangalore');
    expect(Cookies.prefs.getString('cookie:location_name'), 'bangalore');
  });

  test('the access token keeps its case and goes to secure storage only', () async {
    Cookies.set('accessToken', 'AbC.Def');
    expect(Cookies.get('accessToken'), 'AbC.Def');
    await Future<void>.delayed(Duration.zero);
    expect(secureStore['accessToken'], 'AbC.Def');
    expect(Cookies.prefs.getString('cookie:accessToken'), isNull);
  });

  test('remove clears memory, prefs and secure storage', () async {
    Cookies.set('language_name', 'hindi');
    Cookies.set('accessToken', 'T');
    await Future<void>.delayed(Duration.zero);
    Cookies.remove('language_name');
    Cookies.remove('accessToken');
    await Future<void>.delayed(Duration.zero);
    expect(Cookies.get('language_name'), isNull);
    expect(Cookies.prefs.getString('cookie:language_name'), isNull);
    expect(Cookies.get('accessToken'), isNull);
    expect(secureStore.containsKey('accessToken'), isFalse);
  });

  test('init restores cookie: prefs and the secure token, ignoring other keys', () async {
    SharedPreferences.setMockInitialValues({'cookie:location_name': 'pune', 'muid': 'm', 'cookie:x': 'y'});
    secureStore['accessToken'] = 'tok';
    await Cookies.init();
    expect(Cookies.get('location_name'), 'pune');
    expect(Cookies.get('x'), 'y');
    expect(Cookies.get('muid'), isNull);
    expect(Cookies.get('accessToken'), 'tok');
    secureStore.clear();
  });

  test('get of an unknown key is null', () => expect(Cookies.get('nope'), isNull));
}
