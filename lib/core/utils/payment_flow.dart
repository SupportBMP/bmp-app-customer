import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:dio/dio.dart';

import '../api/api_client.dart';
import 'json.dart';
import 'razorpay.dart';

/// Where a payment is, for the progress overlay.
enum PaymentStage {
  creatingOrder('Creating your order…', 'Please don’t close the app'),
  openingCheckout('Opening secure payment…', 'Razorpay will open in a moment'),
  verifying('Confirming your payment…', 'Please don’t close the app');

  const PaymentStage(this.title, this.subtitle);
  final String title;
  final String subtitle;
}

/// The order a payment is for, read from the `POST /orders` reply.
class PaymentOrder {
  PaymentOrder({required this.razorpayOrderId, required this.amountPaise, this.orderId});
  final String razorpayOrderId;
  final int amountPaise;
  final String? orderId;
}

/// Why a payment did not complete. [message] is null when the user simply
/// closed checkout. [paidUnconfirmed] means money may have been taken but the
/// booking could not be confirmed yet, so it must not read as a failure.
class PaymentError implements Exception {
  const PaymentError(this.message, {this.paidUnconfirmed = false});
  final String? message;
  final bool paidUnconfirmed;
  @override
  String toString() => 'PaymentError($message)';
}

/// Limit for each network step, so the flow can never hang.
const paymentStepTimeout = Duration(seconds: 20);

const _noInternet = 'No internet connection. Please check your network and try again.';
const _slowServer = 'The server is taking too long to respond. Please try again.';
const _paidUnconfirmed =
    "Payment received. We're confirming your booking; it will appear in My Orders shortly.";

/// The website's create order → Razorpay checkout → verify sequence, shared by
/// every payment screen. Reports progress through [onStage] (null when done)
/// and throws [PaymentError] with a message ready to show.
/// Payments running right now. Popups that must never cover checkout (the
/// rating prompt) wait while this is above zero.
final paymentsInProgress = ValueNotifier<int>(0);

Future<PaymentOrder> runPayment({
  required Future<Response> Function() createOrder,
  required PaymentOrder Function(Json body) readOrder,
  required Future<Response> Function(PaymentOrder order, RazorpayResult paid) verify,
  required void Function(PaymentStage? stage) onStage,
  Json? userData,
}) async {
  paymentsInProgress.value++;
  try {
    return await _runPayment(createOrder: createOrder, readOrder: readOrder, verify: verify, onStage: onStage, userData: userData);
  } finally {
    paymentsInProgress.value--;
  }
}

Future<PaymentOrder> _runPayment({
  required Future<Response> Function() createOrder,
  required PaymentOrder Function(Json body) readOrder,
  required Future<Response> Function(PaymentOrder order, RazorpayResult paid) verify,
  required void Function(PaymentStage? stage) onStage,
  Json? userData,
}) async {
  try {
    // 1. Create the order on BMP_BE.
    onStage(PaymentStage.creatingOrder);
    final Json created;
    try {
      created = obj((await createOrder().timeout(paymentStepTimeout)).data);
    } catch (e) {
      throw PaymentError(_networkMessage(e, 'Could not create your order. Please try again.'));
    }
    if (intOf(created['statusCode']) != 200) {
      throw PaymentError(strOrNull(created['message']) ?? 'Could not create your order. Please try again.');
    }
    final order = readOrder(created);

    // 2. Razorpay checkout (has its own open / result timeouts).
    onStage(PaymentStage.openingCheckout);
    final RazorpayResult paid;
    try {
      paid = await displayRazorpay(amount: order.amountPaise, razorpayOrderId: order.razorpayOrderId, userData: userData);
    } on RazorpayFailure catch (e) {
      throw PaymentError(e.toast, paidUnconfirmed: e.unknownOutcome);
    }

    // 3. Verify. The money is taken by now: a network problem here is
    // retried once and otherwise reported as "confirming", never "failed".
    onStage(PaymentStage.verifying);
    final Json verified;
    try {
      verified = obj((await _withOneRetry(() => verify(order, paid)).timeout(paymentStepTimeout)).data);
    } on DioException catch (e) {
      if (e.type == DioExceptionType.badResponse) {
        throw PaymentError(_verifyFailed(e.response?.data));
      }
      throw const PaymentError(_paidUnconfirmed, paidUnconfirmed: true);
    } on TimeoutException {
      throw const PaymentError(_paidUnconfirmed, paidUnconfirmed: true);
    }
    if (intOf(verified['statusCode']) != 200) throw PaymentError(_verifyFailed(verified));
    return order;
  } on PaymentError {
    rethrow;
  } catch (_) {
    throw const PaymentError('Payment failed. Please try again.');
  } finally {
    onStage(null);
  }
}

String _verifyFailed(dynamic body) =>
    strOrNull(obj(body)['message']) ??
    'Payment verification failed. If money was deducted, please contact support.';

Future<Response> _withOneRetry(Future<Response> Function() call) async {
  try {
    return await call();
  } on DioException catch (e) {
    if (!_isConnectivity(e)) rethrow;
    await Future<void>.delayed(const Duration(seconds: 2));
    return call();
  }
}

bool _isConnectivity(DioException e) => switch (e.type) {
      DioExceptionType.connectionError ||
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout =>
        true,
      _ => false,
    };

String _networkMessage(Object e, String fallback) {
  if (e is TimeoutException) return _slowServer;
  if (e is DioException) {
    if (e.type == DioExceptionType.connectionError) return _noInternet;
    if (_isConnectivity(e)) return _slowServer;
    if (e.type == DioExceptionType.badResponse) return apiErrorMessage(e, fallback);
  }
  return fallback;
}
