import 'package:bmp_app/core/theme/app_colors.dart';
import 'package:bmp_app/core/widgets/ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../helpers/harness.dart';

BoxDecoration _decoration(WidgetTester tester, Finder button) => tester
    .widget<Container>(find.descendant(of: button, matching: find.byType(Container)).first)
    .decoration! as BoxDecoration;

void main() {
  setUpAll(setUpHarness);

  group('AppButton', () {
    testWidgets('tap calls onPressed', (tester) async {
      var taps = 0;
      await pumpWidget(tester, Center(child: AppButton(label: 'Book', onPressed: () => taps++)));
      await tester.tap(find.text('Book'));
      expect(taps, 1);
    });

    testWidgets('disabled (null onPressed) is dimmed and inert', (tester) async {
      await pumpWidget(tester, const Center(child: AppButton(label: 'Off', onPressed: null)));
      expect(tester.widget<Opacity>(find.byType(Opacity).first).opacity, .5);
      expect(tester.widget<InkWell>(find.byType(InkWell)).onTap, isNull);
    });

    testWidgets('loading shows a spinner, is inert but not dimmed', (tester) async {
      var taps = 0;
      await pumpWidget(tester, Center(child: AppButton(label: 'Pay', loading: true, onPressed: () => taps++)));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(tester.widget<Opacity>(find.byType(Opacity).first).opacity, 1);
      await tester.tap(find.text('Pay'));
      expect(taps, 0);
    });

    final variants = {
      BtnVariant.primary: (AppColors.primary, AppColors.primaryForeground, false),
      BtnVariant.destructive: (AppColors.destructive, Colors.white, false),
      BtnVariant.outline: (AppColors.background, AppColors.foreground, true),
      BtnVariant.secondary: (AppColors.secondary, AppColors.foreground, false),
      BtnVariant.ghost: (Colors.transparent, AppColors.foreground, false),
      BtnVariant.link: (Colors.transparent, AppColors.primary, false),
    };
    variants.forEach((v, spec) {
      testWidgets('variant ${v.name} colours', (tester) async {
        await pumpWidget(tester, Center(child: AppButton(label: 'X', variant: v, icon: LucideIcons.star, onPressed: () {})));
        final d = _decoration(tester, find.byType(AppButton));
        expect(d.color, spec.$1);
        expect(d.border != null, spec.$3);
        expect(tester.widget<Icon>(find.byType(Icon)).color, spec.$2);
        expect(tester.widget<Text>(find.text('X')).style?.color, spec.$2);
      });
    });

    final sizes = {BtnSize.md: (40.0, 8.0), BtnSize.sm: (36.0, 8.0), BtnSize.lg: (44.0, 999.0), BtnSize.icon: (40.0, 8.0)};
    sizes.forEach((s, spec) {
      testWidgets('size ${s.name} height ${spec.$1}', (tester) async {
        await pumpWidget(tester, Center(child: AppButton(icon: LucideIcons.x, size: s, onPressed: () {})));
        expect(tester.getSize(find.byType(AppButton)).height, spec.$1);
        expect(_decoration(tester, find.byType(AppButton)).borderRadius, BorderRadius.circular(spec.$2));
        if (s == BtnSize.icon) expect(tester.getSize(find.byType(AppButton)).width, spec.$1);
      });
    });

    testWidgets('overrides: colours, border, radius, height, expand, trailing icon, child', (tester) async {
      await pumpWidget(
        tester,
        Column(children: [
          AppButton(
            label: 'Go',
            trailingIcon: LucideIcons.arrowRight,
            background: Colors.green,
            foreground: Colors.yellow,
            borderColor: Colors.blue,
            borderWidth: 3,
            radius: 4,
            height: 60,
            expand: true,
            shadow: const [BoxShadow(blurRadius: 2)],
            padding: const EdgeInsets.all(2),
            onPressed: () {},
          ),
          AppButton(onPressed: () {}, child: const Text('Custom child')),
        ]),
      );
      final first = find.byType(AppButton).first;
      final d = _decoration(tester, first);
      expect(d.color, Colors.green);
      expect((d.border! as Border).top.color, Colors.blue);
      expect((d.border! as Border).top.width, 3);
      expect(d.borderRadius, BorderRadius.circular(4));
      expect(d.boxShadow, isNotEmpty);
      expect(tester.getSize(first), const Size(412, 60));
      expect(tester.widget<Icon>(find.byIcon(LucideIcons.arrowRight)).color, Colors.yellow);
      expect(find.text('Custom child'), findsOneWidget);
    });
  });

  testWidgets('Tap forwards taps', (tester) async {
    var n = 0;
    await pumpWidget(tester, Tap(onTap: () => n++, radius: 4, child: const Text('t')));
    await tester.tap(find.text('t'));
    expect(n, 1);
  });

  group('HighlightHeading', () {
    String spans(WidgetTester tester) =>
        (tester.widget<RichText>(find.byType(RichText).first).text as TextSpan).toPlainText();

    List<InlineSpan> children(WidgetTester tester) =>
        (tester.widget<Text>(find.byType(Text).first).textSpan! as TextSpan).children!;

    testWidgets('colours the highlighted words inside the title', (tester) async {
      await pumpWidget(tester, const HighlightHeading(title: 'Book a Pandit Online', highlight: 'Pandit'));
      expect(spans(tester), 'Book a Pandit Online');
      final c = children(tester);
      expect((c[1] as TextSpan).text, 'Pandit');
      expect((c[1] as TextSpan).style?.color, AppColors.primary);
    });

    testWidgets('appends a highlight missing from the title', (tester) async {
      await pumpWidget(tester, const HighlightHeading(title: 'Our', highlight: 'Promise', highlightColor: Colors.red));
      expect(spans(tester), 'Our Promise');
      expect((children(tester).last as TextSpan).style?.color, Colors.red);
    });

    testWidgets('no highlight → plain title', (tester) async {
      await pumpWidget(tester, const HighlightHeading(title: 'Plain', align: TextAlign.left));
      expect(spans(tester), 'Plain');
      expect(children(tester), hasLength(1));
    });
  });

  group('dialogs and sheets', () {
    Future<BuildContext> host(WidgetTester tester, {TargetPlatform? platform}) async {
      late BuildContext ctx;
      await pumpWidget(tester, Builder(builder: (c) {
        ctx = c;
        return const SizedBox();
      }), platform: platform);
      return ctx;
    }

    testWidgets('showAppDialog shows content and closes with the X', (tester) async {
      final ctx = await host(tester);
      final result = showAppDialog<String>(ctx, builder: (_) => const Text('Dialog body'));
      await tester.pumpAndSettle();
      expect(find.text('Dialog body'), findsOneWidget);
      await tester.tap(find.byIcon(LucideIcons.x));
      await tester.pumpAndSettle();
      expect(find.text('Dialog body'), findsNothing);
      expect(await result, isNull);
    });

    testWidgets('showAppDialog without close button returns a value', (tester) async {
      final ctx = await host(tester);
      final result = showAppDialog<int>(ctx, showClose: false, builder: (c) => TextButton(onPressed: () => Navigator.pop(c, 7), child: const Text('ok')));
      await tester.pumpAndSettle();
      expect(find.byIcon(LucideIcons.x), findsNothing);
      await tester.tap(find.text('ok'));
      await tester.pumpAndSettle();
      expect(await result, 7);
    });

    testWidgets('showSideSheet slides in from either side and is width-capped', (tester) async {
      final ctx = await host(tester);
      showSideSheet<void>(ctx, width: 2000, builder: (_) => const Text('Sheet'));
      await tester.pumpAndSettle();
      expect(find.text('Sheet'), findsOneWidget);
      // Capped at 85% of the 412 px screen, flush with the right edge.
      expect(tester.getTopLeft(find.text('Sheet')).dx, closeTo(412 * .15, 1));
      await tester.tap(find.byIcon(LucideIcons.x));
      await tester.pumpAndSettle();
      expect(find.text('Sheet'), findsNothing);

      showSideSheet<void>(ctx, fromLeft: true, showClose: false, builder: (_) => const Text('Left'));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('Left')).dx, 0);
      expect(find.byIcon(LucideIcons.x), findsNothing);
    });

    testWidgets('showPickerSheet returns the tapped option (Material)', (tester) async {
      final ctx = await host(tester);
      final r = showPickerSheet<String>(ctx, title: 'City', options: ['Pune', 'Delhi'], labelOf: (s) => s, selected: 'Pune');
      await tester.pumpAndSettle();
      expect(find.text('City'), findsOneWidget);
      expect(find.byIcon(Icons.radio_button_checked), findsOneWidget);
      await tester.tap(find.text('Delhi'));
      await tester.pumpAndSettle();
      expect(await r, 'Delhi');
    });
  });

  group('AccordionTile', () {
    testWidgets('uncontrolled toggles open and closed', (tester) async {
      await pumpWidget(tester, const AccordionTile(title: Text('Q'), child: Text('A')));
      expect(find.text('A'), findsNothing);
      await tester.tap(find.text('Q'));
      await tester.pumpAndSettle();
      expect(find.text('A'), findsOneWidget);
      expect(tester.widget<AnimatedRotation>(find.byType(AnimatedRotation)).turns, .5);
      await tester.tap(find.text('Q'));
      await tester.pumpAndSettle();
      expect(find.text('A'), findsNothing);
    });

    testWidgets('initiallyOpen and no border', (tester) async {
      await pumpWidget(tester, const AccordionTile(title: Text('Q'), initiallyOpen: true, showBorder: false, child: Text('A')));
      expect(find.text('A'), findsOneWidget);
      final c = tester.widget<Container>(find.descendant(of: find.byType(AccordionTile), matching: find.byType(Container)).first);
      expect(c.decoration, isNull);
    });

    testWidgets('controlled mode defers to open/onToggle', (tester) async {
      var toggles = 0;
      await pumpWidget(tester, AccordionTile(title: const Text('Q'), open: false, onToggle: () => toggles++, child: const Text('A')));
      await tester.tap(find.text('Q'));
      await tester.pumpAndSettle();
      expect(toggles, 1);
      expect(find.text('A'), findsNothing, reason: 'parent decides');
    });
  });

  testWidgets('AppSpinner breathes and labels itself', (tester) async {
    await pumpWidget(tester, const AppSpinner(size: 30));
    expect(find.bySemanticsLabel('Loading'), findsOneWidget);
    final o1 = tester.widget<Opacity>(find.descendant(of: find.byType(AppSpinner), matching: find.byType(Opacity))).opacity;
    await tester.pump(const Duration(milliseconds: 550));
    final o2 = tester.widget<Opacity>(find.descendant(of: find.byType(AppSpinner), matching: find.byType(Opacity))).opacity;
    expect(o1, isNot(o2));
    await unmount(tester);
  });

  testWidgets('Gap is a square box', (tester) async {
    await pumpWidget(tester, const Center(child: Gap(12)));
    expect(tester.getSize(find.byType(Gap)), const Size(12, 12));
  });

  testWidgets('CheckLine shows a check icon and its text', (tester) async {
    await pumpWidget(tester, const CheckLine('Verified pandits', iconColor: Colors.green));
    expect(find.text('Verified pandits'), findsOneWidget);
    expect(tester.widget<Icon>(find.byIcon(LucideIcons.circleCheck)).color, Colors.green);
  });
}
