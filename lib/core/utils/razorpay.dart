import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

import '../config.dart';
import 'json.dart';

/// What `displayRazorpay` resolves with on the website.
class RazorpayResult {
  RazorpayResult(this.paymentId, this.orderId, this.signature);
  final String paymentId;
  final String orderId;
  final String signature;
}

/// Thrown when checkout fails or is dismissed; [cancelled] mirrors the
/// website's `e.error.code === "PAYMENT_CANCELLED"` check.
class RazorpayFailure implements Exception {
  RazorpayFailure(this.code, this.message);
  final int? code;
  final String? message;

  /// Checkout never came up within [checkoutOpenTimeout].
  static const int openTimeout = -1;

  /// The user went through checkout but no result came back from the SDK
  /// (e.g. Android recreated the app while a UPI app was in front). Money
  /// may have been taken, so this must not read as "payment failed".
  static const int noResult = -2;

  bool get cancelled => code == Razorpay.PAYMENT_CANCELLED;
  bool get unknownOutcome => code == noResult;

  /// A message for anything but a user cancel; null when the user dismissed it.
  String? get toast => switch (code) {
        Razorpay.PAYMENT_CANCELLED => null,
        Razorpay.INVALID_OPTIONS when message != null => message,
        Razorpay.NETWORK_ERROR => 'No internet connection. Please check your network and try again.',
        openTimeout => 'Could not open the payment page. Please check your internet and try again.',
        noResult => "We couldn't confirm your payment. If money was deducted, the booking will appear "
            'in My Orders shortly, or call us for help.',
        _ => 'Payment failed. Please try again.',
      };

  @override
  String toString() => 'RazorpayFailure($code, $message)';
}

/// How long checkout may take to appear, and how long to wait for its result
/// once the user is back in the app.
const checkoutOpenTimeout = Duration(seconds: 20);

/// The razorpay_flutter plugin's channel. `Razorpay.open` is fire-and-forget
/// (`async void`): a platform exception there is swallowed and the caller
/// waits forever, so checkout is driven through the channel directly and
/// every outcome — success, failure, cancel, plugin error — returns here.
const _channel = MethodChannel('razorpay_flutter');

bool _open = false;

/// utils/utils.jsx `displayRazorpay` on the native Razorpay Android/iOS SDK
/// (standard checkout: UPI apps, cards, netbanking, wallets).
///
/// Never hangs: it fails with [RazorpayFailure.openTimeout] if checkout does
/// not come up within [checkoutOpenTimeout], and with
/// [RazorpayFailure.noResult] if the user is back in the app but no result
/// arrives (after asking the plugin to `resync` a result it may be holding
/// for a recreated activity). There is no limit while checkout is on screen:
/// the user may take minutes in a UPI app.
Future<RazorpayResult> displayRazorpay({
  required int amount,
  required String razorpayOrderId,
  Json? userData,
}) async {
  if (AppConfig.razorpayKey.isEmpty) {
    // Built without `--dart-define-from-file=env/prod.json` (the Gradle
    // release guard should make this impossible for Play builds).
    throw RazorpayFailure(Razorpay.INVALID_OPTIONS, 'Payments are not configured in this build. Please update the app.');
  }
  if (razorpayOrderId.isEmpty) throw RazorpayFailure(Razorpay.INVALID_OPTIONS, 'Missing payment order. Please try again.');
  if (amount <= 0) throw RazorpayFailure(Razorpay.INVALID_OPTIONS, 'Invalid payment amount.');
  if (_open) throw RazorpayFailure(Razorpay.PAYMENT_CANCELLED, 'Checkout already open');

  final name = strOrNull(userData?['username']) ?? strOrNull(userData?['userName']);
  final email = strOrNull(userData?['email']);
  final phone = strOrNull(userData?['phone']);

  _open = true;
  final watch = _CheckoutWatch();
  try {
    _channel.invokeMethod<Map<dynamic, dynamic>>('open', {
      'key': AppConfig.razorpayKey,
      'amount': amount,
      'currency': 'INR',
      'name': 'BookMyPooja',
      'description': 'Transaction',
      'order_id': razorpayOrderId,
      'prefill': {'name': ?name, 'email': ?email, 'contact': ?phone},
      'theme': {'color': '#8A1C23'},
      'retry': {'enabled': true, 'max_count': 3},
      'send_sms_hash': true,
    }).then(watch.reply, onError: watch.error);
    return _parse(await watch.result, razorpayOrderId);
  } on PlatformException catch (e) {
    throw RazorpayFailure(Razorpay.UNKNOWN_ERROR, e.message ?? e.code);
  } on MissingPluginException catch (e) {
    throw RazorpayFailure(Razorpay.INCOMPATIBLE_PLUGIN, e.message);
  } finally {
    watch.dispose();
    _open = false;
  }
}

RazorpayResult _parse(Map<dynamic, dynamic>? reply, String razorpayOrderId) {
  final data = reply?['data'];
  final d = data is Map ? data : const {};
  switch (reply?['type']) {
    case 0:
      final paymentId = str(d['razorpay_payment_id']);
      if (paymentId.isEmpty) throw RazorpayFailure(RazorpayFailure.noResult, 'Success without a payment id');
      return RazorpayResult(
        paymentId,
        strOrNull(d['razorpay_order_id']) ?? razorpayOrderId,
        str(d['razorpay_signature']),
      );
    case 1:
      throw RazorpayFailure(d['code'] is int ? d['code'] as int : Razorpay.UNKNOWN_ERROR, strOrNull(d['message']));
    case 2:
      // External wallet chosen: the website ignores it too.
      throw RazorpayFailure(Razorpay.PAYMENT_CANCELLED, 'External wallet: ${str(d['external_wallet'])}');
    default:
      throw RazorpayFailure(RazorpayFailure.noResult, 'No response from checkout');
  }
}

/// Follows the app lifecycle around one checkout. Razorpay's CheckoutActivity
/// covers the Flutter activity, so it shows up here as the app leaving
/// `resumed`: that is how we know checkout actually opened.
class _CheckoutWatch with WidgetsBindingObserver {
  _CheckoutWatch() {
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer(checkoutOpenTimeout, () {
      _fail(RazorpayFailure(RazorpayFailure.openTimeout, 'Checkout did not open'));
    });
  }

  final _done = Completer<Map<dynamic, dynamic>?>();
  Timer? _timer;
  Timer? _resyncTimer;
  bool _left = false;

  Future<Map<dynamic, dynamic>?> get result => _done.future;

  void reply(Map<dynamic, dynamic>? r) {
    if (!_done.isCompleted) _done.complete(r);
  }

  void error(Object e, StackTrace s) {
    if (!_done.isCompleted) _done.completeError(e, s);
  }

  void _fail(RazorpayFailure f) => error(f, StackTrace.current);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_done.isCompleted) return;
    // Razorpay's CheckoutActivity is translucent, so the Flutter activity
    // under it is only paused (inactive), not stopped (hidden); a UPI app
    // opened from checkout stops it.
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      // Checkout (or a UPI app it launched) is in front: no time limit now.
      _left = true;
      _timer?.cancel();
      _resyncTimer?.cancel();
    } else if (state == AppLifecycleState.resumed && _left) {
      // Back from checkout. The SDK normally replies right away; if not, ask
      // the plugin for a reply it may be holding, then give up.
      _resyncTimer = Timer(const Duration(seconds: 3), _resync);
      _timer = Timer(checkoutOpenTimeout, () {
        _fail(RazorpayFailure(RazorpayFailure.noResult, 'No result after returning from checkout'));
      });
    }
  }

  Future<void> _resync() async {
    try {
      final r = await _channel.invokeMethod<Map<dynamic, dynamic>>('resync');
      if (r != null) reply(r);
    } catch (_) {}
  }

  void dispose() {
    _timer?.cancel();
    _resyncTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
  }
}
