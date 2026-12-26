import 'package:bmp_app/core/storage/cookies.dart';
import 'package:bmp_app/features/rating/rating_models.dart';
import 'package:bmp_app/features/rating/rating_sheet.dart';
import 'package:bmp_app/features/user/order_detail_page.dart';
import 'package:bmp_app/features/user/orders_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/fixtures.dart';
import '../helpers/harness.dart';

Map<String, dynamic> ctx({bool pandit = true}) => {
  'orderId': 'order-9',
  'poojaId': 'p1',
  'poojaName': 'Satyanarayan Pooja',
  'poojaImage': null,
  'poojaType': 'ONSITE',
  'bookingDate': '23-12-2026',
  'bookingTimeSlot': '10:00 AM',
  'panditName': pandit ? 'Ramesh Sharma' : null,
  'panditAvailable': pandit,
  'balanceDue': 0,
};

void routeContext({bool pandit = true, Map<String, dynamic>? review}) =>
    FakeApi.on('/pooja-reviews/order/order-9', {'context': ctx(pandit: pandit), 'completed': true, 'review': review}, method: 'GET');

/// A page with one button that opens the sheet, so the sheet's Future is awaited.
class _Opener extends StatelessWidget {
  const _Opener(this.source, this.onResult);
  final RatingSource source;
  final ValueChanged<OrderRating?> onResult;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: ElevatedButton(
        onPressed: () async => onResult(await showRatingSheet(context, orderId: 'order-9', source: source)),
        child: const Text('open'),
      ),
    ),
  );
}

Future<void> openSheet(WidgetTester tester, {RatingSource source = RatingSource.orders, ValueChanged<OrderRating?>? onResult}) async {
  await pumpApp(tester, _Opener(source, onResult ?? (_) {}));
  await tester.tap(find.text('open'));
  await pumpFrames(tester, frames: 8);
}

Finder submitButton() => find.text('Submit');

/// The [n]th star (1-based) of the [row]th star picker (0-based).
Finder star(int row, int n) => find.byWidgetPredicate((w) => w is Semantics && (w.properties.label ?? '').contains(': $n of 5')).at(row);

bool submitEnabled(WidgetTester tester) {
  final ink = tester.widget<InkWell>(find.ancestor(of: submitButton(), matching: find.byType(InkWell)).first);
  return ink.onTap != null;
}

void main() {
  setUpAll(setUpHarness);
  setUp(() async {
    await resetHarness();
    routeCommon();
    Cookies.set('accessToken', 'tok');
  });

  group('rating sheet', () {
    testWidgets('pandit shown: no stars pre-selected, submit waits for the pandit rating, tags follow it', (tester) async {
      routeContext();
      OrderRating? result;
      FakeApi.onReply('/pooja-reviews/order/order-9', (c) {
        final d = c.data as Map;
        return ApiReply.ok({
          'review': {...d, 'createdAt': '2026-12-26T10:00:00.000Z'},
          'alreadyRated': false,
        });
      }, method: 'POST');
      await openSheet(tester, onResult: (r) => result = r);

      expect(textAnywhere('Satyanarayan Pooja'), findsWidgets);
      expect(textAnywhere('Pandit Ji: Ramesh Sharma'), findsOneWidget);
      expect(find.text('Tap a star to rate'), findsNWidgets(2));
      expect(find.byIcon(Icons.star_rounded), findsNothing);
      expect(submitEnabled(tester), isFalse);
      expect(find.text('On time'), findsNothing);

      await tester.tap(star(0, 5));
      await pumpFrames(tester, frames: 3);
      expect(find.text('Excellent'), findsOneWidget);
      expect(submitEnabled(tester), isTrue);
      expect(find.text('On time'), findsOneWidget);
      expect(find.text('Came late'), findsNothing);

      await tester.tap(find.text('On time'));
      await tester.tap(find.text('Polite'));
      await pumpFrames(tester, frames: 2);

      // Dropping to 2 stars swaps to the negative tags and clears the picks.
      await tester.tap(star(0, 2));
      await pumpFrames(tester, frames: 2);
      expect(find.text('Poor'), findsOneWidget);
      expect(find.text('Came late'), findsOneWidget);
      expect(find.text('On time'), findsNothing);
      await tester.tap(star(0, 4));
      await pumpFrames(tester, frames: 2);
      await tester.tap(find.text('On time'));
      await pumpFrames(tester, frames: 2);

      await tester.ensureVisible(submitButton());
      await tester.tap(submitButton());
      await pumpFrames(tester, frames: 8);

      final post = FakeApi.where('/pooja-reviews/order/order-9', method: 'POST').single;
      expect(post.data, {
        'panditRating': 4,
        'tags': ['ON_TIME'],
        'source': 'orders',
      });
      expect(find.text('Thank you for your feedback 🙏'), findsOneWidget);
      expect(find.text('Review us on Google'), findsOneWidget);
      expect(find.text('Contact support'), findsNothing);

      final events = FakeApi.where('/pooja-reviews/events').map((c) => (c.data as Map)['event']).toList();
      expect(events, containsAll(['rating_prompt_shown', 'rating_submitted']));
      final submitted = FakeApi.where(
        '/pooja-reviews/events',
      ).map((c) => c.data as Map).firstWhere((d) => d['event'] == 'rating_submitted');
      expect(submitted, {'event': 'rating_submitted', 'orderId': 'order-9', 'source': 'orders', 'stars': 4, 'tagCount': 1});

      await tester.tap(find.text('Review us on Google'));
      await pumpFrames(tester, frames: 2);
      expect(launcher.launched, contains(googleReviewUrl));

      await tester.tap(find.text('Done'));
      await pumpFrames(tester, frames: 6);
      expect(result?.panditRating, 4);
      // The orders list opened it: closing is not a "Not now".
      expect(FakeApi.where('/dismiss'), isEmpty);
      await unmount(tester);
    });

    testWidgets('no pandit: the pooja rating is required; 1–2 stars offer support and still Google', (tester) async {
      routeContext(pandit: false);
      FakeApi.onReply('/pooja-reviews/order/order-9', (c) => ApiReply.ok({'review': c.data, 'alreadyRated': false}), method: 'POST');
      await openSheet(tester);

      expect(find.text('How was Pandit Ji?'), findsNothing);
      expect(find.text('How was your pooja?'), findsOneWidget);
      expect(submitEnabled(tester), isFalse);

      await tester.tap(star(0, 2));
      await pumpFrames(tester, frames: 2);
      await tester.tap(find.text('Felt rushed'));
      await tester.enterText(find.byType(TextField), 'Pandit came late');
      await pumpFrames(tester, frames: 2);
      expect(find.text('16/500'), findsOneWidget);

      await tester.ensureVisible(submitButton());
      await tester.tap(submitButton());
      await pumpFrames(tester, frames: 8);
      final post = FakeApi.where('/pooja-reviews/order/order-9', method: 'POST').single;
      expect(post.data, {
        'poojaRating': 2,
        'tags': ['FELT_RUSHED'],
        'comment': 'Pandit came late',
        'source': 'orders',
      });
      expect(textAnywhere('Our team will contact you.'), findsOneWidget);
      expect(find.text('Contact support'), findsOneWidget);
      expect(find.text('Review us on Google'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('a failed submit keeps everything and Retry sends it again', (tester) async {
      routeContext();
      var attempts = 0;
      FakeApi.onReply('/pooja-reviews/order/order-9', (c) {
        attempts++;
        return attempts == 1 ? ApiReply.error(503, 'Service unavailable') : ApiReply.ok({'review': c.data, 'alreadyRated': false});
      }, method: 'POST');
      await openSheet(tester);

      await tester.tap(star(0, 5));
      await tester.tap(star(1, 3));
      await pumpFrames(tester, frames: 2);
      await tester.tap(find.text('Well prepared'));
      await pumpFrames(tester, frames: 2);
      await tester.ensureVisible(submitButton());
      await tester.tap(submitButton());
      await pumpFrames(tester, frames: 6);

      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Excellent'), findsOneWidget);
      expect(find.text('Okay'), findsOneWidget);
      expect(find.text('Thank you for your feedback 🙏'), findsNothing);

      await tester.ensureVisible(find.text('Retry'));
      await tester.tap(find.text('Retry'));
      await pumpFrames(tester, frames: 8);
      expect(attempts, 2);
      expect(FakeApi.where('/pooja-reviews/order/order-9', method: 'POST').last.data, {
        'panditRating': 5,
        'poojaRating': 3,
        'tags': ['WELL_PREPARED'],
        'source': 'orders',
      });
      expect(find.text('Thank you for your feedback 🙏'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('already rated (e.g. on another device): shows the submitted rating', (tester) async {
      routeContext(
        review: {
          'panditRating': 4,
          'poojaRating': 5,
          'tags': ['ON_TIME'],
          'comment': 'Very nice',
          'createdAt': '2026-12-20T10:00:00.000Z',
        },
      );
      await openSheet(tester, source: RatingSource.push);
      expect(find.text('Your rating'), findsOneWidget);
      expect(find.text('On time'), findsOneWidget);
      expect(textAnywhere('Very nice'), findsOneWidget);
      expect(submitButton(), findsNothing);
      await tester.tap(find.text('Close'));
      await pumpFrames(tester, frames: 6);
      // Nothing to dismiss: the form never showed.
      expect(FakeApi.where('/dismiss'), isEmpty);
      await unmount(tester);
    });

    testWidgets('"Not now" on an automatic prompt is recorded as a dismissal', (tester) async {
      routeContext();
      await openSheet(tester, source: RatingSource.appOpen);
      await tester.ensureVisible(find.text('Not now'));
      await tester.tap(find.text('Not now'));
      await pumpFrames(tester, frames: 8);
      expect(FakeApi.where('/pooja-reviews/order/order-9/dismiss', method: 'POST'), hasLength(1));
      final events = FakeApi.where('/pooja-reviews/events').map((c) => (c.data as Map)['event']).toList();
      expect(events, containsAll(['rating_prompt_shown', 'rating_dismissed']));
      await unmount(tester);
    });

    testWidgets('a load failure offers Retry', (tester) async {
      var calls = 0;
      FakeApi.onReply('/pooja-reviews/order/order-9', (_) {
        calls++;
        return calls == 1 ? ApiReply.error(500) : ApiReply.ok({'context': ctx(), 'completed': true, 'review': null});
      }, method: 'GET');
      await openSheet(tester);
      expect(find.text('Retry'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      await pumpFrames(tester, frames: 6);
      expect(find.text('How was Pandit Ji?'), findsOneWidget);
      await unmount(tester);
    });
  });

  group('order card', () {
    Map<String, dynamic> completed({Map<String, dynamic>? review}) => {
      '_id': 'order-9',
      'receipt': 'BMP-9',
      'pooja': {...pooja(1), 'typeOfPooja': 'offline'},
      'bookingDate': '23-12-2026',
      'bookingTimeSlot': '10:00 AM',
      'poojaOrderStatus': 3,
      'financialBreakdown': {'totalEffectiveAmount': 2100, 'amountPaid': 2100, 'remainingAmount': 0, 'paymentStatus': 'FULL'},
      'review': review,
    };

    testWidgets('completed and unrated: empty stars with "Rate your pooja"', (tester) async {
      var rated = 0;
      await pumpApp(
        tester,
        Scaffold(
          body: SingleChildScrollView(
            child: PoojaOrderCard(order: completed(), onViewDetails: () {}, onPayRemaining: () {}, onRate: () => rated++),
          ),
        ),
      );
      expect(find.text('Write a Review'), findsNothing);
      expect(find.byIcon(Icons.star_rounded), findsNothing);
      await tester.tap(find.text('Rate your pooja'));
      expect(rated, 1);
      await unmount(tester);
    });

    testWidgets('completed and rated: the real rating, tags and comment', (tester) async {
      await pumpApp(
        tester,
        Scaffold(
          body: SingleChildScrollView(
            child: PoojaOrderCard(
              order: completed(
                review: {
                  'panditRating': 3,
                  'poojaRating': null,
                  'tags': ['CAME_LATE'],
                  'comment': 'Late by an hour',
                },
              ),
              onViewDetails: () {},
              onPayRemaining: () {},
            ),
          ),
        ),
      );
      expect(find.text('Rate your pooja'), findsNothing);
      expect(find.byIcon(Icons.star_rounded), findsNWidgets(3));
      expect(find.text('Came late'), findsOneWidget);
      expect(textAnywhere('Late by an hour'), findsOneWidget);
      await unmount(tester);
    });
  });

  group('?type=review (completion push)', () {
    Map<String, dynamic> detail(int status) => {
      '_id': 'order-9',
      'receipt': 'BMP-9',
      'pooja': {...pooja(1), 'typeOfPooja': 'offline'},
      'bookingDate': '23-12-2026',
      'poojaOrderStatus': status,
      'poojaBookingStatus': status == 3 ? 3 : 2,
      'financialBreakdown': {'totalEffectiveAmount': 2100, 'amountPaid': 2100, 'remainingAmount': 0, 'paymentStatus': 'FULL'},
      'review': null,
    };

    testWidgets('a completed order opens the rating sheet', (tester) async {
      FakeApi.on('/orders/user/order-9', [detail(3)]);
      routeContext();
      await pumpApp(tester, const OrderDetailPage(orderId: 'order-9', type: 'review'));
      await pumpFrames(tester, frames: 12);
      expect(find.text('How was Pandit Ji?'), findsOneWidget);
      expect(find.text('Not now'), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('an order that is not completed only says so', (tester) async {
      FakeApi.on('/orders/user/order-9', [detail(2)]);
      await pumpApp(tester, const OrderDetailPage(orderId: 'order-9', type: 'review'));
      await pumpFrames(tester, frames: 12);
      expect(find.text('How was Pandit Ji?'), findsNothing);
      expect(FakeApi.where('/pooja-reviews/order/order-9'), isEmpty);
      await unmount(tester);
    });
  });
}
