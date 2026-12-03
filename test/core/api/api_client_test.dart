import 'package:bmp_app/core/api/api_client.dart';
import 'package:bmp_app/core/storage/cookies.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/harness.dart';

void main() {
  // The client's own interceptor runs first here, so headers are visible.
  setUpAll(() => setUpHarness(fakeApiFirst: false));
  setUp(resetHarness);

  final api = ApiClient.instance;

  group('headers', () {
    test('every call carries a stable X-MUID and a fresh X-Request-Id', () async {
      await api.get('https://api.test/a');
      await api.get('https://api.test/b');
      final [a, b] = FakeApi.calls;
      expect(a.headers['X-MUID'], isNotEmpty);
      expect(a.headers['X-MUID'], b.headers['X-MUID']);
      expect(a.headers['X-Request-Id'], isNot(b.headers['X-Request-Id']));
      expect(Cookies.prefs.getString('muid'), a.headers['X-MUID']);
    });

    test('muid is reused from prefs', () async {
      await Cookies.prefs.setString('muid', 'fixed');
      expect(api.muid, 'fixed');
    });

    test('get sends the website client type and no auth', () async {
      await api.get('https://api.test/a');
      expect(FakeApi.last.headers['X-Client-Type'], 'website');
      expect(FakeApi.last.headers.containsKey('Authorization'), isFalse);
    });

    test('auth variants send the bearer token when given', () async {
      await api.getAuth('https://api.test/a', 'T');
      await api.post('https://api.test/b', {'x': 1}, 'T');
      await api.patch('https://api.test/c', {'y': 2}, 'T');
      await api.delete('https://api.test/d', 'T');
      await api.post('https://api.test/e', {});
      expect(FakeApi.calls.map((c) => c.method), ['GET', 'POST', 'PATCH', 'DELETE', 'POST']);
      for (final c in FakeApi.calls.take(4)) {
        expect(c.headers['Authorization'], 'Bearer T', reason: '$c');
        expect(c.headers['X-Client-Type'], 'website');
      }
      expect(FakeApi.calls.last.headers.containsKey('Authorization'), isFalse);
      expect(FakeApi.calls[1].data, {'x': 1});
      expect(FakeApi.calls[3].data, isEmpty, reason: 'delete defaults to an empty body');
    });

    test('delete forwards a body', () async {
      await api.delete('https://api.test/d', 'T', {'token': 'x'});
      expect(FakeApi.last.data, {'token': 'x'});
    });

    test('postFiles is multipart; postWithHeaders merges headers', () async {
      await api.postFiles('https://api.test/f', FormData.fromMap({'a': '1'}), 'T');
      expect(FakeApi.last.headers['Content-Type'], contains('multipart/form-data'));
      await api.postWithHeaders('https://api.test/g', {'a': 1}, {'X-Extra': '1'});
      expect(FakeApi.last.headers['X-Extra'], '1');
      expect(FakeApi.last.headers['X-Client-Type'], 'website');
    });
  });

  test('URLs with a doubled slash after the host are cleaned', () async {
    await api.get('https://api.bookmypoojaonline.com//pooja');
    await api.get('http://localhost:3000//x');
    await api.get('http://localhost:3002//y');
    await api.get('http://10.0.0.0//z');
    expect(FakeApi.calls.map((c) => c.uri.toString()), [
      'https://api.bookmypoojaonline.com/pooja',
      'http://localhost:3000/x',
      'http://localhost:3002/y',
      'http://10.0.0.0/z',
    ]);
  });

  test('a 401 without a session token is retried at most once', () async {
    FakeApi.onReply('/secure', (_) => ApiReply.error(401));
    await expectLater(api.get('https://api.test/secure'), throwsA(isA<DioException>()));
    // The session endpoint is unreachable in tests, so the retry gives up.
    expect(FakeApi.where('/secure').length, 1);
  });

  test('errors other than 401 pass straight through', () async {
    FakeApi.onReply('/boom', (_) => ApiReply.error(500, 'down'));
    try {
      await api.get('https://api.test/boom');
      fail('should throw');
    } on DioException catch (e) {
      expect(e.response?.statusCode, 500);
      expect(apiErrorMessage(e), 'down');
    }
  });

  group('apiErrorMessage', () {
    DioException err(Object? data) => DioException(
          requestOptions: RequestOptions(),
          response: Response(requestOptions: RequestOptions(), data: data),
        );

    test('reads string, nested and list messages', () {
      expect(apiErrorMessage(err({'message': 'bad'})), 'bad');
      expect(apiErrorMessage(err({'message': {'message': 'nested'}})), 'nested');
      expect(apiErrorMessage(err({'message': ['first', 'second']})), 'first');
    });
    test('falls back otherwise', () {
      expect(apiErrorMessage(err({'message': ''})), 'Something went wrong');
      expect(apiErrorMessage(err({'message': []})), 'Something went wrong');
      expect(apiErrorMessage(err('text')), 'Something went wrong');
      expect(apiErrorMessage(err(null), 'fb'), 'fb');
      expect(apiErrorMessage(Exception('x'), 'fb'), 'fb');
      expect(apiErrorMessage(DioException(requestOptions: RequestOptions())), 'Something went wrong');
    });
  });

  test('dio has sane timeouts', () {
    expect(api.dio.options.connectTimeout, const Duration(seconds: 20));
    expect(api.dio.options.receiveTimeout, const Duration(seconds: 30));
  });
}
