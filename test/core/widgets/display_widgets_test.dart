import 'dart:io';

import 'package:bmp_app/core/config.dart';
import 'package:bmp_app/core/widgets/brand_icons.dart';
import 'package:bmp_app/core/widgets/html_content.dart';
import 'package:bmp_app/core/widgets/lucide_by_name.dart';
import 'package:bmp_app/core/widgets/portable_text.dart';
import 'package:bmp_app/core/widgets/site_image.dart';
import 'package:bmp_app/core/widgets/splash_screen.dart';
import 'package:bmp_app/core/widgets/toast.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../helpers/harness.dart';

void main() {
  setUpAll(setUpHarness);
  setUp(resetHarness);

  group('Toast', () {
    testWidgets('show / success / error replace each other', (tester) async {
      await pumpWidget(tester, const SizedBox());
      Toast.show('Plain');
      await tester.pump();
      expect(find.text('Plain'), findsOneWidget);
      Toast.success('Saved');
      await tester.pumpAndSettle();
      expect(find.text('Saved'), findsOneWidget);
      expect(find.byIcon(LucideIcons.circleCheck), findsOneWidget);
      Toast.error('Failed');
      await tester.pumpAndSettle();
      expect(find.text('Failed'), findsOneWidget);
      expect(find.byIcon(LucideIcons.circleX), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(find.text('Failed'), findsNothing);
    });

    testWidgets('notification shows title/body and opens on tap', (tester) async {
      await pumpWidget(tester, const SizedBox());
      var opened = 0;
      Toast.notification('Order confirmed', 'Your pandit is assigned', onOpen: () => opened++);
      await tester.pumpAndSettle();
      expect(find.text('Order confirmed'), findsOneWidget);
      expect(find.text('Your pandit is assigned'), findsOneWidget);
      await tester.tap(find.text('Tap to view'));
      expect(opened, 1);
      Toast.notification('', 'Body only');
      await tester.pumpAndSettle();
      expect(find.text('Tap to view'), findsNothing);
      expect(find.text('Body only'), findsOneWidget);
    });

    test('no-op without a mounted messenger', () {
      Toast.show('x');
      Toast.notification('t', 'b');
    });
  });

  group('SiteImage', () {
    test('resolve maps site paths to assets and S3 to the CDN', () {
      expect(SiteImage.resolve('/images/bmp.png'), 'assets/images/bmp.png');
      expect(SiteImage.resolve('/images/a%20b.png'), 'assets/images/a b.png');
      expect(SiteImage.resolve('//cdn.x/a.png'), 'https://cdn.x/a.png');
      expect(SiteImage.resolve('https://bmpassets.s3.ap-south-1.amazonaws.com/a.jpg'), 'https://ddm054vpoxu9.cloudfront.net/a.jpg');
      expect(SiteImage.resolve('https://other.com/a.jpg'), 'https://other.com/a.jpg');
      expect(SiteImage.resolve('relative.png'), 'relative.png');
    });

    test('presigned URLs stay on S3 and are cached by path', () {
      const url = 'https://bmpassets.s3.ap-south-1.amazonaws.com/p.jpg?X-Amz-Signature=abc&X-Amz-Date=1';
      expect(SiteImage.isPresigned(url), isTrue);
      expect(SiteImage.resolve(url), url);
      expect(SiteImage.cacheKeyFor(url), 'https://bmpassets.s3.ap-south-1.amazonaws.com/p.jpg');
      expect(SiteImage.cacheKeyFor('https://x/a.jpg'), isNull);
      expect(SiteImage.isPresigned('https://x/a.jpg'), isFalse);
    });

    testWidgets('null / empty / unknown src → placeholder box', (tester) async {
      await pumpWidget(
        tester,
        const Column(children: [
          SiteImage(null, width: 10, height: 10, placeholderColor: Colors.red),
          SiteImage('', width: 10, height: 10),
          SiteImage('relative.png', width: 10, height: 10),
        ]),
      );
      expect(find.byType(Image), findsNothing);
      expect(find.byType(SvgPicture), findsNothing);
      expect(tester.widget<Container>(find.byType(Container).first).color, Colors.red);
    });

    testWidgets('bundled raster and svg assets', (tester) async {
      await pumpWidget(
        tester,
        const Column(children: [
          SiteImage('/images/bmp.png', width: 40, height: 40, borderRadius: BorderRadius.all(Radius.circular(4))),
          SiteImage('/icons/tick.svg', width: 16, height: 16, color: Colors.green),
        ]),
      );
      expect(find.byType(Image), findsOneWidget);
      expect(find.byType(SvgPicture), findsOneWidget);
      expect(find.byType(ClipRRect), findsOneWidget);
      // Decoded no larger than the box needs (40 logical px at 1x).
      expect((tester.widget<Image>(find.byType(Image)).image as ResizeImage).width, 40);
    });

    testWidgets('remote raster and svg', (tester) async {
      await pumpWidget(
        tester,
        const Column(children: [
          SiteImage('https://cdn.test/a.jpg', width: 50, height: 80),
          SiteImage('https://cdn.test/a.svg', width: 20, height: 20, color: Colors.blue),
          SiteImage('https://cdn.test/a.jpg', fit: BoxFit.scaleDown),
        ]),
      );
      final img = tester.widgetList<CachedNetworkImage>(find.byType(CachedNetworkImage)).toList();
      expect(img.first.imageUrl, 'https://cdn.test/a.jpg');
      expect(img.first.memCacheWidth, 80, reason: 'cover uses the larger side');
      expect(img.last.memCacheWidth, isNull, reason: 'scaleDown keeps native size');
      expect(find.byType(SvgPicture), findsOneWidget);
      await unmount(tester);
    });

    testWidgets('missing bundled asset falls back to the website copy', (tester) async {
      await pumpWidget(tester, const SiteImage('/images/not-bundled.png', width: 30, height: 30));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
      final img = tester.widgetList<CachedNetworkImage>(find.byType(CachedNetworkImage));
      expect(img.single.imageUrl, '${AppConfig.siteUrl}/images/not-bundled.png');
      await unmount(tester);
    });
  });

  group('icons', () {
    testWidgets('WhatsAppIcon and GoogleIcon render at size', (tester) async {
      await pumpWidget(tester, const Row(children: [WhatsAppIcon(size: 24, color: Colors.green), GoogleIcon(size: 18)]));
      expect(tester.getSize(find.byType(WhatsAppIcon)), const Size(24, 24));
      expect(tester.getSize(find.byType(GoogleIcon)), const Size(18, 18));
    });

    test('lucideByName maps every name the CMS uses', () {
      const names = {
        'BookOpen': LucideIcons.bookOpen,
        'Clock': LucideIcons.clock,
        'FileText': LucideIcons.fileText,
        'Headphones': LucideIcons.headphones,
        'HelpCircle': LucideIcons.circleHelp,
        'Home': LucideIcons.house,
        'Phone': LucideIcons.phone,
        'PhoneCall': LucideIcons.phoneCall,
        'ShieldCheck': LucideIcons.shieldCheck,
        'Star': LucideIcons.star,
        'UserCheck': LucideIcons.userCheck,
        'Zap': LucideIcons.zap,
        'MessageCircle': LucideIcons.messageCircle,
        'Chat': LucideIcons.messageCircle,
        'Users': LucideIcons.users,
        'Award': LucideIcons.award,
        'Heart': LucideIcons.heart,
        'Sparkles': LucideIcons.sparkles,
        'Calendar': LucideIcons.calendar,
        'MapPin': LucideIcons.mapPin,
        'Globe': LucideIcons.globe,
        'Video': LucideIcons.video,
        'Package': LucideIcons.package,
        'CheckCircle': LucideIcons.circleCheck,
      };
      names.forEach((n, icon) => expect(lucideByName(n), icon, reason: n));
      expect(lucideByName('Nope'), LucideIcons.star);
      expect(lucideByName(null, LucideIcons.x), LucideIcons.x);
    });

    testWidgets('SocialIcon draws known platforms and a globe otherwise', (tester) async {
      await pumpWidget(
        tester,
        Row(children: [
          for (final p in ['Facebook', 'Instagram', 'Twitter', 'Youtube', 'Linkedin', 'Mastodon']) SocialIcon(p, size: 22),
        ]),
      );
      expect(find.byType(SvgPicture), findsNWidgets(5));
      expect(find.byIcon(LucideIcons.globe), findsOneWidget);
    });
  });

  group('HTML', () {
    testWidgets('PoojaHtml renders CMS markup; empty renders nothing', (tester) async {
      await pumpWidget(
        tester,
        const Column(children: [
          PoojaHtml('<h3>Benefits</h3><p>Peace <strong>and</strong> joy</p><ul><li>One</li></ul><ol><li>Two</li></ol><a href="https://x.test">link</a>', textAlign: TextAlign.justify),
          PoojaHtml('<p>Sans body</p>', sans: true),
          PoojaHtml(null),
          PoojaHtml(''),
        ]),
      );
      await pumpFrames(tester, frames: 3);
      expect(find.byType(HtmlWidget), findsNWidgets(2));
      expect(find.textContaining('Benefits', findRichText: true), findsOneWidget);
      expect(find.textContaining('Sans body', findRichText: true), findsOneWidget);
    });

    testWidgets('SimpleHtml with and without custom styles', (tester) async {
      await pumpWidget(
        tester,
        Column(children: [
          SimpleHtml('<p>Policy text</p>', styles: (_) => {'color': 'red'}),
          const SimpleHtml('<b>Bold</b>'),
          const SimpleHtml(null),
        ]),
      );
      await pumpFrames(tester, frames: 3);
      expect(find.byType(HtmlWidget), findsNWidgets(2));
      expect(find.textContaining('Policy text', findRichText: true), findsOneWidget);
    });
  });

  group('PortableTextView', () {
    final styles = PortableStyles(
      normal: const TextStyle(fontSize: 14),
      headings: const {'h2': TextStyle(fontSize: 24)},
      blockSpacing: const {'h2': (16.0, 8.0)},
      blockquote: const TextStyle(fontStyle: FontStyle.italic),
      h2Border: Colors.orange,
      strongColor: Colors.black,
    );

    Map<String, dynamic> block(String text, {String style = 'normal', List<String> marks = const [], String? listItem, List<Map<String, dynamic>> defs = const []}) => {
          '_type': 'block',
          'style': style,
          'listItem': ?listItem,
          'markDefs': defs,
          'children': [
            {'text': text, 'marks': marks},
          ],
        };

    testWidgets('blocks, headings, quotes, lists and marks', (tester) async {
      await pumpWidget(
        tester,
        SingleChildScrollView(
          child: PortableTextView(styles: styles, blocks: [
            block('Heading', style: 'h2'),
            block('Para', marks: ['strong', 'em', 'underline', 'code']),
            block('Quote', style: 'blockquote'),
            block('one', listItem: 'bullet'),
            block('two', listItem: 'bullet'),
            block('first', listItem: 'number'),
            block('Visit', marks: ['k1'], defs: [
              {'_key': 'k1', '_type': 'link', 'href': 'https://x.test'},
            ]),
            {'_type': 'image'},
          ]),
        ),
      );
      for (final t in ['Heading', 'Para', 'Quote', 'one', 'two', 'first', 'Visit']) {
        expect(find.text(t, findRichText: true), findsOneWidget, reason: t);
      }
      expect(find.text('•'), findsNWidgets(2));
      expect(find.text('1.'), findsOneWidget);

      final rich = tester.widget<RichText>(find.text('Visit', findRichText: true));
      final link = (rich.text as TextSpan).children!.first as TextSpan;
      ((link.children!.first as TextSpan).recognizer! as TapGestureRecognizer).onTap!();
      await tester.pump();
      expect(launcher.launched, ['https://x.test']);
    });

    testWidgets('maxLines clamps block text', (tester) async {
      await pumpWidget(tester, PortableTextView(styles: styles, maxLines: 1, blocks: [block('x')]));
      expect(tester.widget<Text>(find.byType(Text)).maxLines, 1);
    });

    test('sanityImageUrl proxies a Sanity asset ref', () {
      final url = sanityImageUrl({
        'asset': {'_ref': 'image-abc123-800x600-jpg'},
      }, quality: 70)!;
      expect(url, startsWith(AppConfig.api('/image-proxy?url=')));
      expect(Uri.decodeComponent(url), contains('/production/abc123-800x600.jpg?q=70'));
      expect(sanityImageUrl({'asset': {'_ref': 'file-x'}}), isNull);
      expect(sanityImageUrl(null), isNull);
    });

    test('blogBody is Poppins 16', () {
      expect(blogBody().fontSize, 16);
      expect(blogBody().fontFamily, contains('Poppins'));
    });
  });

  group('SplashOverlay', () {
    testWidgets('plays over the app, then gets out of the way', (tester) async {
      await pumpWidget(tester, const SplashOverlay(child: Text('Home')));
      expect(find.text('Home'), findsOneWidget);
      expect(find.byType(IgnorePointer), findsWidgets);
      await tester.pump(const Duration(milliseconds: 1800));
      await tester.pump(const Duration(milliseconds: 1900));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump();
      // The overlay is gone: only the child remains.
      expect(find.descendant(of: find.byType(SplashOverlay), matching: find.byType(Stack)), findsNothing);
      expect(find.text('Home'), findsOneWidget);
    });

    testWidgets('reduced motion skips straight to the exit', (tester) async {
      setViewSize(tester, phone);
      await tester.pumpWidget(const MediaQuery(
        data: MediaQueryData(disableAnimations: true, size: phone),
        child: Directionality(textDirection: TextDirection.ltr, child: SplashOverlay(child: Text('Home'))),
      ));
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
      expect(find.descendant(of: find.byType(SplashOverlay), matching: find.byType(Stack)), findsNothing);
    });

    test('native splash colour stays in sync with Android colors.xml', () {
      final xml = File('android/app/src/main/res/values/colors.xml').readAsStringSync();
      final hex = RegExp(r'name="splash_background">#([0-9A-Fa-f]{6})<').firstMatch(xml)!.group(1)!;
      expect(SplashOverlay.nativeColor, Color(0xFF000000 | int.parse(hex, radix: 16)));
    });
  });
}
