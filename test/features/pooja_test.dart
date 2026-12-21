import 'package:bmp_app/core/storage/cookies.dart';
import 'package:bmp_app/core/utils/ritual_steps.dart';
import 'package:bmp_app/core/widgets/site_image.dart';
import 'package:bmp_app/features/booking/coupon_picker.dart';
import 'package:bmp_app/features/pooja/category_index_page.dart';
import 'package:bmp_app/features/pooja/enquiry_nudge.dart';
import 'package:bmp_app/features/pooja/inline_checkout.dart';
import 'package:bmp_app/features/pooja/listing_decor.dart';
import 'package:bmp_app/features/pooja/listing_widgets.dart';
import 'package:bmp_app/features/pooja/pdp_widgets.dart';
import 'package:bmp_app/features/pooja/pooja_detail_page.dart';
import 'package:bmp_app/features/pooja/pooja_listing_page.dart';
import 'package:bmp_app/features/user/wishlist_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fixtures.dart';
import '../helpers/harness.dart';

final packages = {
  '_id': 'pkg-1',
  'basic': {
    'price': 2100,
    'inclusions': [{'name': 'Samagri'}],
    'numberOfPandits': 1,
    'numberOfDays': 1,
    'description': [{'name': 'One pandit, 2 hours'}],
  },
  'standard': {'price': 3100, 'inclusions': [{'name': 'Samagri'}, {'name': 'Flowers'}], 'note': 'Most booked'},
  'premium': {'price': 5100, 'inclusions': [{'name': 'Everything'}]},
};

Map<String, dynamic> detailPooja() => {
      ...pooja(1),
      'packages': 'pkg-1',
      'poojaFAQ': ['f1'],
    };

void routePdp() {
  FakeApi.on('/pooja?slug=satyanarayan-puja-1', [detailPooja()]);
  FakeApi.on('pooja-package-map/resolve', {'packageId': 'pkg-1'});
  FakeApi.on('/pooja-packages/pkg-1', [packages]);
  FakeApi.on('/pooja-faq', [
    {'_id': 'f1', 'question': 'How long does it take?', 'answer': 'About two hours.'},
  ]);
  FakeApi.on('/pooja-reviews/', [
    {'_id': 'r1', 'comment': 'Very peaceful puja', 'rating': 5, 'userName': 'Asha', 'createdAt': '2026-01-05T10:00:00Z'},
  ]);
}

void main() {
  setUpAll(setUpHarness);
  setUp(() async {
    await resetHarness();
    routeCommon();
    FakeApi.on('/categories/subcategories', categories);
    FakeApi.onReply('/pooja?page', (_) => ApiReply({'statusCode': 200, 'body': [pooja(1), pooja(2), pooja(3)], 'totalCount': 3}));
  });

  group('PoojaListingPage', () {
    testWidgets('lists poojas for the city/language and opens one', (tester) async {
      await pumpApp(tester, const PoojaListingPage(language: 'hindi', location: 'bangalore'));
      await pumpFrames(tester, frames: 15);
      final call = FakeApi.where('/pooja?page').first;
      expect(call.uri.toString(), contains('loc-blr'));
      expect(call.uri.toString(), contains('lang-hi'));
      expect(textAnywhere('Satyanarayan Puja 1'), findsWidgets);
      await tester.tap(textAnywhere('Satyanarayan Puja 1').first);
      await pumpFrames(tester, frames: 4);
      expect(find.text('route:/hindi/bangalore/pooja/satyanarayan-puja-1'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('empty result shows the empty state', (tester) async {
      FakeApi.onReply('/pooja?page', (_) => const ApiReply({'statusCode': 200, 'body': [], 'totalCount': 0}));
      await pumpApp(tester, const PoojaListingPage(language: 'hindi', location: 'bangalore'));
      await pumpFrames(tester, frames: 15);
      await scrollThrough(tester, steps: 5);
      expect(find.text('No pooja items found for the selected criteria'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('category listing filters by category', (tester) async {
      await pumpApp(tester, const PoojaListingPage(language: 'hindi', location: 'pune', categorySlug: 'havan'));
      await pumpFrames(tester, frames: 15);
      expect(FakeApi.where('/pooja?page'), isNotEmpty);
      await scrollThrough(tester);
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });

    testWidgets('a network error does not crash the page', (tester) async {
      FakeApi.onReply('/pooja?page', (_) => ApiReply.error(500));
      await pumpApp(tester, const PoojaListingPage(language: 'hindi', location: 'bangalore'));
      await pumpFrames(tester, frames: 15);
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });
  });

  testWidgets('CategoryIndexPage lists categories', (tester) async {
    await pumpApp(tester, const CategoryIndexPage(language: 'hindi', location: 'bangalore'));
    await pumpFrames(tester, frames: 15);
    expect(textAnywhere('Griha Pravesh'), findsWidgets);
    // Only the image is tappable on a category card.
    final card = find.byWidgetPredicate((w) => w is SiteImage && w.src == 'https://cdn.test/havan.jpg');
    await tester.ensureVisible(card);
    await tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 5));
    await tester.tap(card);
    await pumpFrames(tester, frames: 4);
    expect(navigations.last, endsWith('/category/havan'));
    await unmount(tester);
  });

  group('PoojaDetailPage', () {
    setUp(routePdp);

    testWidgets('loads pooja, packages, FAQs and reviews', (tester) async {
      await pumpApp(tester, const PoojaDetailPage(language: 'hindi', location: 'bangalore', slug: 'satyanarayan-puja-1'));
      await pumpFrames(tester, frames: 20);
      expect(textAnywhere('Satyanarayan Puja 1'), findsWidgets);
      final single = FakeApi.where('/pooja?slug').single.uri.toString();
      expect(single, contains('language=lang-hi'));
      expect(single, contains('location=loc-blr'));
      expect(FakeApi.where('/pooja-packages/pkg-1'), hasLength(1));
      expect(FakeApi.where('/pooja-faq').single.uri.toString(), contains('ids=f1'));
      await scrollThrough(tester, steps: 40, by: 400);
      expect(textAnywhere('How long does it take?'), findsWidgets);
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });

    testWidgets('unknown city/language renders without data', (tester) async {
      await pumpApp(tester, const PoojaDetailPage(language: 'klingon', location: 'mars', slug: 'x'));
      await pumpFrames(tester, frames: 10);
      expect(FakeApi.where('/pooja?slug'), isEmpty);
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });

    testWidgets('missing pooja renders the not-found state', (tester) async {
      FakeApi.on('/pooja?slug=gone', []);
      await pumpApp(tester, const PoojaDetailPage(language: 'hindi', location: 'bangalore', slug: 'gone'));
      await pumpFrames(tester, frames: 10);
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });

    testWidgets('E-Pooja asks for e-pooja packages and FAQs', (tester) async {
      FakeApi.on('/pooja?slug=satyanarayan-puja-1', [detailPooja()]);
      await pumpApp(tester, const PoojaDetailPage(language: 'hindi', location: 'e-pooja', slug: 'satyanarayan-puja-1'));
      await pumpFrames(tester, frames: 20);
      expect(FakeApi.where('/pooja-packages/pkg-1').single.uri.toString(), contains('type-of-pooja=e-pooja'));
      expect(FakeApi.where('/pooja-faq').single.uri.toString(), contains('pooja-type=e-pooja'));
      await unmount(tester);
    });
  });

  group('PDP widgets', () {
    testWidgets('PoojaPackageCard: price, know more, book now', (tester) async {
      var know = 0, book = 0;
      await pumpApp(
        tester,
        Scaffold(
          body: SingleChildScrollView(
            child: Column(children: [
              PoojaPackageCard(packageData: packages['standard']! as Map<String, dynamic>, packageName: 'Standard', recommended: true, onKnowMore: () => know++, onBookNow: () => book++),
              PoojaPackageCard(packageData: const {'price': 0}, packageName: 'Premium', onKnowMore: () {}, onBookNow: () {}),
            ]),
          ),
        ),
      );
      expect(textAnywhere('3,100'), findsWidgets);
      expect(textAnywhere('Recommended'), findsWidgets);
      await tester.tap(textAnywhere('Book Now').first);
      await tester.tap(textAnywhere('Know More').first);
      expect((know, book), (1, 1));
      await unmount(tester);
    });

    testWidgets('showKnowMore lists inclusions', (tester) async {
      late BuildContext ctx;
      await pumpApp(tester, Scaffold(body: Builder(builder: (c) {
        ctx = c;
        return const SizedBox();
      })));
      showKnowMore(ctx, packages['basic']! as Map<String, dynamic>, 'Basic', pooja(1));
      await pumpFrames(tester, frames: 5);
      expect(textAnywhere('2,100'), findsWidgets);
      expect(textAnywhere('Samagri'), findsWidgets);
      expect(textAnywhere('No of Pandits:'), findsWidgets);
      await unmount(tester);
    });

    testWidgets('showQuoteModal and showLeadDownloadForm open', (tester) async {
      late BuildContext ctx;
      await pumpApp(tester, Scaffold(body: Builder(builder: (c) {
        ctx = c;
        return const SizedBox();
      })));
      showQuoteModal(ctx, pooja(1));
      await pumpFrames(tester, frames: 5);
      expect(find.byType(TextField), findsWidgets);
      Navigator.of(ctx).pop();
      await pumpFrames(tester, frames: 5);
      await unmount(tester);
    });

    testWidgets('StarRow fills up to the rating', (tester) async {
      await pumpWidget(tester, const StarRow(rating: 3));
      expect(find.text('★'), findsNWidgets(5));
    });

    testWidgets('FaqAccordion2 with custom keys', (tester) async {
      await pumpWidget(tester, const SingleChildScrollView(child: FaqAccordion2(items: [{'q': 'Why?', 'a': 'Because.'}], questionKey: 'q', answerKey: 'a')));
      await tester.tap(textAnywhere('Why?').first);
      await tester.pumpAndSettle();
      expect(textAnywhere('Because.'), findsWidgets);
    });

    testWidgets('PoojaReviews loads the first page', (tester) async {
      routePdp();
      await pumpApp(tester, const Scaffold(body: SingleChildScrollView(child: PoojaReviews(poojaId: 'pooja-1'))));
      await pumpFrames(tester);
      expect(FakeApi.where('/pooja-reviews/pooja-1'), isNotEmpty);
      expect(textAnywhere('Very peaceful puja'), findsWidgets);
      await unmount(tester);
    });

    testWidgets('PoojaGallery, PdpFactChips, PromiseGrid, RitualTimeline', (tester) async {
      var share = 0;
      await pumpApp(
        tester,
        Scaffold(
          body: SingleChildScrollView(
            child: Column(children: [
              PoojaGallery(media: pooja(1)['media'] as List<Map<String, dynamic>>, pooja: pooja(1), onShare: () => share++),
              const PdpFactChips(fromPrice: 2100, language: 'hindi', city: 'pune'),
              const PromiseGrid(),
              RitualTimeline(steps: extractRitualSteps(pooja(1)['description'] as String)!, poojaName: 'Satyanarayan Puja'),
            ]),
          ),
        ),
      );
      await pumpFrames(tester);
      expect(textAnywhere('Ganesh Puja'), findsWidgets);
      expect(textAnywhere('Pune'), findsWidgets);
      await unmount(tester);
    });

    testWidgets('PdpStickyBookBar books and hides', (tester) async {
      var booked = 0;
      await pumpApp(tester, Scaffold(bottomNavigationBar: PdpStickyBookBar(startingPrice: 2100, poojaName: 'Havan', hidden: false, onBookNow: () => booked++, pageReference: '/x')));
      await pumpFrames(tester, frames: 4);
      await tester.tap(textAnywhere('Book').last);
      expect(booked, 1);
      await pumpApp(tester, Scaffold(bottomNavigationBar: PdpStickyBookBar(startingPrice: null, poojaName: 'Havan', hidden: true, onBookNow: () {}, pageReference: '/x')));
      await pumpFrames(tester, frames: 4);
      await unmount(tester);
    });

    testWidgets('RecentBookingToast shows recent orders when not paused', (tester) async {
      await pumpApp(tester, Scaffold(body: Stack(children: [RecentBookingToast(latestOrders: const [{'userName': 'Kiran', 'poojaName': 'Havan', 'locationName': 'Pune'}], paused: () => false)])));
      await tester.pump(const Duration(seconds: 15));
      await unmount(tester);
    });
  });

  group('listing widgets', () {
    testWidgets('PoojaCard and PoojaListTile', (tester) async {
      var taps = 0;
      await pumpApp(
        tester,
        Scaffold(
          body: ListView(children: [
            // The listing grid puts two cards side by side at their natural height.
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: PoojaCard(pooja: pooja(1), language: 'hindi', location: 'pune', onTap: () => taps++)),
              const SizedBox(width: 12),
              const Expanded(child: SizedBox()),
            ]),
            PoojaListTile(pooja: pooja(2), onTap: () => taps++),
          ]),
        ),
      );
      await pumpFrames(tester, frames: 4);
      await tester.tap(textAnywhere('Satyanarayan Puja 1').first);
      await tester.tap(textAnywhere('Satyanarayan Puja 2').first);
      expect(taps, 2);
      await unmount(tester);
    });

    testWidgets('wishlist on a card needs sign-in; signed in it posts', (tester) async {
      await pumpApp(tester, Scaffold(body: SingleChildScrollView(child: Row(children: [Expanded(child: PoojaCard(pooja: pooja(1), onTap: () {})), const Spacer()]))));
      await pumpFrames(tester, frames: 4);
      final heart = find.bySemanticsLabel(RegExp('wishlist', caseSensitive: false));
      if (heart.evaluate().isNotEmpty) {
        await tester.tap(heart.first);
        await pumpFrames(tester, frames: 4);
        expect(find.textContaining('not logged in'), findsOneWidget);
      }
      Cookies.set('accessToken', 'tok');
      FakeApi.onReply('/pooja-wishlist', (_) => const ApiReply({'statusCode': 200, 'message': 'Added to wishlist'}, status: 201), method: 'POST');
      final wishlist = ProviderScope.containerOf(tester.element(find.byType(PoojaCard).first)).read(wishlistProvider.notifier);
      await tester.runAsync(() => wishlist.add(pooja(1)));
      expect(FakeApi.where('/pooja-wishlist', method: 'POST').single.data, {'poojaId': 'pooja-1'});
      await unmount(tester);
    });

    testWidgets('shimmers render', (tester) async {
      await pumpWidget(tester, const Column(children: [Expanded(child: PoojaShimmer()), PoojaListShimmer()]));
      await tester.pump(const Duration(seconds: 1));
      await unmount(tester);
    });

    testWidgets('PaginationBar changes page', (tester) async {
      final pages = <int>[];
      await pumpWidget(tester, PaginationBar(nPages: 5, currentPage: 2, onPageChange: pages.add));
      await tester.tap(find.text('3'));
      expect(pages, [3]);
    });

    testWidgets('FilterBar and ActiveFilters callbacks', (tester) async {
      final events = <String>[];
      final filters = ListingFilters(categories: ['havan'], search: 'puja', durations: ['1-2 hours']);
      await pumpApp(
        tester,
        Scaffold(
          body: SingleChildScrollView(
            child: Column(children: [
              FilterBar(
                categories: categories,
                filters: filters,
                onCategoryToggle: (c) => events.add('cat:$c'),
                onPriceChange: (_) => events.add('price'),
                onSortChange: (s) => events.add('sort:$s'),
                onClearAll: () => events.add('clear'),
              ),
              ActiveFilters(
                filters: filters,
                onClearSearch: () => events.add('clearSearch'),
                onRemoveCategory: (c) => events.add('rmCat:$c'),
                onRemoveDuration: (d) => events.add('rmDur:$d'),
                onResetPrice: () => events.add('resetPrice'),
                onClearAll: () => events.add('clearAll'),
              ),
            ]),
          ),
        ),
      );
      await pumpFrames(tester, frames: 3);
      expect(tester.takeException(), isNull);
      await unmount(tester);
    });

    testWidgets('FestivalCollection is empty without a festival', (tester) async {
      await pumpWidget(tester, const FestivalCollection(experience: null, slotKey: 'listing.collection.card'));
      expect(tester.takeException(), isNull);
    });
  });

  group('listing decor', () {
    testWidgets('header band, swastik, chips and trust band', (tester) async {
      final toggled = <String>[];
      await pumpApp(
        tester,
        Scaffold(
          body: SingleChildScrollView(
            child: Column(children: [
              const ListingHeaderBand(child: Text('Header')),
              const AnimatedSwastik(size: 60),
              CategoryChips(categories: categories, selected: const ['havan'], onToggle: toggled.add),
              const TrustBand(language: 'hindi', location: 'pune', pageReference: '/hindi/pune/pooja'),
            ]),
          ),
        ),
      );
      await pumpFrames(tester, frames: 4);
      expect(find.text('Header'), findsOneWidget);
      await tester.tap(textAnywhere('Griha Pravesh').first);
      expect(toggled, ['griha-pravesh']);
      await unmount(tester);
    });
  });

  testWidgets('PoojaEnquiryNudge stays hidden while suppressed', (tester) async {
    await pumpApp(
      tester,
      Scaffold(
        body: PoojaEnquiryNudge(
          poojaName: 'Havan',
          poojaSlug: 'havan',
          language: 'hindi',
          location: 'pune',
          packages: const [],
          suppressed: () => true,
          pageUrl: '/hindi/pune/pooja/havan',
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 60));
    expect(tester.takeException(), isNull);
    await unmount(tester);
  });

  Future<void> pumpNudge(WidgetTester tester) async {
    await pumpApp(
      tester,
      Scaffold(
        body: PoojaEnquiryNudge(
          poojaName: 'Havan',
          poojaSlug: 'havan',
          language: 'hindi',
          location: 'pune',
          packages: const ['Basic', 'Premium'],
          suppressed: () => false,
          pageUrl: '/hindi/pune/pooja/havan',
        ),
      ),
    );
    await tester.pump(const Duration(seconds: PoojaEnquiryNudge.dwellSeconds + 1));
    await tester.pump(const Duration(milliseconds: 400));
  }

  Future<void> fillNudge(WidgetTester tester) async {
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(1), '12345');
    await tester.pump();
    expect(find.text('Enter a valid 10-digit mobile number.'), findsOneWidget);
    await tester.enterText(fields.at(0), 'Asha Rao');
    await tester.enterText(fields.at(1), '9876543210');
    await tester.tap(find.text('This week'));
    await tester.tap(find.text('Premium'));
    await tester.pump();
    final send = find.text('Get a free call back');
    await tester.ensureVisible(send);
    await tester.tap(send);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('PoojaEnquiryNudge asks after the dwell and sends a lead', (tester) async {
    FakeApi.on('/pooja-leads/crm/generic', null);
    await pumpNudge(tester);
    expect(find.text('Planning your Havan?'), findsOneWidget);
    expect(find.textContaining('नमस्ते'), findsOneWidget);
    await fillNudge(tester);
    final lead = FakeApi.where('/pooja-leads/crm/generic').single.data as Map;
    expect(lead['pooja-enquired'], 'Havan');
    expect(lead['webPageLink'], '/hindi/pune/pooja/havan');
    expect(find.text('Thank you, Asha!'), findsOneWidget);
    expect(PoojaEnquiryNudge.recentlySubmitted(), isTrue);
    await unmount(tester);
  });

  testWidgets('PoojaEnquiryNudge offers WhatsApp or a call when the lead fails', (tester) async {
    FakeApi.onReply('/pooja-leads/crm/generic', (_) => ApiReply.error(500));
    await pumpNudge(tester);
    await fillNudge(tester);
    expect(find.textContaining("We couldn't send your request."), findsOneWidget);
    expect(PoojaEnquiryNudge.recentlySubmitted(), isFalse);
    await unmount(tester);
  });

  testWidgets('inline checkout opens on the date/slot step', (tester) async {
    Cookies.set('accessToken', 'tok');
    FakeApi.on('/auth', user, method: 'GET');
    FakeApi.on('/pooja-users/address', []);
    FakeApi.on('/pooja-slot-restrictions/available-slots', {'availableSlots': ['Morning (8AM to 9AM)']});
    late BuildContext ctx;
    await pumpApp(tester, Scaffold(body: Builder(builder: (c) {
      ctx = c;
      return const SizedBox();
    })));
    openInlineCheckout(
      ctx,
      bookingPackage: {...(packages['basic']! as Map<String, dynamic>), 'packageName': 'basic', 'packageId': 'pkg-1'},
      poojaData: detailPooja(),
      selectedLocation: 'bangalore',
      selectedLanguage: 'hindi',
      selectedLocationId: 'loc-blr',
      selectedLanguageId: 'lang-hi',
    );
    await pumpFrames(tester, frames: 10);
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(tester.takeException(), isNull);
    await unmount(tester);
  });

  group('inline checkout coupon', () {
    const coupon = {'_id': 'k1', 'couponName': 'APP100', 'amount': 100, 'couponType': 2};

    /// Walks the sheet to the payment step.
    Future<void> openPayment(WidgetTester tester) async {
      Cookies.set('accessToken', 'tok');
      FakeApi.on('/auth', {...user, 'isPhoneVerified': true}, method: 'GET');
      FakeApi.on('/pooja-users/address', [
        {'_id': 'addr-1', 'name': 'Asha', 'areaLocation': 'Indiranagar', 'city': 'Bangalore'},
      ]);
      FakeApi.on('/pooja-cart', {'_id': 'cart-1'}, method: 'POST', status: 201);
      FakeApi.on('/pooja-cart/cart-1', [
        {
          '_id': 'cart-1',
          'location': 'loc-blr',
          'amounts': {
            'fullPayment': {'amount': 2000, 'gstAmount': 100},
            'partialPayment': {'amount': 500, 'gstAmount': 25},
          },
        },
      ], method: 'GET');
      late BuildContext ctx;
      await pumpApp(tester, Scaffold(body: Builder(builder: (c) {
        ctx = c;
        return const SizedBox();
      })));
      openInlineCheckout(
        ctx,
        bookingPackage: {'packageType': 'basic', 'packageData': packages['basic'], 'packageId': 'pkg-1', 'poojaId': 'p1'},
        poojaData: detailPooja(),
        selectedLocation: 'bangalore',
        selectedLanguage: 'hindi',
        selectedLocationId: 'loc-blr',
        selectedLanguageId: 'lang-hi',
      );
      await pumpFrames(tester, frames: 10);
      await tester.tap(find.text('Let us pick an auspicious date'));
      await pumpFrames(tester, frames: 2);
      await tester.tap(find.text('Continue to Details →'));
      await pumpFrames(tester, frames: 6);
      await tester.tap(find.text('Review Payment →'));
      await pumpFrames(tester, frames: 4);
    }

    Future<void> openCoupons(WidgetTester tester) async {
      final entry = find.text('Apply coupon');
      await tester.ensureVisible(entry);
      await tester.tap(entry);
      await pumpFrames(tester, frames: 6);
    }

    Future<void> apply(WidgetTester tester) async {
      await tester.enterText(find.widgetWithText(TextField, 'Enter coupon code'), 'app100');
      await pumpFrames(tester, frames: 2);
      await tester.tap(find.text('APPLY').first);
      await pumpFrames(tester, frames: 8);
    }

    /// In the sheet itself: a toast would be hidden behind it.
    Finder inSheet(String text) => find.descendant(of: find.byType(BottomSheet), matching: find.text(text));

    testWidgets('refusals show the backend message in the sheet', (tester) async {
      const web = 'This offer is only available on the website';
      const min = 'This offer is valid on bookings of ₹5,000 or more';
      await openPayment(tester);

      FakeApi.onReply('coupons/validate', (_) => ApiReply.refused(web));
      await openCoupons(tester);
      await apply(tester);
      expect(inSheet(web), findsOneWidget);
      expect(FakeApi.where('coupons/validate').single.data, {'couponCode': 'APP100'});

      FakeApi.on('coupons/validate', coupon, status: 201);
      FakeApi.onReply('/payment-method', (_) => ApiReply.refused(min));
      await apply(tester);
      expect(inSheet(web), findsNothing);
      expect(inSheet(min), findsOneWidget);
      expect(find.text('Partial Pay'), findsOneWidget, reason: 'no coupon, so partial stays available');
      await unmount(tester);
    });

    testWidgets('many coupons: one strip, the rest in a scrolling sheet', (tester) async {
      const used = 'You have already used this offer';
      FakeApi.on('coupons/offers', [
        {'_id': 'big', 'couponName': 'BIG900', 'amount': 900, 'couponType': 0, 'minOrderAmount': 5000},
        {'_id': 'prem', 'couponName': 'PREM800', 'amount': 800, 'couponType': 0, 'allowedPackageTypes': ['premium']},
        {'_id': 'best', 'couponName': 'BEST300', 'amount': 300, 'couponType': 0, 'terms': 'Full payment only.\n\nOne use per customer.'},
        {'_id': 'ten', 'couponName': 'TEN', 'amount': 10, 'couponType': 1, 'maxDiscount': 500},
        for (var i = 0; i < 20; i++) {'_id': 'x$i', 'couponName': 'EXTRA$i', 'amount': 5, 'couponType': 0},
      ]);
      await openPayment(tester);
      // Worth most among those this cart qualifies for (booking value 2000).
      expect(find.textContaining('with BEST300'), findsOneWidget);
      expect(find.text('APPLY'), findsOneWidget);
      expect(tester.getSize(find.byType(CouponPicker)).height, lessThan(120));

      FakeApi.onReply('/payment-method', (_) => ApiReply.refused(used));
      await tester.ensureVisible(find.byType(CouponPicker));
      await tester.tap(find.text('APPLY'));
      await pumpFrames(tester, frames: 4);
      expect(find.text(used), findsOneWidget);

      await tester.ensureVisible(find.text('View all 24 coupons'));
      await tester.tap(find.text('View all 24 coupons'));
      await pumpFrames(tester, frames: 8);
      expect(find.text('Available coupons (24)'), findsOneWidget);
      expect(find.text('Min. booking ₹5,000'), findsOneWidget);

      final list = find.descendant(of: find.byType(ListView).last, matching: find.byType(Scrollable)).first;
      await tester.scrollUntilVisible(find.text('Terms & Conditions'), 100, scrollable: list);
      await tester.tap(find.text('Terms & Conditions'));
      await pumpFrames(tester, frames: 2);
      expect(find.text('One use per customer.'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('EXTRA19'), 300, scrollable: list);
      expect(find.text('Enter coupon code'), findsOneWidget, reason: 'the code field stays put');

      FakeApi.on('/payment-method', {}, status: 201);
      await tester.tap(find.text('APPLY').last);
      await pumpFrames(tester, frames: 8);
      expect((FakeApi.where('/payment-method').last.data! as Map)['couponId'], startsWith('x'));
      expect(find.text('Available coupons (24)'), findsNothing);
      expect(inSheet('Remove'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('coupons are off while partial pay is selected', (tester) async {
      FakeApi.on('coupons/offers', [{...coupon, 'couponType': 0}]);
      await openPayment(tester);
      await tester.tap(find.text('Partial Pay'));
      await pumpFrames(tester, frames: 2);
      expect(find.text('Not available with partial payment'), findsOneWidget);
      await tester.ensureVisible(find.text('Apply coupon'));
      await tester.tap(find.text('Apply coupon'));
      await pumpFrames(tester, frames: 6);
      expect(find.text('Enter coupon code'), findsNothing);
      await unmount(tester);
    });

    testWidgets('once applied, partial pay goes; a refusal at order time is shown', (tester) async {
      const used = 'This offer has already been used on this device';
      FakeApi.on('coupons/validate', coupon, status: 201);
      await openPayment(tester);
      FakeApi.on('/payment-method', {}, status: 201);
      FakeApi.onReply('/orders', (_) => ApiReply.refused(used), method: 'POST');
      expect(find.text('Partial Pay'), findsOneWidget);
      await openCoupons(tester);
      await apply(tester);
      expect(find.text('Partial Pay'), findsNothing);

      await tester.tap(find.textContaining('Place Order'));
      await pumpFrames(tester, frames: 4);
      expect((FakeApi.where('/orders', method: 'POST').single.data! as Map)['paymentType'], 'full');
      expect(inSheet(used), findsOneWidget);
      await unmount(tester);
    });
  });
}
