/// Shared test setup: fakes every plugin the app touches, answers BMP_BE
/// calls from an in-memory route table, and pumps widgets inside the same
/// shell the app uses (ProviderScope + go_router + theme + toasts).
library;

import 'dart:io';

import 'package:bmp_app/core/api/api_client.dart';
import 'package:bmp_app/core/storage/cookies.dart';
import 'package:bmp_app/core/theme/app_theme.dart';
import 'package:bmp_app/core/widgets/toast.dart';
import 'package:bmp_app/features/pooja/enquiry_nudge.dart' show PoojaEnquiryNudge;
import 'package:bmp_app/features/festival/festival_state.dart' show exitIntentSessionKey, fxSessionFlags, poojaListViewSessionKey;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart' show GoogleFonts;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import 'fake_api.dart';
import 'fake_http.dart';

export 'fake_api.dart';

/// Phone viewport the app is designed for.
const phone = Size(412, 915);

/// Values written to flutter_secure_storage during the test run.
final secureStore = <String, String>{};

bool _initialised = false;

/// Call from `setUpAll`. Safe to call more than once.
Future<void> setUpHarness({Map<String, Object> prefs = const {}, bool fakeApiFirst = true}) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = FakeHttpOverrides(transparentPng);
  GoogleFonts.config.allowRuntimeFetching = false;
  SharedPreferences.setMockInitialValues(prefs);
  PackageInfo.setMockInitialValues(
    appName: 'BookMyPooja',
    packageName: 'com.bookmypooja.app',
    version: '1.0.1',
    buildNumber: '5',
    buildSignature: '',
  );
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(
    const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
    (call) async {
      final args = (call.arguments as Map?) ?? const {};
      final key = args['key'] as String?;
      switch (call.method) {
        case 'write':
          secureStore[key!] = args['value'] as String;
          return null;
        case 'read':
          return secureStore[key];
        case 'delete':
          secureStore.remove(key);
          return null;
        case 'readAll':
          return Map<String, String>.of(secureStore);
        case 'deleteAll':
          secureStore.clear();
          return null;
        case 'containsKey':
          return secureStore.containsKey(key);
      }
      return null;
    },
  );
  UrlLauncherPlatform.instance = launcher;
  CachedNetworkImageProvider.defaultCacheManager = _imageCache;
  await Cookies.init();
  if (!_initialised) {
    await _loadRealFonts();
    FakeApi.install(ApiClient.instance.dio, atEnd: !fakeApiFirst);
    _initialised = true;
  }
}

/// Serves every network image as a 1×1 transparent PNG, from memory: the
/// real cache manager needs sqflite, which has no test implementation.
final _imageCache = CacheManager(Config(
  'test-images',
  repo: NonStoringObjectProvider(),
  fileSystem: MemoryCacheSystem(),
  fileService: _PngFileService(),
));

const transparentPng = <int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52, //
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01, 0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
  0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
  0x42, 0x60, 0x82,
];

class _PngFileService extends FileService {
  @override
  Future<FileServiceResponse> get(String url, {Map<String, String>? headers}) async => _PngResponse();
}

class _PngResponse implements FileServiceResponse {
  @override
  Stream<List<int>> get content => Stream.value(transparentPng);
  @override
  int? get contentLength => transparentPng.length;
  @override
  int get statusCode => 200;
  @override
  DateTime get validTill => DateTime.now().add(const Duration(days: 1));
  @override
  String? get eTag => null;
  @override
  String get fileExtension => 'png';
}

/// Widget tests draw text in a square-glyph test font, which is far wider
/// than real text and makes every overflow check meaningless. Flutter ships
/// Roboto with the SDK; it is registered under the Google Fonts family names
/// the app asks for (DM Sans, Playfair Display, Poppins, Roboto) so layout in
/// tests uses real glyph metrics.
Future<void> _loadRealFonts() async {
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root == null) return;
  final dir = '$root/bin/cache/artifacts/material_fonts';
  if (!Directory(dir).existsSync()) return;
  const files = {
    100: 'Thin', 200: 'Light', 300: 'Light', 400: 'Regular', 500: 'Medium',
    600: 'Bold', 700: 'Bold', 800: 'Black', 900: 'Black',
  };
  final bytes = <String, Future<ByteData>>{};
  Future<ByteData> read(String name) => bytes[name] ??= () async {
        final f = File('$dir/Roboto-$name.ttf');
        final fallback = File('$dir/Roboto-Regular.ttf');
        final b = (f.existsSync() ? f : fallback).readAsBytesSync();
        return ByteData.view(b.buffer);
      }();
  for (final family in ['DMSans', 'PlayfairDisplay', 'Poppins', 'Roboto']) {
    for (final MapEntry(key: weight, value: file) in files.entries) {
      for (final italic in [false, true]) {
        final variant = weight == 400 ? (italic ? 'italic' : 'regular') : '$weight${italic ? 'italic' : ''}';
        final loader = FontLoader('${family}_$variant')..addFont(read(italic ? (file == 'Regular' ? 'Italic' : '${file}Italic') : file));
        await loader.load();
      }
    }
  }
  // Text with no explicit family (the theme's default) uses Roboto too.
  await (FontLoader('Roboto')..addFont(read('Regular'))).load();
}

/// Clears cookies, prefs and the fake API between tests.
Future<void> resetHarness() async {
  final cookieKeys = {
    'accessToken', 'location', 'language', 'location_name', 'language_name', 'redirectUrl',
    for (final k in Cookies.prefs.getKeys()) if (k.startsWith('cookie:')) k.substring(7),
  };
  for (final k in cookieKeys) {
    Cookies.remove(k);
  }
  for (final f in [exitIntentSessionKey, poojaListViewSessionKey, PoojaEnquiryNudge.sessionKey]) {
    fxSessionFlags.remove(f);
  }
  await Cookies.prefs.clear();
  // Otherwise the first-open city and language sheet covers every home page.
  await Cookies.prefs.setBool('asked_place', true);
  // Cached asset futures belong to the previous test's fake-async zone and
  // would never complete in this one.
  rootBundle.clear();
  FakeApi.reset();
  launcher.launched.clear();
}

/// Records every URL the app hands to url_launcher.
final launcher = FakeUrlLauncher();

class FakeUrlLauncher extends UrlLauncherPlatform with MockPlatformInterfaceMixin {
  final launched = <String>[];

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> canLaunch(String url) async => true;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    launched.add(url);
    return true;
  }

  @override
  Future<bool> launch(
    String url, {
    required bool useSafariVC,
    required bool useWebView,
    required bool enableJavaScript,
    required bool enableDomStorage,
    required bool universalLinksOnly,
    required Map<String, String> headers,
    String? webOnlyWindowName,
  }) async {
    launched.add(url);
    return true;
  }
}

/// Google Fonts can't download in tests and an un-bundled asset falls back
/// to the network (which answers 400 in tests). Neither is what a widget
/// test checks, so both are dropped; every other error still fails the test.
void ignoreOfflineErrors() {
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    final text = details.exceptionAsString();
    if (text.contains('GoogleFonts') ||
        text.contains('google_fonts') ||
        text.contains('HTTP request failed') ||
        text.contains('NetworkImageLoadException') ||
        text.contains('HttpException') ||
        text.contains('statusCode: 400') ||
        text.contains('Invalid image data') ||
        text.contains('MissingPluginException')) {
      return;
    }
    previous?.call(details);
  };
  addTearDown(() => FlutterError.onError = previous);
}

/// Sizes the test view (and so MediaQuery) like a phone screen.
void setViewSize(WidgetTester tester, Size size) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
}

/// Paths the shell's router was sent to (push/go), latest last.
final navigations = <String>[];

/// Pumps [child] as the `/` route of a router whose other paths render a
/// placeholder naming the path, so navigation can be asserted on.
Future<void> pumpApp(
  WidgetTester tester,
  Widget child, {
  Size size = phone,
  List<Override> overrides = const [],
  String initialLocation = '/',
  TargetPlatform? platform,
  bool settle = true,
}) async {
  ignoreOfflineErrors();
  navigations.clear();
  setViewSize(tester, size);
  final router = GoRouter(
    initialLocation: initialLocation,
    redirect: (_, s) {
      navigations.add(s.uri.toString());
      return null;
    },
    routes: [
      GoRoute(path: '/', builder: (_, _) => child),
      GoRoute(
        path: '/:a',
        builder: (_, s) => Scaffold(body: Text('route:${s.uri}')),
        routes: [
          GoRoute(
            path: ':b',
            builder: (_, s) => Scaffold(body: Text('route:${s.uri}')),
            routes: [
              GoRoute(
                path: ':c',
                builder: (_, s) => Scaffold(body: Text('route:${s.uri}')),
                routes: [GoRoute(path: ':d', builder: (_, s) => Scaffold(body: Text('route:${s.uri}')))],
              ),
            ],
          ),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp.router(
        theme: platform == null ? AppTheme.light() : AppTheme.light().copyWith(platform: platform),
        scaffoldMessengerKey: Toast.messengerKey,
        routerConfig: router,
      ),
    ),
  );
  if (settle) await pumpFrames(tester);
}

/// Pumps a plain [MaterialApp] (no router) around [child]; for widgets that
/// never navigate.
Future<void> pumpWidget(WidgetTester tester, Widget child, {Size size = phone, TargetPlatform? platform}) async {
  ignoreOfflineErrors();
  setViewSize(tester, size);
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        theme: platform == null ? AppTheme.light() : AppTheme.light().copyWith(platform: platform),
        scaffoldMessengerKey: Toast.messengerKey,
        home: Scaffold(body: child),
      ),
    ),
  );
  // Past MaterialApp's theme animation, so a platform switch has landed.
  await tester.pump(const Duration(milliseconds: 300));
}

/// Lets futures resolve and animations move without waiting for endless
/// ones (spinners, marquees) the way `pumpAndSettle` would.
Future<void> pumpFrames(WidgetTester tester, {int frames = 12, Duration step = const Duration(milliseconds: 100)}) async {
  for (var i = 0; i < frames; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump(step);
  }
}

/// Unmounts the tree and runs out every pending timer (staggered reveals,
/// toasts, polling feeds) so the test ends clean.
Future<void> unmount(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(minutes: 5));
}

/// Scrolls the first vertical scrollable down in steps, pumping between,
/// so lazily built sections get built and laid out.
Future<void> scrollThrough(WidgetTester tester, {int steps = 30, double by = 600}) async {
  final scrollables = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down);
  if (scrollables.evaluate().isEmpty) return;
  for (var i = 0; i < steps; i++) {
    final state = tester.state<ScrollableState>(scrollables.first);
    final p = state.position;
    if (p.pixels >= p.maxScrollExtent) break;
    p.jumpTo((p.pixels + by).clamp(0, p.maxScrollExtent));
    await tester.pump(const Duration(milliseconds: 200));
  }
}

/// Every piece of text on screen (plain and rich), for assertions and
/// debugging.
List<String> allText(WidgetTester tester) => [
      for (final e in find.byType(RichText).evaluate())
        if ((e.widget as RichText).text.toPlainText().trim().isNotEmpty) (e.widget as RichText).text.toPlainText(),
      for (final e in find.byType(EditableText).evaluate()) (e.widget as EditableText).controller.text,
    ];

/// Finds [text] anywhere on screen, including inside rich text spans.
Finder textAnywhere(String text) => find.byWidgetPredicate(
      (w) => w is RichText && w.text.toPlainText().contains(text),
      description: 'text containing "$text"',
    );
