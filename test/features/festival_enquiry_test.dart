import 'package:bmp_app/core/widgets/ui.dart';
import 'package:bmp_app/features/enquiry/enquiry_pages.dart';
import 'package:bmp_app/features/festival/festival_landing_page.dart';
import 'package:bmp_app/features/festival/festival_state.dart';
import 'package:bmp_app/features/festival/festival_widgets.dart';
import 'package:bmp_app/features/festival/ornaments.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fixtures.dart';
import '../helpers/harness.dart';

final campaign = <String, dynamic>{
  'name': 'Navratri 2026',
  'festivalName': 'Navratri',
  'slug': 'navratri-2026',
  'themePreset': 'utsav',
  'landingHref': '/festival/navratri-2026',
  'campaignCode': 'NAV26',
  'cities': ['Pune', 'Bangalore'],
  'languages': ['Hindi'],
  'state': 'live',
};

final experience = <String, dynamic>{
  'primaryCampaign': campaign,
  'phase': 'live',
  'activeDay': {'name': 'Ashtami · Day 8', 'colorName': 'Pink', 'color': '#ec4899', 'key': 'd8'},
  'copy': {'strip': 'Navratri is here', 'cta': 'Book a puja', 'eyebrow': 'Festival special'},
  'poojas': [
    {'slug': 'durga-puja', 'title': 'Durga Puja', 'name': 'Durga Puja', 'imageUrl': 'https://cdn.test/d.jpg', 'startingPrice': 3100, 'pujaType': 'Home'},
  ],
  'days': [
    {'key': 'd1', 'name': 'Pratipada', 'shortDate': '3 Oct', 'state': 'past', 'color': '#f00', 'colorName': 'Red'},
    {'key': 'd8', 'name': 'Ashtami', 'shortDate': '10 Oct', 'state': 'today', 'color': '#ec4899', 'colorName': 'Pink'},
  ],
  'nextObservance': {'name': 'Dussehra', 'when': '12 Oct'},
  'mappingSource': 'child',
};

final landing = <String, dynamic>{
  'campaign': campaign,
  'sections': [
    {'type': 'hero', 'id': 'hero', 'data': {'title': 'Celebrate Navratri', 'titleEmphasis': 'Navratri', 'sub': 'Nine nights of devotion', 'kicker': 'Festival', 'primaryLabel': 'Book now'}},
    {'type': 'countdown', 'id': 'c', 'data': {'title': 'Begins in'}},
    {'type': 'features', 'id': 'f', 'data': {'items': [{'title': 'Verified pandits', 'body': 'Every pandit is vetted'}]}},
    {'type': 'calendar', 'id': 'cal', 'data': {'title': 'The nine days'}},
    {'type': 'poojaReferences', 'id': 'p', 'data': {'title': 'Pujas', 'items': [{'slug': 'durga-puja', 'title': 'Durga Puja'}]}},
    {'type': 'offerings', 'id': 'o', 'data': {'title': 'Offerings', 'items': [{'title': 'Kanya Puja', 'text': 'Honour the young goddess'}]}},
    {'type': 'trust', 'id': 't', 'data': {'title': 'Trusted', 'stats': [{'label': 'Families', 'value': '10,000+'}]}},
    {'type': 'faq', 'id': 'q', 'data': {'title': 'FAQ', 'items': [{'q': 'When does it start?', 'a': 'On 3 October.'}]}},
    {'type': 'final', 'id': 'fin', 'data': {'title': 'Ready?', 'sub': 'Talk to us', 'whatsappMessage': 'Hi'}},
  ],
  'days': experience['days'],
  'leadForm': {'title': 'Get a call back'},
};

void main() {
  setUpAll(setUpHarness);
  setUp(() async {
    await resetHarness();
    routeCommon();
  });

  group('ornaments', () {
    testWidgets('all ornaments paint', (tester) async {
      await pumpWidget(
        tester,
        const Column(children: [
          DiyaIcon(size: 24, glow: true),
          DiyaIcon(),
          ToranGarland(height: 20),
          MandalaWatermark(size: 100, color: Colors.red, opacity: .5),
          OrnamentalDivider(color: Colors.amber),
          OrnamentalDivider(),
        ]),
      );
      await tester.pump(const Duration(seconds: 2));
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });
  });

  group('festival widgets with a live campaign', () {
    Widget page(Widget child) => Scaffold(body: SingleChildScrollView(child: child));

    testWidgets('strip, hero, badge, decor and observance module', (tester) async {
      await pumpApp(
        tester,
        page(Column(children: [
          GlobalFestivalStrip(experience: experience),
          GlobalFestivalStrip(experience: experience, onFestivalPage: true),
          const GlobalFestivalStrip(experience: null),
          FestivalHeroBadge(experience: experience),
          SizedBox(height: 200, child: FestivalHeroDecor(experience: experience)),
          FestivalHero(experience: experience),
          const FestivalHero(experience: null),
          ObservanceDayModule(experience: experience),
        ])),
      );
      await pumpFrames(tester);
      expect(textAnywhere('Navratri'), findsWidgets);
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });

    testWidgets('pooja card, related poojas and WhatsApp button', (tester) async {
      await pumpApp(
        tester,
        page(Column(children: [
          SizedBox(width: 220, child: FestivalPoojaCard(experience: experience, pooja: (experience['poojas'] as List).first as Map<String, dynamic>, slotKey: 'home.hero')),
          SizedBox(width: 220, child: FestivalPoojaCard(experience: experience, pooja: (experience['poojas'] as List).first as Map<String, dynamic>, slotKey: 'pdp.related', compact: true)),
          RelatedFestivalPoojas(experience: experience, currentPoojaSlug: 'other'),
          FxWhatsAppButton(experience: experience, slot: 'festival.inline', pooja: 'Durga Puja'),
        ])),
      );
      await pumpFrames(tester);
      expect(textAnywhere('Durga Puja'), findsWidgets);
      await tester.tap(find.text('Ask on WhatsApp').last);
      await tester.pump();
      expect(Uri.decodeComponent(launcher.launched.single), contains('Ref: NAV26-FI'));
      await unmount(tester);
    });

    testWidgets('QuickLeadForm validates the phone and sends a CRM lead', (tester) async {
      await pumpApp(tester, page(QuickLeadForm(experience: experience, slot: 'festival.inline', pooja: 'Durga Puja')));
      await pumpFrames(tester, frames: 3);
      await tester.enterText(find.byType(TextField).at(0), 'Asha');
      await tester.enterText(find.byType(TextField).at(1), '12345');
      await tester.pump();
      expect(find.text('Enter a valid 10-digit mobile number.'), findsOneWidget);
      await tester.tap(find.text('Get a call back'));
      await pumpFrames(tester, frames: 3);
      expect(FakeApi.where('/pooja-leads/crm/generic'), isEmpty);
      await tester.enterText(find.byType(TextField).at(1), '9876543210');
      await tester.pump();
      tester.widget<Tap>(find.ancestor(of: find.text('Get a call back'), matching: find.byType(Tap))).onTap!();
      await pumpFrames(tester, frames: 5);
      final lead = FakeApi.where('/pooja-leads/crm/generic').single.data! as Map;
      expect(lead['fullName'], 'Asha');
      expect(lead['phone'], '9876543210');
      await unmount(tester);
    });

    testWidgets('sticky contact and callback dialog', (tester) async {
      late BuildContext ctx;
      await pumpApp(
        tester,
        Scaffold(
          body: Builder(builder: (c) {
            ctx = c;
            return const SizedBox();
          }),
          bottomNavigationBar: FestivalStickyContact(experience: experience),
        ),
      );
      await pumpFrames(tester, frames: 3);
      openFestivalCallback(ctx, experience, pooja: 'Durga Puja', title: 'Call me back');
      await pumpFrames(tester, frames: 5);
      expect(find.byType(QuickLeadForm), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('FestivalNudges wraps a page without breaking it', (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await pumpApp(
        tester,
        Scaffold(
          body: FestivalNudges(
            experience: experience,
            pageType: 'home',
            scrollController: scroll,
            child: ListView(controller: scroll, children: const [SizedBox(height: 3000, child: Text('content'))]),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 30));
      scroll.jumpTo(2000);
      await tester.pump(const Duration(seconds: 30));
      expect(find.text('content'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('useFestival reads the provider (override)', (tester) async {
      await pumpApp(
        tester,
        page(const GlobalFestivalStrip(experience: null)),
        overrides: [festivalExperienceProvider.overrideWith((ref, key) async => experience)],
      );
      await pumpFrames(tester);
      await unmount(tester);
    });
  });

  group('FestivalLandingScreen', () {
    testWidgets('renders every section type', (tester) async {
      await pumpApp(
        tester,
        const FestivalLandingScreen(slug: 'navratri-2026'),
        overrides: [
          festivalLandingProvider.overrideWith((ref, slug) async => landing),
          festivalExperienceProvider.overrideWith((ref, key) async => experience),
        ],
      );
      await pumpFrames(tester, frames: 10);
      expect(textAnywhere('Celebrate'), findsWidgets);
      await scrollThrough(tester, steps: 40, by: 400);
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });

    testWidgets('ended campaign shows the concluded banner', (tester) async {
      await pumpApp(
        tester,
        const FestivalLandingScreen(slug: 'navratri-2026'),
        overrides: [
          festivalLandingProvider.overrideWith((ref, slug) async => {...landing, 'campaign': {...campaign, 'state': 'ended'}}),
        ],
      );
      await pumpFrames(tester, frames: 10);
      expect(textAnywhere('has concluded'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('unknown festival shows 404', (tester) async {
      await pumpApp(tester, const FestivalLandingScreen(slug: 'nope'));
      await pumpFrames(tester, frames: 10);
      expect(find.text('404'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('FestivalLeadForm renders its config', (tester) async {
      await pumpApp(tester, const Scaffold(body: SingleChildScrollView(child: FestivalLeadForm(config: {'title': 'Get a call back'}, festivalName: 'Navratri'))));
      await pumpFrames(tester);
      expect(find.byType(TextField), findsWidgets);
      await unmount(tester);
    });
  });

  group('enquiry pages', () {
    for (final file in [null, 'book-iyer', 'book-pandit', 'book-purohit', 'griha-pravesh-pooja', 'satyanarayan-landing', 'shrad-death']) {
      testWidgets('EnquiryPage(${file ?? 'default'}) renders top to bottom', (tester) async {
        await pumpApp(tester, EnquiryPage(dataFile: file));
        await pumpFrames(tester, frames: 10);
        await scrollThrough(tester, steps: 40, by: 500);
        expect(tester.takeException(), isNull);
        await unmount(tester);
      });
    }

    testWidgets('ThankYouPage', (tester) async {
      await pumpApp(tester, const ThankYouPage());
      await pumpFrames(tester);
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });
  });
}
