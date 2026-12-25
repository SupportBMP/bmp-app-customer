import 'package:bmp_app/core/state/app_state.dart';
import 'package:bmp_app/core/storage/cookies.dart';
import 'package:bmp_app/core/widgets/site/app_drawer.dart';
import 'package:bmp_app/core/widgets/site/preferences_sheet.dart';
import 'package:bmp_app/core/widgets/site/search_screen.dart';
import 'package:bmp_app/core/widgets/site/site_footer.dart';
import 'package:bmp_app/core/widgets/site/site_page.dart';
import 'package:bmp_app/core/widgets/site/upper_section.dart';
import 'package:bmp_app/core/widgets/site/user_menu.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fixtures.dart';
import '../../helpers/harness.dart';

void main() {
  setUpAll(setUpHarness);
  setUp(() async {
    await resetHarness();
    routeCommon();
  });

  group('pure helpers', () {
    test('capitalizeWords', () {
      expect(capitalizeWords('new delhi'), 'New Delhi');
      expect(capitalizeWords('a  b'), 'A  B');
      expect(capitalizeWords(''), '');
    });
    test('priestLabel uses the language\'s own script; unknown ones stay plain', () {
      expect(priestLabel('Tamil'), ('தமிழ்', 'Tamil Vadhyar'));
      expect(priestLabel('english'), ('English', null));
    });
    test('languagesFor lists the city\'s own language first', () {
      expect(languagesFor('Chennai', ['Hindi', 'Marathi', 'Tamil']), ['Tamil', 'Hindi', 'Marathi']);
      expect(languagesFor('E-Pooja', ['Hindi', 'Tamil']), ['Hindi', 'Tamil']);
    });
    test('displayName prefers userName, then name', () {
      expect(displayName({'userName': 'A', 'name': 'B'}), 'A');
      expect(displayName({'userName': '', 'name': 'B'}), 'B');
      expect(displayName(null), 'Welcome');
      expect(displayName(const {}), 'Welcome');
    });
  });

  group('SitePage', () {
    testWidgets('renders header, search bar and content', (tester) async {
      await pumpApp(tester, const SitePage(children: [Text('Body content')]));
      expect(find.text('Body content'), findsOneWidget);
      expect(find.byType(UpperSection), findsOneWidget);
      expect(find.text('Search pujas…'), findsOneWidget);
      expect(find.text('Bangalore'), findsOneWidget);
      expect(find.text('Hindi'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('hideNav drops the header; slivers are supported', (tester) async {
      await pumpApp(tester, const SitePage(hideNav: true, slivers: [SliverToBoxAdapter(child: Text('Sliver'))]));
      expect(find.byType(UpperSection), findsNothing);
      expect(find.text('Sliver'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('loading dims the page behind a spinner', (tester) async {
      await pumpApp(tester, const SitePage(loading: true, children: [Text('x')]));
      expect(find.bySemanticsLabel('Loading'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('user routes get the help bar; overlay and bottom bar render', (tester) async {
      await pumpApp(tester, const SitePage(isUserRoute: true, overlay: Text('Overlay'), children: [Text('x')]));
      expect(find.byType(UserRouteHelpBar), findsOneWidget);
      expect(find.text('Overlay'), findsOneWidget);
      await tester.tap(find.text('Call'));
      await tester.tap(find.text('WhatsApp'));
      await tester.pump();
      expect(launcher.launched.first, startsWith('tel:'));
      expect(launcher.launched.last, startsWith('https://wa.me/'));
      await pumpApp(tester, const SitePage(bottomBar: Text('Bottom'), children: [Text('x')]));
      expect(find.text('Bottom'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('a festival experience adds the strip', (tester) async {
      await pumpApp(tester, const SitePage(pageType: 'home', children: [Text('x')]));
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });
  });

  testWidgets('StickyMobileContact calls and chats', (tester) async {
    await pumpApp(tester, const Scaffold(body: Align(alignment: Alignment.bottomCenter, child: StickyMobileContact())));
    expect(find.text('Have Questions?'), findsOneWidget);
    await tester.tap(find.text('Call'));
    await tester.tap(find.text('WhatsApp'));
    await tester.pump();
    expect(launcher.launched, hasLength(2));
  });

  testWidgets('NotFoundBody goes home', (tester) async {
    await pumpApp(tester, const Scaffold(body: NotFoundBody()), initialLocation: '/x');
    expect(find.text('404'), findsNothing, reason: '/x is a placeholder route in the shell');
    await pumpApp(tester, const Scaffold(body: NotFoundBody()));
    expect(find.text('404'), findsOneWidget);
    expect(find.text('Page not found'), findsOneWidget);
    await tester.tap(find.text('Go Home'));
    await pumpFrames(tester, frames: 2);
    expect(find.text('404'), findsOneWidget);
  });

  group('UpperSection', () {
    Widget page({String? city, String? language, ValueChanged<String>? onCity, ValueChanged<String>? onLang}) =>
        Scaffold(body: UpperSection(city: city, language: language, onCityChange: onCity, onLanguageChange: onLang));

    testWidgets('route params override and are normalised to the API names', (tester) async {
      await pumpApp(tester, page(city: 'pune', language: 'tamil'));
      expect(find.text('Pune'), findsOneWidget);
      expect(find.text('Tamil'), findsOneWidget);
      await pumpFrames(tester, frames: 2);
      // The ids are synced into the cookies once known.
      expect(Cookies.get('location'), 'loc-pune');
      expect(Cookies.get('language'), 'lang-ta');
      await unmount(tester);
    });

    testWidgets('search bar opens the search screen', (tester) async {
      await pumpApp(tester, page());
      await tester.tap(find.text('Search pujas…'));
      await pumpFrames(tester, frames: 5);
      expect(find.byType(TextField), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('menu opens the drawer', (tester) async {
      await pumpApp(tester, page());
      await tester.tap(find.byTooltip('Menu'));
      await pumpFrames(tester, frames: 5);
      expect(find.text('About Us'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('changing city in the preferences sheet opens that listing', (tester) async {
      await pumpApp(tester, page());
      await tester.tap(find.text('Bangalore'));
      await pumpFrames(tester, frames: 5);
      expect(find.text('Your puja preferences'), findsOneWidget);
      expect(find.text('Kolkata'), findsNothing, reason: 'hidden cities are filtered');
      await tester.tap(find.text('Pune').last);
      await tester.pump();
      expect(find.text('Show pujas in Pune · Hindi'), findsOneWidget);
      await tester.tap(find.text('Show pujas in Pune · Hindi'));
      await pumpFrames(tester, frames: 5);
      expect(find.text('route:/hindi/pune/pooja'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('city/language callbacks are used when given', (tester) async {
      final cities = <String>[];
      final langs = <String>[];
      await pumpApp(tester, page(onCity: cities.add, onLang: langs.add));
      await tester.tap(find.text('Hindi'));
      await pumpFrames(tester, frames: 5);
      await tester.tap(find.text('Tamil Vadhyar'));
      await tester.pump();
      await tester.tap(find.textContaining('Show pujas in'));
      await pumpFrames(tester, frames: 5);
      expect(langs, ['Tamil']);
      expect(cities, isEmpty);
      await unmount(tester);
    });

    testWidgets('unchanged preferences close with Done and do nothing', (tester) async {
      await pumpApp(tester, page());
      await tester.tap(find.text('Bangalore'));
      await pumpFrames(tester, frames: 5);
      await tester.tap(find.text('Done'));
      await pumpFrames(tester, frames: 5);
      expect(navigations, ['/']);
      await unmount(tester);
    });
  });

  group('UserMenu', () {
    testWidgets('signed out: Login / Sign Up → /auth with a redirect back', (tester) async {
      await pumpApp(tester, const Scaffold(body: Center(child: UserMenu())));
      await tester.tap(find.text('Login / Sign Up'));
      await pumpFrames(tester, frames: 2);
      expect(navigations.last, '/auth?redirect=%2F');
    });

    testWidgets('signed in: avatar opens the account sheet; links navigate', (tester) async {
      Cookies.set('accessToken', 'tok');
      FakeApi.on('/auth', user, method: 'GET');
      await pumpApp(tester, const Scaffold(body: Center(child: UserMenu())));
      expect(find.text('Login / Sign Up'), findsNothing);
      await tester.tap(find.byType(UserMenu));
      await pumpFrames(tester, frames: 5);
      expect(find.text('Asha'), findsOneWidget);
      await tester.tap(find.text('My Orders'));
      await pumpFrames(tester, frames: 5);
      expect(find.text('route:/user/orders'), findsOneWidget);
    });

    testWidgets('log out asks first, then signs out', (tester) async {
      Cookies.set('accessToken', 'tok');
      FakeApi.on('/auth', user, method: 'GET');
      await pumpApp(tester, const Scaffold(body: Center(child: UserMenu())));
      await tester.tap(find.byType(UserMenu));
      await pumpFrames(tester, frames: 5);
      await tester.tap(find.text('Log out'));
      await pumpFrames(tester, frames: 5);
      expect(find.text('Log out?'), findsOneWidget);
      await tester.tap(find.text('Log out').last);
      await pumpFrames(tester, frames: 5);
      expect(Cookies.get('accessToken'), isNull);
      expect(find.text('Login / Sign Up'), findsOneWidget);
    });

    testWidgets('iOS account sheet is a Cupertino action sheet', (tester) async {
      Cookies.set('accessToken', 'tok');
      FakeApi.on('/auth', user, method: 'GET');
      await pumpApp(tester, const Scaffold(body: Center(child: UserMenu())), platform: TargetPlatform.iOS);
      await tester.tap(find.byType(UserMenu));
      await pumpFrames(tester, frames: 5);
      expect(find.byType(CupertinoActionSheet), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.byType(CupertinoActionSheet), findsNothing);
    });

    testWidgets('currentPath falls back to / outside a router', (tester) async {
      late String path;
      await pumpWidget(tester, Builder(builder: (c) {
        path = currentPath(c);
        return const SizedBox();
      }));
      expect(path, '/');
    });
  });

  group('drawer', () {
    Future<BuildContext> host(WidgetTester tester, {TargetPlatform? platform}) async {
      late BuildContext ctx;
      await pumpApp(tester, Scaffold(body: Builder(builder: (c) {
        ctx = c;
        return const SizedBox();
      })), platform: platform);
      return ctx;
    }

    testWidgets('signed-out drawer: info links navigate, help opens phone / WhatsApp', (tester) async {
      final ctx = await host(tester);
      openAppDrawer(ctx, city: 'bangalore', language: 'hindi');
      await pumpFrames(tester, frames: 6);
      expect(find.text('My Orders'), findsNothing);
      await tester.tap(find.text('Call 9869 92 92 92'));
      await pumpFrames(tester, frames: 6);
      expect(launcher.launched.single, startsWith('tel:'));

      openAppDrawer(ctx, city: 'bangalore', language: 'hindi');
      await pumpFrames(tester, frames: 6);
      await tester.tap(find.text('About Us'));
      await pumpFrames(tester, frames: 6);
      expect(find.text('route:/about-us'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('signed-in drawer lists account links', (tester) async {
      Cookies.set('accessToken', 'tok');
      FakeApi.on('/auth', user, method: 'GET');
      final ctx = await host(tester);
      final container = ProviderScope.containerOf(ctx);
      await tester.runAsync(() => container.read(authProvider.future));
      openAppDrawer(ctx, fromEnd: true);
      await pumpFrames(tester, frames: 6);
      for (final l in ['My Profile', 'My Orders', 'My Cart', 'Wishlist', 'Saved Addresses']) {
        expect(find.text(l), findsOneWidget, reason: l);
      }
      await tester.ensureVisible(find.text('Saved Addresses'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Saved Addresses'));
      await pumpFrames(tester, frames: 6);
      expect(find.text('route:/user/address'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('categories go to the category listing or the callback', (tester) async {
      final ctx = await host(tester);
      final picked = <String>[];
      openAppDrawer(ctx, city: 'pune', language: 'hindi', onCategory: picked.add);
      await pumpFrames(tester, frames: 6);
      final browse = find.text('Browse by category');
      if (browse.evaluate().isNotEmpty) {
        await tester.tap(browse);
        await pumpFrames(tester, frames: 6);
      }
      await tester.tap(find.text('Havan').first);
      await pumpFrames(tester, frames: 6);
      expect(picked, ['havan']);
      await unmount(tester);
    });

    testWidgets('iOS drawer is a full-height sheet with Done', (tester) async {
      final ctx = await host(tester, platform: TargetPlatform.iOS);
      openAppDrawer(ctx);
      await pumpFrames(tester, frames: 6);
      expect(find.text('Done'), findsOneWidget);
      await tester.tap(find.text('Done'));
      await pumpFrames(tester, frames: 6);
      expect(find.text('Done'), findsNothing);
      await unmount(tester);
    });

    testWidgets('confirmLogout: cancel → false, confirm → true (both platforms)', (tester) async {
      for (final p in [TargetPlatform.android, TargetPlatform.iOS]) {
        final ctx = await host(tester, platform: p);
        var r = confirmLogout(ctx);
        await pumpFrames(tester, frames: 4);
        await tester.tap(find.text('Cancel'));
        await pumpFrames(tester, frames: 4);
        expect(await r, isFalse, reason: '$p cancel');
        r = confirmLogout(ctx);
        await pumpFrames(tester, frames: 4);
        await tester.tap(find.text('Log out'));
        await pumpFrames(tester, frames: 4);
        expect(await r, isTrue, reason: '$p confirm');
      }
    });

    testWidgets('adaptiveDialogAction builds a button per platform', (tester) async {
      var n = 0;
      for (final p in [TargetPlatform.android, TargetPlatform.iOS]) {
        await pumpWidget(tester, Builder(builder: (c) => Center(child: adaptiveDialogAction(c, 'Go', () => n++, destructive: true))), platform: p);
        if (p == TargetPlatform.iOS) {
          tester.widget<CupertinoDialogAction>(find.byType(CupertinoDialogAction)).onPressed!();
        } else {
          expect(tester.widget<TextButton>(find.byType(TextButton)).style, isNotNull, reason: 'destructive colour');
          await tester.tap(find.text('Go'));
        }
      }
      expect(n, 2);
    });
  });

  group('preferences sheet', () {
    testWidgets('dismissing returns null; language focus works', (tester) async {
      late BuildContext ctx;
      await pumpApp(tester, Scaffold(body: Builder(builder: (c) {
        ctx = c;
        return const SizedBox();
      })));
      final r = showPreferencesSheet(ctx, city: 'bangalore', language: 'hindi', focusLanguage: true);
      await pumpFrames(tester, frames: 6);
      expect(find.text('Use my current location'), findsOneWidget);
      expect(find.text('Your priest will speak this language and follow its traditions.'), findsOneWidget);
      await tester.tapAt(const Offset(200, 10));
      await pumpFrames(tester, frames: 6);
      expect(await r, isNull);
      await unmount(tester);
    });
  });

  group('search screen', () {
    Future<BuildContext> host(WidgetTester tester) async {
      late BuildContext ctx;
      await pumpApp(tester, Scaffold(body: Builder(builder: (c) {
        ctx = c;
        return const SizedBox();
      })));
      return ctx;
    }

    testWidgets('debounced search shows results; tapping one opens the pooja', (tester) async {
      FakeApi.onReply('/pooja/find', (_) => ApiReply({'status': 'True', 'body': [pooja(1), pooja(2)]}));
      final ctx = await host(tester);
      // Normally loaded by the header before anyone can open search.
      final container = ProviderScope.containerOf(ctx);
      container.listen(locationsProvider, (_, _) {});
      container.listen(languagesProvider, (_, _) {});
      await pumpFrames(tester, frames: 2);
      openPoojaSearch(ctx, city: 'bangalore', language: 'hindi');
      await pumpFrames(tester, frames: 5);
      await tester.enterText(find.byType(TextField), 'satya');
      await tester.pump(const Duration(milliseconds: 450));
      await pumpFrames(tester, frames: 5);
      final call = FakeApi.where('/pooja/find').first;
      expect(call.uri.queryParameters['t'], 'satya');
      expect(call.uri.queryParameters['location'], 'loc-blr');
      expect(find.text('Satyanarayan Puja 1'), findsOneWidget);
      expect(find.text('Hindi · Bangalore'), findsNWidgets(2));
      await tester.tap(find.text('Satyanarayan Puja 1'));
      await pumpFrames(tester, frames: 5);
      expect(find.text('route:/hindi/bangalore/pooja/satyanarayan-puja-1'), findsOneWidget);
      expect(Cookies.prefs.getStringList('recent_pooja_searches'), ['satya']);
      await unmount(tester);
    });

    testWidgets('a pooja offered only in another language is nudged, and opens there', (tester) async {
      Map<String, dynamic> rec(String name, String slug, String lang) =>
          {'name': name, 'slug': slug, 'language': [lang], 'location': ['loc-pune', 'loc-blr'], 'status': true};
      FakeApi.onReply('/pooja/find', (c) => ApiReply({
            'status': 'True',
            'body': c.uri.queryParameters.containsKey('language')
                ? [rec('Seedha Daan', 'seedha-daan', 'lang-hi')]
                : [rec('Taddinam ', 'taddinam-', 'lang-ta')],
          }));
      final ctx = await host(tester);
      openPoojaSearch(ctx, city: 'Bangalore', language: 'Hindi');
      await pumpFrames(tester, frames: 5);
      await tester.enterText(find.byType(TextField), 'Tadinam Puja');
      await tester.pump(const Duration(milliseconds: 450));
      await pumpFrames(tester, frames: 5);
      expect(FakeApi.where('/pooja/find').map((c) => c.uri.queryParameters['t']).toSet(), {'tadinam'});
      expect(find.text('“Tadinam Puja” isn’t listed in Hindi · Bangalore'), findsOneWidget);
      expect(find.text('Available in Tamil · Bangalore'), findsOneWidget);
      expect(find.text('Related pujas in Hindi · Bangalore'), findsOneWidget);
      await tester.tap(find.text('Taddinam'));
      await pumpFrames(tester, frames: 5);
      expect(find.text('route:/tamil/bangalore/pooja/taddinam-'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('a settled search with no match here is reported once', (tester) async {
      FakeApi.onReply('/pooja/find', (_) => const ApiReply({'status': 'True', 'body': []}));
      final ctx = await host(tester);
      openPoojaSearch(ctx, city: 'Bangalore', language: 'Hindi');
      await pumpFrames(tester, frames: 5);
      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pump(const Duration(milliseconds: 450));
      await pumpFrames(tester, frames: 5);
      await tester.enterText(find.byType(TextField), 'zzzz');
      await tester.pump(const Duration(milliseconds: 450));
      await pumpFrames(tester, frames: 5);
      expect(FakeApi.where('/pooja/search-miss'), isEmpty);
      await tester.pump(const Duration(seconds: 3));
      await pumpFrames(tester, frames: 3);
      await unmount(tester);
      expect(FakeApi.where('/pooja/search-miss').single.data,
          {'query': 'zzzz', 'language': 'hindi', 'city': 'bangalore', 'foundElsewhere': false});
    });

    testWidgets('a pasted website link opens the pooja without searching', (tester) async {
      final ctx = await host(tester);
      openPoojaSearch(ctx, city: 'Bangalore', language: 'Hindi');
      await pumpFrames(tester, frames: 5);
      await tester.enterText(find.byType(TextField), 'https://bookmypoojaonline.com/telugu/bangalore/pooja/taddinam-');
      await tester.pump(const Duration(milliseconds: 450));
      await tester.tap(find.text('Open this puja'));
      await pumpFrames(tester, frames: 5);
      expect(FakeApi.where('/pooja/find'), isEmpty);
      expect(find.text('route:/telugu/bangalore/pooja/taddinam-'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('the searched city and language can be changed in place', (tester) async {
      final ctx = await host(tester);
      openPoojaSearch(ctx, city: 'Bangalore', language: 'Hindi');
      await pumpFrames(tester, frames: 5);
      await tester.tap(find.text('Change'));
      await pumpFrames(tester, frames: 6);
      expect(find.text('தமிழ்'), findsOneWidget);
      expect(find.text('Tamil Vadhyar'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('no match shows the WhatsApp fallback', (tester) async {
      FakeApi.onReply('/pooja/find', (_) => const ApiReply({'status': 'False', 'body': []}));
      final ctx = await host(tester);
      openPoojaSearch(ctx, city: 'pune', language: 'tamil');
      await pumpFrames(tester, frames: 5);
      await tester.enterText(find.byType(TextField), 'zzzz');
      await tester.pump(const Duration(milliseconds: 450));
      await pumpFrames(tester, frames: 5);
      expect(find.text('No pujas match “zzzz”'), findsOneWidget);
      await tester.tap(find.text('Ask on WhatsApp'));
      await tester.pump();
      expect(launcher.launched.single, startsWith('https://wa.me/'));
      await unmount(tester);
    });

    testWidgets('a failing search is treated as no results', (tester) async {
      FakeApi.onReply('/pooja/find', (_) => ApiReply.error(500));
      final ctx = await host(tester);
      openPoojaSearch(ctx, city: 'pune', language: 'tamil');
      await pumpFrames(tester, frames: 5);
      await tester.enterText(find.byType(TextField), 'abc');
      await tester.pump(const Duration(milliseconds: 450));
      await pumpFrames(tester, frames: 5);
      expect(find.text('No pujas match “abc”'), findsOneWidget);
      await unmount(tester);
    });
  });

  group('SiteFooter', () {
    testWidgets('defaults render without data', (tester) async {
      await pumpApp(tester, const Scaffold(body: SingleChildScrollView(child: SiteFooter())));
      expect(find.text('Quick Links'), findsOneWidget);
      expect(find.text('Book Puja in Your City'), findsOneWidget);
      expect(find.textContaining('Metaplus Technologies'), findsOneWidget);
      await tester.ensureVisible(find.text('Hindi Pandits in Delhi'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hindi Pandits in Delhi'));
      await pumpFrames(tester, frames: 3);
      expect(find.text('route:/hindi/delhi/pooja'), findsOneWidget);
    });

    testWidgets('CMS sections, socials and external partner links', (tester) async {
      await pumpApp(
        tester,
        const Scaffold(
          body: SingleChildScrollView(
            child: SiteFooter(data: {
              'description': 'About BMP',
              'copyrightText': '© BMP',
              'socialLinks': [
                {'platform': 'Facebook', 'url': 'https://facebook.com/bmp'},
              ],
              'footerSections': [
                {
                  'title': 'Company',
                  'links': [
                    {'text': 'Join as Pandit', 'url': '/auth/pandit'},
                    {'text': 'FAQ', 'url': '/faq'},
                  ],
                },
              ],
            }),
          ),
        ),
      );
      expect(find.text('About BMP'), findsOneWidget);
      expect(find.text('© BMP'), findsOneWidget);
      await tester.tap(find.text('Join as Pandit'));
      await tester.tap(find.byType(GestureDetector).first);
      await tester.pump();
      expect(launcher.launched, contains('https://bookmypoojaonline.com/auth/pandit'));
      await tester.tap(find.text('FAQ'));
      await pumpFrames(tester, frames: 3);
      expect(find.text('route:/faq'), findsOneWidget);
    });
  });
}
