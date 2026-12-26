import 'package:bmp_app/core/api/bmp_api.dart';
import 'package:bmp_app/core/config.dart';
import 'package:bmp_app/core/storage/cookies.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/harness.dart';

/// Every BMP_BE endpoint: method, URL, body and auth header.
void main() {
  setUpAll(setUpHarness);
  setUp(() async {
    await resetHarness();
    Cookies.set('accessToken', 'TOK');
  });

  String u(String path) => AppConfig.api(path);

  Future<ApiCall> call(Future<Response> Function() f) async {
    FakeApi.calls.clear();
    await f();
    expect(FakeApi.calls, hasLength(1));
    return FakeApi.last;
  }

  test('createPoojaQuery repeats each key like the website', () {
    expect(BmpApi.createPoojaQuery({'a': 1, 'b': 'x'}), '&a=1&a&b=x&b');
    expect(BmpApi.createPoojaQuery({}), '');
  });

  final publicGets = <String, (Future<Response> Function(), String)>{
    'homeV2': (() => BmpApi.homeV2(location: 'L', language: 'G'), u('/pooja-global/home-v2?location=L&language=G')),
    'homeV2 default': (() => BmpApi.homeV2(), u('/pooja-global/home-v2?location=&language=')),
    'header': (() => BmpApi.header(location: 'L', language: 'G'), u('/pooja-global/header?&location=L&&language=G&')),
    'header bare': (() => BmpApi.header(location: ''), u('/pooja-global/header?')),
    'footer': (BmpApi.footer, u('/pooja-global/footer')),
    'appConfig': (() => BmpApi.appConfig('android', 5), u('/pooja-global/app-config?platform=android&buildNumber=5')),
    'allLocations': (BmpApi.allLocations, u('/pooja-locations?page=0&pageSize=100')),
    'allLanguages': (() => BmpApi.allLanguages(), u('/pooja-languages?page=0&pageSize=100')),
    'allLanguages status': (() => BmpApi.allLanguages(1), u('/pooja-languages?page=0&pageSize=100&status=1')),
    'geoLocation': (() => BmpApi.geoLocation(12.5, 77.25), u('/pooja-locations/l1?lat=12.5&long=77.25')),
    'pageSeo': (() => BmpApi.pageSeo('home'), u('pooja-seo?pageid=home')),
    'singleSeoByItem': (() => BmpApi.singleSeoByItem('?item=1'), u('pooja-seo?item=1')),
    'findPoojas everywhere': (() => BmpApi.findPoojas('griha pravesh'), u('/pooja/find?t=griha+pravesh&p=true')),
    'findPoojas': (() => BmpApi.findPoojas('x', locationId: 'L', languageId: 'G'), u('/pooja/find?t=x&p=true&language=G&location=L')),
    'searchPooja': (() => BmpApi.searchPooja('griha pravesh', 'L', 'G'), u('/pooja/find?t=griha+pravesh&language=G&location=L')),
    'singlePooja': (() => BmpApi.singlePooja('havan'), u('/pooja?slug=havan&slug')),
    'singlePooja extra': (() => BmpApi.singlePooja('havan', {'loc': 'x'}), u('/pooja?slug=havan&slug&loc=x&loc')),
    'allPoojaItems': (
      () => BmpApi.allPoojaItems({'category': 'c'}, currentPage: 3, recordsPerPage: 12, sort: 'price', sortOrder: -1),
      u('/pooja?page=2&pageSize=12&sort=price&sortOrder=-1&category=c&category'),
    ),
    'allPoojaItems defaults': (() => BmpApi.allPoojaItems({}), u('/pooja?page=0&pageSize=10&sort=name&sortOrder=1')),
    'poojaPackages': (() => BmpApi.poojaPackages('P'), u('/pooja-packages/P')),
    'poojaPackages e-pooja': (() => BmpApi.poojaPackages('P', ePooja: true), u('/pooja-packages/P?type-of-pooja=e-pooja')),
    'resolvePoojaPackageMap': (
      () => BmpApi.resolvePoojaPackageMap('P', 'L', 'G'),
      u('pooja-package-map/resolve?poojaId=P&locationId=L&languageId=G'),
    ),
    'poojaFaqItems': (() => BmpApi.poojaFaqItems(['a', 'b']), u('/pooja-faq??ids=a&ids=b&')),
    'poojaFaqItems e-pooja': (() => BmpApi.poojaFaqItems([], isEPooja: true), u('/pooja-faq??pooja-type=e-pooja&')),
    'allFaqs': (BmpApi.allFaqs, u('/pooja-faq?pageSize=100')),
    'customForm': (() => BmpApi.customForm('/x'), u('/pooja/custom-forms?pooja-path=/x')),
    'additionalOfferings': (() => BmpApi.additionalOfferings('P'), u('/pooja-ecommerce/pooja/P')),
    'additionalItemsByServiceId': (() => BmpApi.additionalItemsByServiceId('S'), u('/additional-items?serviceId=S')),
    'availableSlots': (() => BmpApi.availableSlots('?d=1'), u('/pooja-slot-restrictions/available-slots?d=1')),
    'slotRestrictions': (() => BmpApi.slotRestrictions('?d=1'), u('pooja-slot-restrictions?d=1')),
    'allCategories': (BmpApi.allCategories, u('/categories')),
    'subcategoriesOf': (() => BmpApi.subcategoriesOf('C'), u('/categories/subcategories?categoryName=C')),
    'allSubcategories': (() => BmpApi.allSubcategories('?a=1'), u('/categories/subcategories?a=1')),
    'allSubcategories default': (() => BmpApi.allSubcategories(), u('/categories/subcategories')),
    'poojaReviews': (() => BmpApi.poojaReviews('P', 2, 5), u('/pooja-reviews/P?page=1&pageSize=5&sort=createdAt')),
    'testimonials': (() => BmpApi.testimonials(1, 10), u('/testimonials/?page=0&pageSize=10')),
    'blogBySlug': (() => BmpApi.blogBySlug('s'), u('blogs?slug=s')),
    'allBlogs': (() => BmpApi.allBlogs(0, 9), u('blogs?page=0&pageSize=9&expand=all')),
    'couponOffers': (BmpApi.couponOffers, u('coupons/offers?platform=android')),
    'festivalExperience': (() => BmpApi.festivalExperience('?x=1'), u('festival-experience?x=1')),
  };

  group('public GETs', () {
    publicGets.forEach((name, spec) {
      test(name, () async {
        final c = await call(spec.$1);
        expect(c.method, 'GET');
        expect(c.uri.toString(), Uri.parse(spec.$2).toString());
        expect(c.headers.containsKey('Authorization'), isFalse);
        expect(c.headers['X-Client-Type'], 'website');
      });
    });
  });

  test('recordSearchMiss posts the search', () async {
    final c = await call(() => BmpApi.recordSearchMiss('tadinam', language: 'Hindi', city: 'Bangalore', foundElsewhere: true));
    expect(c.method, 'POST');
    expect(c.uri.path, '/pooja/search-miss');
    expect(c.data, {'query': 'tadinam', 'language': 'hindi', 'city': 'bangalore', 'foundElsewhere': true});
  });

  test('searchPooja falls back to the language cookie', () async {
    Cookies.set('language', 'cookieLang');
    final c = await call(() => BmpApi.searchPooja('x', null, null));
    expect(c.uri.queryParameters['language'], 'cookielang');
    expect(c.uri.queryParameters['location'], 'null');
  });

  final authed = <String, (Future<Response> Function(), String, String, Object?)>{
    'pendingOrderReview': (BmpApi.pendingOrderReview, 'GET', u('/pooja-reviews/pending'), null),
    'orderReview': (() => BmpApi.orderReview('O'), 'GET', u('/pooja-reviews/order/O'), null),
    'submitOrderReview': (
      () => BmpApi.submitOrderReview('O', {'panditRating': 5, 'tags': ['ON_TIME']}),
      'POST',
      u('/pooja-reviews/order/O'),
      {'panditRating': 5, 'tags': ['ON_TIME']},
    ),
    'dismissOrderReview': (() => BmpApi.dismissOrderReview('O'), 'POST', u('/pooja-reviews/order/O/dismiss'), <String, dynamic>{}),
    'logOrderReviewEvent': (
      () => BmpApi.logOrderReviewEvent({'event': 'rating_prompt_shown'}),
      'POST',
      u('/pooja-reviews/events'),
      {'event': 'rating_prompt_shown'},
    ),
    'userDetails': (() => BmpApi.userDetails(), 'GET', u('/auth'), null),
    'registerDeviceToken': (() => BmpApi.registerDeviceToken({'token': 't'}), 'POST', u('/device-tokens'), {'token': 't'}),
    'updateUser': (() => BmpApi.updateUser({'a': 1}), 'POST', u('/pooja-users/update'), {'a': 1}),
    'userAddresses': (BmpApi.userAddresses, 'GET', u('/pooja-users/address'), null),
    'addAddress': (() => BmpApi.addAddress({'a': 1}), 'POST', u('/pooja-users/address'), {'a': 1}),
    'updateAddress': (() => BmpApi.updateAddress('A', {'a': 2}), 'PATCH', u('/pooja-users/address/A'), {'a': 2}),
    'removeAddress': (() => BmpApi.removeAddress('A'), 'DELETE', u('/pooja-users/address/A'), <String, dynamic>{}),
    'wishlist': (() => BmpApi.wishlist(2, 4), 'GET', u('/pooja-wishlist?page=1&pageSize=4&sort=createdAt'), null),
    'addToWishlist': (() => BmpApi.addToWishlist({'poojaId': 'P'}), 'POST', u('/pooja-wishlist'), {'poojaId': 'P'}),
    'removeWishlist': (() => BmpApi.removeWishlist('W'), 'DELETE', u('/pooja-wishlist/W'), <String, dynamic>{}),
    'userCart': (() => BmpApi.userCart(1, 3), 'GET', u('/pooja-cart?page=0&pageSize=3'), null),
    'cartIdByPoojaId': (() => BmpApi.cartIdByPoojaId('P'), 'GET', u('/pooja-cart/?poojaId=P'), null),
    'addToCart': (() => BmpApi.addToCart({'p': 1}), 'POST', u('/pooja-cart'), {'p': 1}),
    'updateCart': (() => BmpApi.updateCart('C', {'q': 1}), 'PATCH', u('/pooja-cart/C'), {'q': 1}),
    'removeCartItem': (() => BmpApi.removeCartItem('C'), 'DELETE', u('/pooja-cart/C'), <String, dynamic>{}),
    'validateCoupon': (() => BmpApi.validateCoupon({'code': 'X'}), 'POST', u('coupons/validate'), {'code': 'X'}),
    'applyCouponToCart': (() => BmpApi.applyCouponToCart('C', {'c': 1}), 'POST', u('pooja-cart/C/payment-method'), {'c': 1}),
    'removeCouponFromCart': (
      () => BmpApi.removeCouponFromCart('C', {'c': 1}),
      'DELETE',
      u('pooja-cart/C/payment-method'),
      {'c': 1},
    ),
    'couponById': (() => BmpApi.couponById('K'), 'GET', u('coupons/K'), null),
    'coupons': (() => BmpApi.coupons('?a=1'), 'GET', u('coupons?a=1'), null),
    'createPaymentOrder': (
      () => BmpApi.createPaymentOrder(receipt: 'R', cartId: 'C', type: 1, amount: 100, address: 'A', extraDetailsByUser: 'E'),
      'POST',
      u('/orders'),
      {'cartId': 'C', 'paymentType': 1, 'amount': 100, 'extraDetailsByUser': 'E', 'address': 'A', 'receipt': 'R'},
    ),
    'createRemainingPaymentOrder': (() => BmpApi.createRemainingPaymentOrder('R'), 'POST', u('/orders'), {'receipt': 'R'}),
    'verifyPayment': (
      () => BmpApi.verifyPayment(razorPayPaymentId: 'p', razorPayOrderId: 'o', razorPaySignature: 's', orderId: 'O'),
      'POST',
      u('/orders/verify'),
      {'razorPayOrderId': 'o', 'razorPayPaymentId': 'p', 'razorPaySignature': 's', 'orderId': 'O'},
    ),
    'verifyPayment with cart': (
      () => BmpApi.verifyPayment(razorPayPaymentId: 'p', razorPayOrderId: 'o', razorPaySignature: 's', orderId: 'O', cartId: 'C'),
      'POST',
      u('/orders/verify'),
      {'razorPayOrderId': 'o', 'razorPayPaymentId': 'p', 'razorPaySignature': 's', 'cartId': 'C', 'orderId': 'O'},
    ),
    'allOrders': (() => BmpApi.allOrders(1, 6), 'GET', u('/orders/user/?page=0&pageSize=6&sort=createdAt&orderType=1'), null),
    'allOrders type': (() => BmpApi.allOrders(2, 6, orderType: 2), 'GET', u('/orders/user/?page=1&pageSize=6&sort=createdAt&orderType=2'), null),
    'orderById': (() => BmpApi.orderById('O'), 'GET', u('/orders/user/O'), null),
    'updateOrder': (() => BmpApi.updateOrder('O', {'s': 1}), 'PATCH', u('/orders/O'), {'s': 1}),
    'postEnquiry': (() => BmpApi.postEnquiry({'n': 1}), 'POST', u('pooja-leads'), {'n': 1}),
  };

  group('signed-in calls send the stored token', () {
    authed.forEach((name, spec) {
      test(name, () async {
        final c = await call(spec.$1);
        expect(c.method, spec.$2);
        expect(c.uri.toString(), Uri.parse(spec.$3).toString());
        expect(c.headers['Authorization'], 'Bearer TOK');
        if (spec.$4 != null) expect(c.data, spec.$4);
      });
    });
  });

  test('explicit tokens override the stored one', () async {
    expect((await call(() => BmpApi.userDetails('X'))).headers['Authorization'], 'Bearer X');
    expect((await call(() => BmpApi.addToCart({}, 'X'))).headers['Authorization'], 'Bearer X');
    expect((await call(() => BmpApi.updateCart('c', {}, 'X'))).headers['Authorization'], 'Bearer X');
    expect((await call(() => BmpApi.validateCoupon({}, 'X'))).headers['Authorization'], 'Bearer X');
    expect((await call(() => BmpApi.applyCouponToCart('c', {}, 'X'))).headers['Authorization'], 'Bearer X');
    expect((await call(() => BmpApi.removeCouponFromCart('c', {}, 'X'))).headers['Authorization'], 'Bearer X');
    expect((await call(() => BmpApi.couponById('c', 'X'))).headers['Authorization'], 'Bearer X');
  });

  group('auth endpoints', () {
    test('sendPhoneOtp goes through the website relay', () async {
      final c = await call(() => BmpApi.sendPhoneOtp('9876543210'));
      expect(c.uri.toString(), '${AppConfig.siteUrl}/api/auth/send-otp');
      expect(c.data, {'phone': '9876543210'});
      expect(c.headers.containsKey('Authorization'), isFalse);
    });

    test('email OTP send / verify', () async {
      var c = await call(() => BmpApi.sendEmailOtp('a@b.c'));
      expect(c.uri.toString(), u('/auth/email/send-otp'));
      expect(c.data, {'email': 'a@b.c'});
      c = await call(() => BmpApi.verifyEmailOtp('a@b.c', '123456', 'A'));
      expect(c.uri.toString(), u('/auth/email/verify-otp'));
      expect(c.data, {'email': 'a@b.c', 'otp': '123456'});
      expect(c.headers['Authorization'], 'Bearer A');
    });

    test('verifyPhoneOtp omits absent ids and the (disabled) push token', () async {
      var c = await call(() => BmpApi.verifyPhoneOtp('9', '1', null));
      expect(c.data, {'phone': '9', 'otp': '1'});
      c = await call(() => BmpApi.verifyPhoneOtp('9', '1', 'A', cartId: 'C', guestUserId: 'G'));
      expect(c.data, {'phone': '9', 'otp': '1', 'cartId': 'C', 'guestUserId': 'G'});
      expect(c.headers['Authorization'], 'Bearer A');
    });

    test('guestLogin sends an empty bearer', () async {
      final c = await call(BmpApi.guestLogin);
      expect(c.uri.toString(), u('/auth/guest-login'));
      expect(c.headers['Authorization'], 'Bearer ');
    });

    test('removeDeviceToken uses the token it is given', () async {
      final c = await call(() => BmpApi.removeDeviceToken('dev', 'OLD'));
      expect(c.method, 'DELETE');
      expect(c.data, {'token': 'dev'});
      expect(c.headers['Authorization'], 'Bearer OLD');
    });

    test('uploadProfileImage posts multipart', () async {
      final c = await call(() => BmpApi.uploadProfileImage(FormData.fromMap({'f': 'x'})));
      expect(c.uri.toString(), u('/pooja-users/profile-image'));
      expect(c.headers['Content-Type'], contains('multipart/form-data'));
    });

    test('postGlobalLeadCapture sends no token', () async {
      final c = await call(() => BmpApi.postGlobalLeadCapture({'phone': '9'}));
      expect(c.uri.toString(), u('/pooja-leads/crm/generic'));
      expect(c.headers.containsKey('Authorization'), isFalse);
      expect(c.data, {'phone': '9'});
    });
  });

  test('signed-out calls send no Authorization header', () async {
    Cookies.remove('accessToken');
    final c = await call(BmpApi.userAddresses);
    expect(c.headers.containsKey('Authorization'), isFalse);
  });
}
