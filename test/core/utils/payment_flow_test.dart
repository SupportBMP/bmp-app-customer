import 'dart:async';

import 'package:bmp_app/core/utils/payment_flow.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

/// The order and checkout steps of [runPayment]. The test build has no
/// RAZORPAY_KEY, so checkout always stops at its configuration guard; that is
/// enough to cover how each step's failure reaches the user.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final req = RequestOptions(path: '/orders');
  Response<dynamic> reply(Object? data, [int status = 200]) =>
      Response(requestOptions: req, data: data, statusCode: status);
  DioException dioError(DioExceptionType type, {Object? data}) => DioException(
    requestOptions: req,
    type: type,
    response: data == null ? null : reply(data, 400),
  );

  PaymentOrder readOrder(Map<String, dynamic> body) =>
      PaymentOrder(razorpayOrderId: 'order_1', amountPaise: 100, orderId: 'o1');

  Future<(PaymentError, List<PaymentStage?>)> failure(
    Future<Response<dynamic>> Function() createOrder,
  ) async {
    final stages = <PaymentStage?>[];
    var verified = false;
    try {
      await runPayment(
        createOrder: createOrder,
        readOrder: readOrder,
        verify: (_, _) async {
          verified = true;
          return reply({'statusCode': 200});
        },
        onStage: stages.add,
      );
    } on PaymentError catch (e) {
      expect(
        verified,
        isFalse,
        reason: 'verify must not run after a failed step',
      );
      return (e, stages);
    }
    fail('runPayment should have thrown');
  }

  test('stages carry their overlay copy', () {
    expect(PaymentStage.creatingOrder.title, 'Creating your order…');
    expect(
      PaymentStage.openingCheckout.subtitle,
      'Razorpay will open in a moment',
    );
    expect(PaymentStage.verifying.title, 'Confirming your payment…');
    expect(const PaymentError('x').toString(), 'PaymentError(x)');
    expect(const PaymentError(null).paidUnconfirmed, isFalse);
  });

  group('create order', () {
    test('no connection', () async {
      final (e, stages) = await failure(
        () async => throw dioError(DioExceptionType.connectionError),
      );
      expect(
        e.message,
        'No internet connection. Please check your network and try again.',
      );
      expect(stages, [
        PaymentStage.creatingOrder,
        null,
      ], reason: 'the overlay always closes');
    });

    test('slow server: Dio timeouts and our own step timeout', () async {
      const slow =
          'The server is taking too long to respond. Please try again.';
      expect(
        (await failure(
          () async => throw dioError(DioExceptionType.receiveTimeout),
        )).$1.message,
        slow,
      );
      expect(
        (await failure(() async => throw TimeoutException('t'))).$1.message,
        slow,
      );
    });

    test('server error shows its message, else a fallback', () async {
      expect(
        (await failure(
          () async => throw dioError(
            DioExceptionType.badResponse,
            data: {'message': 'Slot taken'},
          ),
        )).$1.message,
        'Slot taken',
      );
      expect(
        (await failure(
          () async => throw dioError(DioExceptionType.badResponse, data: {}),
        )).$1.message,
        'Could not create your order. Please try again.',
      );
      expect(
        (await failure(() async => throw StateError('x'))).$1.message,
        'Could not create your order. Please try again.',
      );
    });

    test('a non-200 envelope is a failure', () async {
      expect(
        (await failure(
          () async =>
              reply({'statusCode': 400, 'message': 'Pandit unavailable'}),
        )).$1.message,
        'Pandit unavailable',
      );
      expect(
        (await failure(() async => reply({'statusCode': 500}))).$1.message,
        'Could not create your order. Please try again.',
      );
    });
  });

  test('checkout refuses to open without a key and reports it', () async {
    final (e, stages) = await failure(() async => reply({'statusCode': 200}));
    expect(
      e.message,
      'Payments are not configured in this build. Please update the app.',
    );
    expect(e.paidUnconfirmed, isFalse);
    expect(stages, [
      PaymentStage.creatingOrder,
      PaymentStage.openingCheckout,
      null,
    ]);
  });

  test(
    'an unexpected error while reading the order reads as a failed payment',
    () async {
      final stages = <PaymentStage?>[];
      await expectLater(
        runPayment(
          createOrder: () async => reply({'statusCode': 200}),
          readOrder: (_) => throw const FormatException('bad'),
          verify: (_, _) async => reply({'statusCode': 200}),
          onStage: stages.add,
        ),
        throwsA(
          isA<PaymentError>().having(
            (e) => e.message,
            'message',
            'Payment failed. Please try again.',
          ),
        ),
      );
      expect(stages.last, isNull);
    },
  );
}
