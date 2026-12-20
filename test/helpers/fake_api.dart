import 'package:dio/dio.dart';

/// One call the app made to BMP_BE.
class ApiCall {
  ApiCall(this.method, this.uri, this.data, this.headers);
  final String method;
  final Uri uri;
  final Object? data;
  final Map<String, dynamic> headers;

  String get path => uri.path;
  @override
  String toString() => '$method $uri';
}

/// A canned reply: HTTP status + JSON body.
class ApiReply {
  const ApiReply(this.data, {this.status = 200});
  final Object? data;
  final int status;

  /// The `{statusCode, body}` envelope BMP_BE wraps every payload in.
  factory ApiReply.ok(Object? body, {int status = 200, String? message}) =>
      ApiReply({'statusCode': 200, 'body': body, 'message': ?message}, status: status);

  /// How BMP_BE refuses something: HTTP 201 with the failure in the body.
  factory ApiReply.refused(String message) =>
      ApiReply({'statusCode': 400, 'status': 'failed', 'message': message, 'body': const {}}, status: 201);

  factory ApiReply.error(int status, [Object? message]) =>
      ApiReply({'statusCode': status, 'message': message ?? 'error'}, status: status);
}

typedef ApiHandler = ApiReply? Function(ApiCall call);

/// Answers every request on the app's Dio before the session interceptor
/// runs, so no test ever reaches the network. Unrouted requests get
/// `{statusCode: 200, body: null}`, which every screen treats as empty.
class FakeApi {
  FakeApi._();

  static final calls = <ApiCall>[];
  static final _routes = <(String, String?, ApiHandler)>[];

  /// [atEnd] lets the app's own interceptors (headers, session token) run
  /// first, for tests of the client itself.
  static void install(Dio dio, {bool atEnd = false}) {
    final interceptor = InterceptorsWrapper(onRequest: (o, h) {
        final call = ApiCall(o.method, o.uri, o.data, Map.of(o.headers));
        calls.add(call);
        final reply = _match(call) ?? ApiReply.ok(null);
        final res = Response(requestOptions: o, statusCode: reply.status, data: reply.data);
        if (reply.status >= 400) {
          h.reject(DioException.badResponse(statusCode: reply.status, requestOptions: o, response: res), true);
        } else {
          h.resolve(res, true);
        }
      });
    if (atEnd) {
      dio.interceptors.add(interceptor);
    } else {
      dio.interceptors.insert(0, interceptor);
    }
  }

  static ApiReply? _match(ApiCall call) {
    // Latest registration wins so a test can override a shared fixture.
    for (final (pattern, method, handler) in _routes.reversed) {
      if (method != null && method != call.method) continue;
      if (!call.uri.toString().contains(pattern)) continue;
      final r = handler(call);
      if (r != null) return r;
    }
    return null;
  }

  /// Replies to any request whose URL contains [pattern].
  static void on(String pattern, Object? body, {String? method, int status = 200}) =>
      _routes.add((pattern, method, (_) => ApiReply.ok(body, status: status)));

  static void onReply(String pattern, ApiHandler handler, {String? method}) => _routes.add((pattern, method, handler));

  static void reset() {
    calls.clear();
    _routes.clear();
  }

  /// Calls whose URL contains [pattern].
  static List<ApiCall> where(String pattern, {String? method}) =>
      calls.where((c) => c.uri.toString().contains(pattern) && (method == null || c.method == method)).toList();

  static ApiCall get last => calls.last;
}
