import 'package:bmp_app/core/utils/nav.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/harness.dart';

void main() {
  setUpAll(setUpHarness);
  setUp(resetHarness);

  Future<BuildContext> host(WidgetTester tester, {Widget? body}) async {
    late BuildContext ctx;
    await pumpApp(
      tester,
      SectionAnchors(
        child: Builder(builder: (c) {
          ctx = c;
          return Scaffold(body: body ?? const SizedBox());
        }),
      ),
    );
    return ctx;
  }

  group('goHref', () {
    testWidgets('null / empty does nothing', (tester) async {
      final ctx = await host(tester);
      goHref(ctx, null);
      goHref(ctx, '');
      await tester.pump();
      expect(navigations, ['/']);
      expect(launcher.launched, isEmpty);
    });

    testWidgets('site paths push the matching route', (tester) async {
      final ctx = await host(tester);
      goHref(ctx, '/about-us');
      await pumpFrames(tester, frames: 2);
      expect(find.text('route:/about-us'), findsOneWidget);
    });

    testWidgets('relative paths get a leading slash', (tester) async {
      final ctx = await host(tester);
      goHref(ctx, 'faq');
      await pumpFrames(tester, frames: 2);
      expect(find.text('route:/faq'), findsOneWidget);
    });

    testWidgets('website URLs open in the app', (tester) async {
      final ctx = await host(tester);
      goHref(ctx, 'https://www.bookmypoojaonline.com/contact-us');
      await pumpFrames(tester, frames: 2);
      expect(find.text('route:/contact-us'), findsOneWidget);
      expect(launcher.launched, isEmpty);
    });

    testWidgets('tel:, mailto: and other URLs open externally', (tester) async {
      final ctx = await host(tester);
      goHref(ctx, 'tel:+911');
      goHref(ctx, 'mailto:a@b.c');
      goHref(ctx, 'https://example.com/x');
      await pumpFrames(tester, frames: 2);
      expect(launcher.launched, ['tel:+911', 'mailto:a@b.c', 'https://example.com/x']);
    });

    testWidgets('#id scrolls to the anchored section', (tester) async {
      final ctx = await host(
        tester,
        body: ListView(children: [
          const SizedBox(height: 3000),
          Anchor('faq', child: const SizedBox(height: 100, child: Text('FAQ here'))),
          const SizedBox(height: 1000),
        ]),
      );
      final position = tester.state<ScrollableState>(find.byType(Scrollable)).position;
      expect(position.pixels, 0);
      goHref(ctx, '#faq');
      await pumpFrames(tester, frames: 15);
      expect(position.pixels, greaterThan(1000));
      expect(find.text('FAQ here').hitTestable(), findsOneWidget);
    });

    testWidgets('#unknown is ignored', (tester) async {
      final ctx = await host(tester, body: ListView(children: const [SizedBox(height: 3000)]));
      goHref(ctx, '#missing');
      await pumpFrames(tester, frames: 15);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('Anchor without SectionAnchors just renders its child', (tester) async {
    await pumpWidget(tester, const Anchor('x', child: Text('child')));
    expect(find.text('child'), findsOneWidget);
  });

  testWidgets('SectionAnchors keeps one key per id', (tester) async {
    await pumpWidget(tester, const SectionAnchors(child: SizedBox()));
    final state = tester.state<SectionAnchorsState>(find.byType(SectionAnchors));
    expect(identical(state.keyFor('a'), state.keyFor('a')), isTrue);
    expect(state.keyFor('a'), isNot(state.keyFor('b')));
  });
}
