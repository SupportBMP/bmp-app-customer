import 'dart:convert';

import 'package:bmp_app/core/state/app_state.dart';
import 'package:bmp_app/core/storage/cookies.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/harness.dart';

void main() {
  setUpAll(setUpHarness);
  setUp(resetHarness);

  group('visible locations', () {
    test('isVisibleLocation ignores case, spaces and dashes', () {
      expect(isVisibleLocation('Bangalore'), isTrue);
      expect(isVisibleLocation('bangalore'), isTrue);
      expect(isVisibleLocation('e-pooja'), isTrue);
      expect(isVisibleLocation('E Pooja'), isTrue);
      expect(isVisibleLocation('Kolkata'), isFalse);
      expect(isVisibleLocation(null), isFalse);
    });

    test('filterVisibleLocations drops hidden cities and keeps the site order', () {
      final out = filterVisibleLocations([
        {'locationName': 'E-Pooja'},
        {'locationName': 'Kolkata'},
        {'locationName': 'mumbai'},
        {'locationName': 'Bangalore'},
        {'locationName': 'Delhi'},
      ]);
      expect(out.map((l) => l['locationName']), ['Bangalore', 'Delhi', 'mumbai', 'E-Pooja']);
    });
  });

  test('findLocLangIds matches names case-insensitively', () {
    final locs = [
      {'_id': 'L1', 'locationName': 'Bangalore'},
      {'_id': 'L2', 'locationName': 'Pune'},
    ];
    final langs = [
      {'_id': 'G1', 'languageName': 'Hindi'},
    ];
    expect(findLocLangIds(locs, langs, 'pune', 'HINDI'), (locationId: 'L2', languageId: 'G1'));
    expect(findLocLangIds(locs, langs, 'goa', null), (locationId: null, languageId: null));
  });

  group('LocLangNotifier', () {
    test('defaults to bangalore / hindi', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final ll = c.read(locLangProvider);
      expect((ll.location, ll.language), (defaultLocationName, defaultLanguageName));
    });

    test('reads the saved cookies', () {
      Cookies.set('location_name', 'Pune');
      Cookies.set('language_name', 'Tamil');
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(c.read(locLangProvider).location, 'pune');
      expect(c.read(locLangProvider).language, 'tamil');
    });

    test('select updates state and every cookie', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(locLangProvider.notifier).select(location: 'Delhi', language: 'English', locationId: 'L', languageId: 'G');
      expect(c.read(locLangProvider).location, 'delhi');
      expect(c.read(locLangProvider).language, 'english');
      expect(Cookies.get('location_name'), 'delhi');
      expect(Cookies.get('language_name'), 'english');
      expect(Cookies.get('location'), 'l');
      expect(Cookies.get('language'), 'g');
    });

    test('select never leaves the previous pair\'s ids behind', () async {
      FakeApi.on('/pooja-locations', [{'_id': 'l1', 'locationName': 'Pune'}]);
      FakeApi.on('/pooja-languages', [{'_id': 'g1', 'languageName': 'Tamil'}]);
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final n = c.read(locLangProvider.notifier);
      n.select(location: 'Delhi', language: 'Hindi', locationId: 'old', languageId: 'old');
      n.select(location: 'Pune', language: 'Tamil');
      expect(Cookies.get('location'), isNull);
      expect(Cookies.get('language'), isNull);
      await c.read(locationsProvider.future);
      await c.read(languagesProvider.future);
      n.select(location: 'Pune', language: 'Tamil');
      expect(Cookies.get('location'), 'l1');
      expect(Cookies.get('language'), 'g1');
    });

    test('select with nothing keeps the current state', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(locLangProvider.notifier).select(language: 'kannada');
      expect(c.read(locLangProvider).location, defaultLocationName);
      expect(c.read(locLangProvider).language, 'kannada');
    });
  });

  group('data providers', () {
    test('locations and languages unwrap body', () async {
      FakeApi.on('/pooja-locations', [
        {'_id': '1', 'locationName': 'Pune'},
      ]);
      FakeApi.on('/pooja-languages', [
        {'_id': '2', 'languageName': 'Hindi'},
      ]);
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect((await c.read(locationsProvider.future)).single['locationName'], 'Pune');
      expect((await c.read(languagesProvider.future)).single['languageName'], 'Hindi');
      expect(FakeApi.where('/pooja-languages').single.uri.queryParameters['status'], '1');
    });

    test('homepageDataProvider fetches home-v2 without loc/lang', () async {
      FakeApi.on('/pooja-global/home-v2', {'hero': 1});
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(await c.read(homepageDataProvider.future), {'hero': 1});
      expect(FakeApi.last.uri.queryParameters, {'location': '', 'language': ''});
    });

    test('v2GlobalDataProvider caches for 6 hours per loc/lang', () async {
      FakeApi.on('/pooja-global/home-v2', {'n': 1});
      final c1 = ProviderContainer();
      addTearDown(c1.dispose);
      expect(await c1.read(v2GlobalDataProvider.future), {'n': 1});
      expect(FakeApi.where('home-v2').length, 1);
      expect(FakeApi.last.uri.queryParameters['location'], defaultLocationName);

      final c2 = ProviderContainer();
      addTearDown(c2.dispose);
      expect(await c2.read(v2GlobalDataProvider.future), {'n': 1});
      expect(FakeApi.where('home-v2').length, 1, reason: 'second read comes from the cache');
    });

    test('v2GlobalDataProvider refetches an expired or corrupt cache', () async {
      const key = 'v2_global_data_cache_bangalore_';
      final old = DateTime.now().subtract(const Duration(hours: 7)).millisecondsSinceEpoch;
      await Cookies.prefs.setString(key, jsonEncode({'timestamp': old, 'payload': {'n': 0}}));
      FakeApi.on('/pooja-global/home-v2', {'n': 2});
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(await c.read(v2GlobalDataProvider.future), {'n': 2});

      await Cookies.prefs.setString(key, '{not json');
      final c2 = ProviderContainer();
      addTearDown(c2.dispose);
      expect(await c2.read(v2GlobalDataProvider.future), {'n': 2});
      expect(FakeApi.where('home-v2').length, 2);
    });

    test('v2GlobalDataProvider prefers the location/language ids', () async {
      Cookies.set('location', 'LID');
      Cookies.set('language', 'GID');
      final c = ProviderContainer();
      addTearDown(c.dispose);
      await c.read(v2GlobalDataProvider.future);
      expect(FakeApi.last.uri.queryParameters, {'location': 'lid', 'language': 'gid'});
    });
  });

  group('AuthNotifier', () {
    test('signed out without a token', () async {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(await c.read(authProvider.future), isNull);
      expect(FakeApi.calls, isEmpty);
    });

    test('loads the user with the token', () async {
      Cookies.set('accessToken', 'tok');
      FakeApi.on('/auth', {'userName': 'Asha', 'userType': 1});
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(await c.read(authProvider.future), {'userName': 'Asha', 'userType': 1});
      expect(FakeApi.last.headers['Authorization'], 'Bearer tok');
      expect(c.read(authProvider.notifier).token, 'tok');
    });

    test('a non-200 reply signs out; a network error keeps the session', () async {
      Cookies.set('accessToken', 'tok');
      FakeApi.on('/auth', {}, status: 201);
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(await c.read(authProvider.future), isNull);

      FakeApi.onReply('/auth', (_) => ApiReply.error(500));
      final c2 = ProviderContainer();
      addTearDown(c2.dispose);
      expect(await c2.read(authProvider.future), isEmpty);
    });

    test('setToken stores the token and reloads', () async {
      FakeApi.on('/auth', {'userType': 1});
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(await c.read(authProvider.future), isNull);
      c.read(authProvider.notifier).setToken('new');
      expect(Cookies.get('accessToken'), 'new');
      expect(await c.read(authProvider.future), {'userType': 1});
    });

    test('refresh re-fetches; logout drops the token', () async {
      Cookies.set('accessToken', 'tok');
      FakeApi.on('/auth', {'userType': 1});
      final c = ProviderContainer();
      addTearDown(c.dispose);
      await c.read(authProvider.future);
      await c.read(authProvider.notifier).refresh();
      await c.read(authProvider.future);
      expect(FakeApi.where('/auth').length, 2);

      c.read(authProvider.notifier).logout();
      expect(Cookies.get('accessToken'), isNull);
      expect(c.read(authProvider).value, isNull);
    });
  });

  group('isSignedIn', () {
    test('false without a token, whatever the state', () {
      expect(isSignedIn(const AsyncData({'userType': 1})), isFalse);
      expect(isSignedIn(const AsyncLoading()), isFalse);
    });
    test('with a token: loading counts, guests and null do not', () {
      Cookies.set('accessToken', 't');
      expect(isSignedIn(const AsyncLoading()), isTrue);
      expect(isSignedIn(const AsyncData({'userType': 1})), isTrue);
      expect(isSignedIn(const AsyncData(<String, dynamic>{})), isTrue);
      expect(isSignedIn(const AsyncData({'userType': 3})), isFalse);
      expect(isSignedIn(const AsyncData(null)), isFalse);
      expect(isSignedIn(AsyncError<Map<String, dynamic>?>('x', StackTrace.empty)), isTrue);
    });
  });

  test('isUserDetailsComplete needs email and phone', () {
    expect(isUserDetailsComplete(null), isFalse);
    expect(isUserDetailsComplete({'email': 'a@b.c'}), isFalse);
    expect(isUserDetailsComplete({'phone': '9'}), isFalse);
    expect(isUserDetailsComplete({'email': 'a@b.c', 'phone': '9'}), isTrue);
  });

  group('guestLogin', () {
    Future<WidgetRef> ref(WidgetTester tester) async {
      late WidgetRef r;
      await tester.pumpWidget(ProviderScope(child: Consumer(builder: (_, ref, _) {
        r = ref;
        return const SizedBox();
      })));
      return r;
    }

    testWidgets('stores the guest token on success', (tester) async {
      final r = await ref(tester);
      FakeApi.onReply('/auth/guest-login', (_) => const ApiReply({'statusCode': 200, 'body': {'accessToken': 'G'}}, status: 201));
      expect(await tester.runAsync(() => guestLogin(r)), isTrue);
      expect(Cookies.get('accessToken'), 'G');
    });
    testWidgets('false on a wrong status or an error', (tester) async {
      final r = await ref(tester);
      FakeApi.on('/auth/guest-login', {'accessToken': 'G'});
      expect(await tester.runAsync(() => guestLogin(r)), isFalse);
      FakeApi.onReply('/auth/guest-login', (_) => ApiReply.error(500));
      expect(await tester.runAsync(() => guestLogin(r)), isFalse);
      expect(Cookies.get('accessToken'), isNull);
    });
  });
}
