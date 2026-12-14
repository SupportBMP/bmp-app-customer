import 'package:bmp_app/core/config.dart';
import 'package:bmp_app/core/storage/cookies.dart';
import 'package:bmp_app/features/address/address_widgets.dart';
import 'package:bmp_app/features/festival/festival_state.dart';
import 'package:bmp_app/features/festival/festival_widgets.dart';
import 'package:bmp_app/features/festival/ornaments.dart';
import 'package:bmp_app/features/home/home_sections_b.dart';
import 'package:bmp_app/features/pooja/listing_widgets.dart';
import 'package:bmp_app/features/pooja/pdp_widgets.dart';
import 'package:bmp_app/features/user/orders_page.dart';
import 'package:bmp_app/features/user/wishlist_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_graphics_compiler/vector_graphics_compiler.dart';

import '../helpers/harness.dart';

/// Pure helpers that live next to the feature widgets.
void main() {
  setUpAll(setUpHarness);
  setUp(resetHarness);

  group('festival_state', () {
    test('FxKey equality and hash', () {
      expect(const FxKey('home', 'pune', 'hindi'), const FxKey('home', 'pune', 'hindi'));
      expect(const FxKey('home').hashCode, const FxKey('home').hashCode);
      expect(const FxKey('home'), isNot(const FxKey('pdp')));
      expect(const FxKey('home', 'pune'), isNot(const FxKey('home', 'delhi')));
    });

    test('buildPoojaHref prefers the pooja\'s own link loc/lang', () {
      expect(buildPoojaHref({'slug': 's'}, 'hindi', 'pune'), '/hindi/pune/pooja/s');
      expect(buildPoojaHref({'slug': 's', 'linkLanguage': 'tamil', 'linkLocation': 'chennai'}, 'hindi', 'pune'), '/tamil/chennai/pooja/s');
      expect(festivalHref({'slug': 'x'}, 'l', 'c'), '/l/c/pooja/x');
    });

    test('parseHexColor', () {
      expect(parseHexColor('#ff0000')?.toARGB32(), 0xFFFF0000);
      expect(parseHexColor('0f0')?.toARGB32(), 0xFF00FF00);
      expect(parseHexColor(' #123456 ')?.toARGB32(), 0xFF123456);
      expect(parseHexColor('#12345'), isNull);
      expect(parseHexColor('zzzzzz'), isNull);
      expect(parseHexColor(null), isNull);
    });

    test('FxTheme uses the day colour when valid', () {
      expect(FxTheme.of('utsav', '#00ff00').day.toARGB32(), 0xFF00FF00);
      expect(FxTheme.of(null).day.toARGB32(), 0xFF8A1C23);
      expect(FxTheme.of(null, 'xyz').day.toARGB32(), 0xFF8A1C23);
      final t = FxTheme.of('utsav');
      expect({t.bg, t.bg2, t.fg, t.muted, t.accent, t.accentFg, t.border, t.card}, hasLength(8));
    });

    test('campaign / placement / lead refs', () {
      expect(campaignCodeOf({'festivalName': 'Navratri', 'slug': 'navratri-2026'}), 'NAV26');
      expect(campaignCodeOf({'festivalName': 'Om', 'slug': 'om'}), 'OM');
      expect(campaignCodeOf({'slug': 'x-2025'}), 'FES25');
      expect(campaignCodeOf(null), 'FEST');
      expect(placementCodeOf('home.hero'), 'HH');
      expect(placementCodeOf('festival.sticky.success'), 'FS');
      expect(placementCodeOf('unknown'), 'WEB');
      expect(placementCodes.values.toSet(), hasLength(placementCodes.length), reason: 'codes are unique');
      expect(leadRefOf({'festivalName': 'Diwali', 'slug': 'diwali-2026'}, 'nudge.popup'), 'DIW26-NP');
    });

    test('festivalWaLink builds the WhatsApp message', () {
      final link = festivalWaLink(
        campaign: {'festivalName': 'Diwali', 'slug': 'diwali-2026'},
        slot: 'festival.inline',
        pooja: 'Lakshmi Puja',
        city: 'new-delhi',
      );
      expect(link, startsWith('https://wa.me/${AppConfig.whatsappNumber}?text='));
      final msg = Uri.decodeComponent(link.split('text=').last);
      expect(msg, contains("I'd like help with Lakshmi Puja for Diwali."));
      expect(msg, contains('City: New Delhi'));
      expect(msg, endsWith('Ref: DIW26-FI'));

      final plain = Uri.decodeComponent(festivalWaLink(slot: 'x', intent: 'Call me').split('text=').last);
      expect(plain, contains('Call me.'));
      expect(plain, isNot(contains('City:')));
      expect(Uri.decodeComponent(festivalWaLink(slot: 'x')), contains('a festival puja'));
    });

    test('festivalTodayLine for each phase', () {
      expect(festivalTodayLine({'activeDay': {'name': 'Day 1', 'colorName': 'Red'}}), 'Day 1 · colour of the day: Red');
      expect(festivalTodayLine({'activeDay': {'name': 'Day 1'}}), 'Day 1');
      expect(festivalTodayLine({'phase': 'teaser', 'firstDay': {'shortDate': '3 Oct', 'name': 'Pratipada'}}), 'Begins 3 Oct · Pratipada');
      expect(festivalTodayLine({'phase': 'afterglow'}), 'All days complete');
      expect(festivalTodayLine({'primaryCampaign': {'name': 'Navratri 2026'}}), 'Navratri 2026');
    });

    test('festivalPoojaHeading', () {
      expect(festivalPoojaHeading({'mappingSource': 'child', 'activeDay': {'name': 'Ashtami · Day 8'}}), 'For Ashtami');
      expect(festivalPoojaHeading({'primaryCampaign': {'festivalName': 'Diwali'}}), 'Diwali pujas');
    });

    test('istDate is a yyyy-mm-dd string', () => expect(istDate(), matches(RegExp(r'^\d{4}-\d{2}-\d{2}$'))));

    testWidgets('SessionFlags persist within a session and expire after 30 min away', (tester) async {
      fxSessionFlags.add('a');
      expect(fxSessionFlags.contains('a'), isTrue);
      expect(Cookies.prefs.getStringList('bmp_session_flags'), contains('a'));
      fxSessionFlags.remove('a');
      expect(fxSessionFlags.contains('a'), isFalse);

      fxSessionFlags.add('b');
      fxSessionFlags.didChangeAppLifecycleState(AppLifecycleState.paused);
      fxSessionFlags.didChangeAppLifecycleState(AppLifecycleState.resumed);
      expect(fxSessionFlags.contains('b'), isTrue, reason: 'quick return keeps the session');

      final old = DateTime.now().subtract(const Duration(minutes: 31)).millisecondsSinceEpoch;
      await Cookies.prefs.setInt('bmp_session_last_seen', old);
      fxSessionFlags.didChangeAppLifecycleState(AppLifecycleState.resumed);
      expect(fxSessionFlags.contains('b'), isFalse, reason: 'a long absence starts a new session');
      fxSessionFlags.didChangeAppLifecycleState(AppLifecycleState.hidden);
      expect(Cookies.prefs.getInt('bmp_session_last_seen'), greaterThan(old));
    });

    test('providers fail soft to null offline', () async {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      Cookies.set('location_name', 'New Delhi');
      expect(await c.read(festivalExperienceProvider(const FxKey('home')).future), isNull);
      expect(await c.read(festivalLandingProvider('navratri').future), isNull);
    });
  });

  group('formatIndianNumber', () {
    test('lakh / crore grouping', () {
      expect(formatIndianNumber(0), '0');
      expect(formatIndianNumber(999), '999');
      expect(formatIndianNumber(1000), '1,000');
      expect(formatIndianNumber(100000), '1,00,000');
      expect(formatIndianNumber(12345678), '1,23,45,678');
      expect(formatIndianNumber(-123456), '-1,23,456');
      expect(formatIndianNumber(1234.5), '1,234.5');
      expect(formatIndianNumber(1000.0), '1,000');
    });
  });

  test('rangoliSvg is valid SVG flutter_svg can parse', () {
    final svg = rangoliSvg();
    expect(svg, startsWith('<svg'));
    expect(RegExp('<ellipse').allMatches(svg), hasLength(36));
    expect(
      () => encodeSvg(xml: svg, debugName: 'rangoli', enableClippingOptimizer: false, enableMaskingOptimizer: false, enableOverdrawOptimizer: false),
      returnsNormally,
    );
  });

  group('listing / pdp helpers', () {
    test('swirlHash matches the website\'s (h*31+c)>>>0 from 7', () {
      expect(swirlHash(''), 7);
      expect(swirlHash('a'), 7 * 31 + 97);
      expect(swirlHash('ab'), (7 * 31 + 97) * 31 + 98);
      final long = swirlHash('a very long seed string for overflow');
      expect(long, inInclusiveRange(0, 0xFFFFFFFF));
    });

    test('titleCaseWords', () {
      expect(titleCaseWords('griha-pravesh puja'), 'Griha Pravesh Puja');
    });

    test('lowestPackagePrice ignores zero/missing and parses strings', () {
      expect(lowestPackagePrice({'basic': {'price': 5100}, 'standard': {'price': 3100}, 'premium': {'price': 9100}}), 3100);
      expect(lowestPackagePrice({'basic': {'price': '2,100'}, 'standard': {'price': 0}}), 2100);
      expect(lowestPackagePrice({'basic': {'price': null}, 'premium': 'x'}), isNull);
      expect(lowestPackagePrice({}), isNull);
    });

    test('adding to the wishlist needs a session', () async {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      await c.read(wishlistProvider.notifier).add({'_id': 'p'});
      expect(FakeApi.calls, isEmpty);
    });
  });

  group('normalizeGoogleAddress', () {
    test('maps Google address components', () {
      final a = normalizeGoogleAddress({
        'address_components': [
          {'long_name': '560001', 'types': ['postal_code']},
          {'long_name': 'Bengaluru', 'types': ['locality', 'political']},
          {'long_name': 'Karnataka', 'types': ['administrative_area_level_1']},
          {'long_name': 'Indiranagar', 'types': ['sublocality']},
          {'long_name': '100 Feet Rd', 'types': ['route']},
        ],
      });
      expect(a, {'pincode': '560001', 'city': 'Bengaluru', 'state': 'Karnataka', 'areaLocation': 'Indiranagar', 'landmark': ''});
    });

    test('falls back to district and route', () {
      final a = normalizeGoogleAddress({
        'address_components': [
          {'long_name': 'Urban', 'types': ['administrative_area_level_2']},
          {'long_name': 'MG Road', 'types': ['route']},
        ],
      });
      expect(a['city'], 'Urban');
      expect(a['areaLocation'], 'MG Road');
      expect(a['pincode'], '');
    });

    test('no components → empty', () {
      expect(normalizeGoogleAddress(null), isEmpty);
      expect(normalizeGoogleAddress({}), isEmpty);
    });
  });

  test('toLocale groups thousands', () {
    expect(toLocale(1234567), '1,234,567');
    expect(toLocale(12.5), '12.5');
  });

  testWidgets('splitHeading highlights the middle words', (tester) async {
    await pumpWidget(tester, splitHeading('Why families trust us', 'trust', highlightColor: Colors.red, highlightStyle: FontStyle.italic));
    final span = tester.widget<Text>(find.byType(Text)).textSpan! as TextSpan;
    expect(span.toPlainText(), 'Why families  trust  us');
    expect((span.children![1] as TextSpan).style?.color, Colors.red);
    await pumpWidget(tester, splitHeading('Plain', ''));
    expect((tester.widget<Text>(find.byType(Text)).textSpan! as TextSpan).toPlainText(), 'Plain  ');
  });
}
