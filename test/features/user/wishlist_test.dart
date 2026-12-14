import 'package:bmp_app/core/storage/cookies.dart';
import 'package:bmp_app/features/user/wishlist_empty_state.dart';
import 'package:bmp_app/features/user/wishlist_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/harness.dart';

void main() {
  setUpAll(setUpHarness);
  setUp(resetHarness);

  group('WishlistEmptyState', () {
    Future<List<String>> pumpState(
      WidgetTester tester, {
      required bool failed,
    }) async {
      final taps = <String>[];
      await pumpWidget(
        tester,
        SingleChildScrollView(
          child: WishlistEmptyState(
            failed: failed,
            onExplore: () => taps.add('explore'),
            onRetry: () => taps.add('retry'),
            onChat: () => taps.add('chat'),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      return taps;
    }

    testWidgets('empty wishlist invites exploring', (tester) async {
      final taps = await pumpState(tester, failed: false);
      await tester.tap(find.text('Explore Pujas'));
      expect(find.text('Retry'), findsNothing);
      expect(taps, ['explore']);
      await unmount(tester);
    });

    testWidgets('failed load offers Retry', (tester) async {
      final taps = await pumpState(tester, failed: true);
      await tester.tap(find.text('Retry'));
      expect(find.text('Explore Pujas'), findsNothing);
      expect(taps, ['retry']);
      await unmount(tester);
    });
  });

  group('wishlistProvider', () {
    Map<String, dynamic> entry(String id, String poojaId) => {
      '_id': id,
      'pooja': [
        {'_id': poojaId},
      ],
    };

    // Listened to, as the app's widgets do: an unlistened provider is paused.
    ProviderContainer container() {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.listen(wishlistProvider, (_, _) {});
      return c;
    }

    ProviderContainer signedIn() {
      Cookies.set('accessToken', 'tok');
      return container();
    }

    test('signed out: empty and no request', () async {
      final c = container();
      expect(await c.read(wishlistProvider.future), isEmpty);
      expect(FakeApi.calls, isEmpty);
    });

    test(
      'loads saved poojas, and treats "No Items in Wishlist" as empty',
      () async {
        FakeApi.on('/pooja-wishlist', [
          entry('w1', 'p1'),
          {'_id': 'w2', 'poojaId': 'p2'},
        ], method: 'GET');
        final c = signedIn();
        expect(await c.read(wishlistProvider.future), {'p1': 'w1', 'p2': 'w2'});
        expect(c.read(wishlistProvider.notifier).isSaved('p1'), isTrue);
        expect(
          WishlistNotifier.poojaIdOf({
            'pooja': {'_id': 'x'},
          }),
          'x',
        );

        FakeApi.onReply(
          '/pooja-wishlist',
          (_) => const ApiReply({
            'statusCode': 400,
            'message': 'No Items in Wishlist',
          }),
          method: 'GET',
        );
        c.invalidate(wishlistProvider);
        expect(await c.read(wishlistProvider.future), isEmpty);
      },
    );

    test('toggle adds, then removes with the entry id', () async {
      var saved = <Map<String, dynamic>>[];
      FakeApi.onReply(
        '/pooja-wishlist',
        (_) => ApiReply.ok(saved),
        method: 'GET',
      );
      FakeApi.onReply('/pooja-wishlist', (_) {
        saved = [entry('w9', 'p9')];
        return const ApiReply({
          'statusCode': 200,
          'message': 'Added to wishlist',
        }, status: 201);
      }, method: 'POST');
      FakeApi.onReply(
        '/pooja-wishlist/w9',
        (_) => const ApiReply({'statusCode': 200}),
        method: 'DELETE',
      );
      final c = signedIn();
      await c.read(wishlistProvider.future);
      final n = c.read(wishlistProvider.notifier);

      await n.toggle({'_id': 'p9'});
      expect(c.read(wishlistProvider).value, {'p9': 'w9'});

      await n.toggle({'_id': 'p9'});
      expect(c.read(wishlistProvider).value, isEmpty);
      expect(
        FakeApi.where('/pooja-wishlist/w9', method: 'DELETE'),
        hasLength(1),
      );
    });

    test('a rejected add or remove rolls back', () async {
      FakeApi.on('/pooja-wishlist', [entry('w1', 'p1')], method: 'GET');
      FakeApi.onReply(
        '/pooja-wishlist',
        (_) => const ApiReply({
          'statusCode': 400,
          'error': 'Already saved',
        }, status: 201),
        method: 'POST',
      );
      FakeApi.onReply(
        '/pooja-wishlist/w1',
        (_) => ApiReply.error(500),
        method: 'DELETE',
      );
      final c = signedIn();
      await c.read(wishlistProvider.future);
      final n = c.read(wishlistProvider.notifier);

      await n.add({'_id': 'p2'});
      expect(n.isSaved('p2'), isFalse);
      await n.remove('p1');
      expect(n.isSaved('p1'), isTrue);
      await n.remove('unknown');
      expect(FakeApi.where('/pooja-wishlist/', method: 'DELETE'), hasLength(1));
    });
  });

  testWidgets('heart shows saved state and toggles', (tester) async {
    Cookies.set('accessToken', 'tok');
    FakeApi.on('/pooja-wishlist', [
      {'_id': 'w1', 'poojaId': 'p1'},
    ], method: 'GET');
    FakeApi.onReply(
      '/pooja-wishlist/w1',
      (_) => const ApiReply({'statusCode': 200}),
      method: 'DELETE',
    );
    await pumpApp(
      tester,
      const Scaffold(
        body: Center(child: WishlistHeartButton(pooja: {'_id': 'p1'})),
      ),
      settle: false,
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await pumpFrames(tester, frames: 4);
    expect(find.bySemanticsLabel('Remove from wishlist'), findsOneWidget);
    expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);

    await tester.tap(find.byType(WishlistHeartButton));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await pumpFrames(tester, frames: 6);
    expect(find.bySemanticsLabel('Add to wishlist'), findsOneWidget);
    await unmount(tester);
  });
}
