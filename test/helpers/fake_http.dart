import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Replaces flutter_test's "every request answers 400" HttpClient with one
/// that serves a tiny valid image for image URLs (so `SvgPicture.network`
/// and friends render instead of throwing) and an empty JSON `{}` for
/// everything else (the festival endpoints, which use their own Dio).
class FakeHttpOverrides extends HttpOverrides {
  FakeHttpOverrides(this.png);
  final List<int> png;

  /// Requests that went out on their own HttpClient (not through FakeApi).
  static final requests = <HttpClientRequest>[];

  @override
  HttpClient createHttpClient(SecurityContext? context) => _Client(png);
}

const _svg = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1 1"><rect width="1" height="1"/></svg>';

class _Client implements HttpClient {
  _Client(this.png);
  final List<int> png;

  @override
  bool autoUncompress = true;
  @override
  Duration? connectionTimeout;
  @override
  Duration idleTimeout = const Duration(seconds: 15);
  @override
  int? maxConnectionsPerHost;
  @override
  String? userAgent;

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    final request = _Request(method, url, png);
    FakeHttpOverrides.requests.add(request);
    return request;
  }
  @override
  Future<HttpClientRequest> getUrl(Uri url) => openUrl('GET', url);
  @override
  Future<HttpClientRequest> postUrl(Uri url) => openUrl('POST', url);
  @override
  Future<HttpClientRequest> get(String host, int port, String path) => openUrl('GET', Uri(scheme: 'http', host: host, port: port, path: path));
  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Request implements HttpClientRequest {
  _Request(this.method, this.uri, this.png);
  @override
  final String method;
  @override
  final Uri uri;
  final List<int> png;

  @override
  final HttpHeaders headers = _Headers();
  @override
  bool followRedirects = true;
  @override
  int maxRedirects = 5;
  @override
  int contentLength = -1;
  @override
  bool persistentConnection = true;
  @override
  bool bufferOutput = true;
  @override
  Encoding encoding = utf8;

  @override
  void add(List<int> data) {}
  @override
  void write(Object? object) {}
  @override
  Future<void> addStream(Stream<List<int>> stream) => stream.drain<void>();
  @override
  Future<void> flush() async {}
  @override
  void abort([Object? exception, StackTrace? stackTrace]) {}

  @override
  Future<HttpClientResponse> close() async {
    final path = uri.path.toLowerCase();
    if (path.endsWith('.svg') || path.contains('/svg')) return _Response(utf8.encode(_svg), 'image/svg+xml');
    if (RegExp(r'\.(png|jpe?g|webp|gif)$').hasMatch(path)) return _Response(png, 'image/png');
    return _Response(utf8.encode('{}'), 'application/json');
  }

  @override
  Future<HttpClientResponse> get done => close();

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _Response extends Stream<List<int>> implements HttpClientResponse {
  _Response(this.body, String contentType) : headers = _Headers()..set(HttpHeaders.contentTypeHeader, contentType);
  final List<int> body;

  @override
  final HttpHeaders headers;
  @override
  int get statusCode => 200;
  @override
  String get reasonPhrase => 'OK';
  @override
  int get contentLength => body.length;
  @override
  bool get isRedirect => false;
  @override
  bool get persistentConnection => false;
  @override
  List<RedirectInfo> get redirects => const [];
  @override
  HttpClientResponseCompressionState get compressionState => HttpClientResponseCompressionState.notCompressed;
  @override
  X509Certificate? get certificate => null;
  @override
  HttpConnectionInfo? get connectionInfo => null;
  @override
  List<Cookie> get cookies => const [];

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) =>
      Stream<List<int>>.value(body).listen(onData, onError: onError, onDone: onDone, cancelOnError: cancelOnError);

  @override
  Future<Socket> detachSocket() => throw UnsupportedError('detachSocket');
  @override
  Future<HttpClientResponse> redirect([String? method, Uri? url, bool? followLoops]) => throw UnsupportedError('redirect');
}

class _Headers implements HttpHeaders {
  final _values = <String, List<String>>{};

  @override
  List<String>? operator [](String name) => _values[name.toLowerCase()];
  @override
  String? value(String name) => _values[name.toLowerCase()]?.first;
  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) =>
      (_values[name.toLowerCase()] ??= []).add('$value');
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) => _values[name.toLowerCase()] = ['$value'];
  @override
  void remove(String name, Object value) => _values[name.toLowerCase()]?.remove('$value');
  @override
  void removeAll(String name) => _values.remove(name.toLowerCase());
  @override
  void forEach(void Function(String name, List<String> values) action) => _values.forEach(action);
  @override
  void noFolding(String name) {}
  @override
  void clear() => _values.clear();
  @override
  ContentType? get contentType {
    final v = value(HttpHeaders.contentTypeHeader);
    return v == null ? null : ContentType.parse(v);
  }

  @override
  set contentType(ContentType? t) => t == null ? removeAll(HttpHeaders.contentTypeHeader) : set(HttpHeaders.contentTypeHeader, t);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}
