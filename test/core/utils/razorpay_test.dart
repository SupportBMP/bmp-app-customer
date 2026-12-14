import 'package:bmp_app/core/config.dart';
import 'package:bmp_app/core/utils/razorpay.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('RazorpayFailure', () {
    test('cancelled only for PAYMENT_CANCELLED', () {
      expect(RazorpayFailure(Razorpay.PAYMENT_CANCELLED, null).cancelled, isTrue);
      expect(RazorpayFailure(Razorpay.NETWORK_ERROR, null).cancelled, isFalse);
    });

    test('toast: none for a cancel, the message for bad options, generic otherwise', () {
      expect(RazorpayFailure(Razorpay.PAYMENT_CANCELLED, 'x').toast, isNull);
      expect(RazorpayFailure(Razorpay.INVALID_OPTIONS, 'Bad key').toast, 'Bad key');
      expect(RazorpayFailure(Razorpay.INVALID_OPTIONS, null).toast, 'Payment failed. Please try again.');
      expect(RazorpayFailure(Razorpay.NETWORK_ERROR, 'net').toast, 'No internet connection. Please check your network and try again.');
      expect(RazorpayFailure(null, null).toast, 'Payment failed. Please try again.');
    });

    test('toString names code and message', () {
      expect(RazorpayFailure(2, 'm').toString(), 'RazorpayFailure(2, m)');
    });
  });

  test('RazorpayResult holds the three ids', () {
    final r = RazorpayResult('pay', 'ord', 'sig');
    expect((r.paymentId, r.orderId, r.signature), ('pay', 'ord', 'sig'));
  });

  group('displayRazorpay', () {
    const channel = MethodChannel('razorpay_flutter');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    tearDown(() => messenger.setMockMethodCallHandler(channel, null));

    // The test build has no RAZORPAY_KEY, which is the first guard.
    test('refuses to open without a configured key', () async {
      expect(AppConfig.razorpayKey, isEmpty);
      MethodCall? opened;
      messenger.setMockMethodCallHandler(channel, (c) async => opened = c);
      await expectLater(
        displayRazorpay(amount: 100, razorpayOrderId: 'order_1'),
        throwsA(isA<RazorpayFailure>()
            .having((f) => f.code, 'code', Razorpay.INVALID_OPTIONS)
            .having((f) => f.message, 'message', 'Payments are not configured in this build. Please update the app.')),
      );
      expect(opened, isNull, reason: 'checkout must not open');
    });
  });
}
