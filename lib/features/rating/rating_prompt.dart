import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/api/bmp_api.dart';
import '../../core/app_update/app_update_gate.dart';
import '../../core/utils/json.dart';
import '../../core/utils/payment_flow.dart';
import '../../core/widgets/splash_screen.dart';
import 'rating_models.dart';
import 'rating_sheet.dart';

/// Shows the rating sheet on app open for the latest completed, unrated
/// order (BMP_BE `GET /pooja-reviews/pending` picks it and applies the
/// 30-day window, the 24h "Not now" gap, the 3-dismissal cap and the
/// "balance still due" rule).
///
/// App side rules:
///  * at most one prompt per app session (a push-opened sheet counts);
///  * never during sign-in, checkout or a payment, and never on top of
///    another popup (dialog, bottom sheet, splash, update card).
class RatingPrompt {
  RatingPrompt._();

  static final RatingPrompt instance = RatingPrompt._();

  /// Keeps count of dialogs / sheets on the app navigator.
  final NavigatorObserver observer = _PopupObserver();

  static const _startDelay = Duration(seconds: 4);
  static const _retryEvery = Duration(seconds: 5);
  static const _maxWait = Duration(minutes: 2);

  /// Re-check after the app comes back from the background this long later.
  static const _resumeRecheck = Duration(minutes: 30);

  GoRouter? _router;
  bool _signedIn = false;
  bool _shownThisSession = false;
  bool _checking = false;
  DateTime? _lastCheck;
  AppLifecycleListener? _lifecycle;

  void attachRouter(GoRouter router) {
    _router = router;
    _lifecycle ??= AppLifecycleListener(
      onResume: () {
        final last = _lastCheck;
        if (last == null || DateTime.now().difference(last) >= _resumeRecheck) _schedule();
      },
    );
  }

  /// [user] is `authProvider`'s value (null signed out, `userType == 3` guest).
  void onUserChanged(Json? user) {
    final signedIn = user != null && user.isNotEmpty && intOf(user['userType']) != 3;
    final becameSignedIn = signedIn && !_signedIn;
    _signedIn = signedIn;
    if (becameSignedIn) _schedule();
  }

  /// A sheet opened some other way (push tap, order page) is this session's prompt.
  void markShown() => _shownThisSession = true;

  void _schedule() {
    if (_shownThisSession || _checking || !_signedIn) return;
    unawaited(_run());
  }

  Future<void> _run() async {
    _checking = true;
    _lastCheck = DateTime.now();
    try {
      await Future<void>.delayed(_startDelay);
      if (_shownThisSession || !_signedIn) return;

      final d = obj((await BmpApi.pendingOrderReview()).data);
      final pending = pick(d, ['body', 'pending']);
      if (intOf(d['statusCode']) != 200 || pending is! Map) return;
      final ctx = RatingContext.fromJson(obj(pending));
      if (ctx.orderId.isEmpty) return;

      final until = DateTime.now().add(_maxWait);
      while (!_canShowNow()) {
        if (DateTime.now().isAfter(until) || _shownThisSession || !_signedIn) return;
        await Future<void>.delayed(_retryEvery);
      }
      if (_shownThisSession) return;
      final context = _router?.routerDelegate.navigatorKey.currentContext;
      if (context == null || !context.mounted) return;
      _shownThisSession = true;
      await showRatingSheet(context, orderId: ctx.orderId, source: RatingSource.appOpen, initial: ctx);
    } catch (e) {
      debugPrint('[rating] app-open check failed: $e');
    } finally {
      _checking = false;
    }
  }

  static const _blockedPrefixes = ['/auth', '/oauth', '/booking', '/user/cart', '/enquiry'];

  bool _canShowNow() {
    if (ratingSheetOpen || SplashOverlay.showing || AppUpdateGate.overlayShowing) return false;
    if (paymentsInProgress.value > 0) return false;
    if ((observer as _PopupObserver).popups > 0) return false;
    final router = _router;
    if (router == null) return false;
    final Uri uri;
    try {
      uri = router.state.uri;
    } catch (_) {
      return false;
    }
    if (_blockedPrefixes.any(uri.path.startsWith)) return false;
    // The order page already opens the sheet for ?type=review.
    if (uri.queryParameters['type'] == 'review') return false;
    return true;
  }
}

class _PopupObserver extends NavigatorObserver {
  int popups = 0;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PopupRoute) popups++;
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PopupRoute && popups > 0) popups--;
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PopupRoute && popups > 0) popups--;
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    if (oldRoute is PopupRoute && popups > 0) popups--;
    if (newRoute is PopupRoute) popups++;
  }
}
