import 'package:bmp_app/core/config.dart';
import 'package:bmp_app/core/constants.dart';
import 'package:bmp_app/core/utils/launch.dart';
import 'package:bmp_app/core/utils/leads.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/harness.dart';

void main() {
  setUpAll(setUpHarness);
  setUp(resetHarness);

  group('createCrmLeadEnquiryBody', () {
    test('maps known fields to CRM names and stringifies values', () {
      final body = createCrmLeadEnquiryBody({
        'phone': 9876543210,
        'name': 'Asha',
        'email': 'a@b.c',
        'city': 'Pune',
        'pujaType': 'Havan',
        'date': '2026-01-05',
        'language': 'Hindi',
      });
      expect(body, {
        'phone': '9876543210',
        'fullName': 'Asha',
        'email': 'a@b.c',
        'city': 'Pune',
        'pooja-enquired': 'Havan',
        'booking_date': '2026-01-05',
        'language': 'Hindi',
      });
    });

    test('drops nulls', () {
      expect(createCrmLeadEnquiryBody({'phone': null, 'name': 'A'}), {'fullName': 'A'});
    });

    test('folds unknown fields into the other-details key', () {
      final body = createCrmLeadEnquiryBody({'phone': '9', 'budget': 5000, 'note': 'hi'});
      expect(body['phone'], '9');
      expect(body[crmLeadsFieldMap['otherDetails']], 'budget: 5000 | note: hi');
    });

    test('otherDetails itself is never copied verbatim', () {
      final body = createCrmLeadEnquiryBody({'otherDetails': 'x'});
      expect(body.values, isNot(contains('x')));
    });

    test('empty form → empty body', () => expect(createCrmLeadEnquiryBody({}), isEmpty));
  });

  group('isValidIndianMobile', () {
    test('accepts 10 digits starting 6-9', () {
      for (final p in ['6000000000', '7123456789', '8999999999', '9876543210']) {
        expect(isValidIndianMobile(p), isTrue, reason: p);
      }
    });
    test('rejects everything else', () {
      for (final p in ['5876543210', '987654321', '98765432100', '+919876543210', 'abcdefghij', '']) {
        expect(isValidIndianMobile(p), isFalse, reason: p);
      }
    });
  });

  test('titleCase', () {
    expect(titleCase('book-a-pandit now'), 'Book A Pandit Now');
    expect(titleCase(''), '');
  });

  group('launch helpers', () {
    test('whatsappLink encodes the message', () {
      expect(whatsappLink('Hi there & bye'), 'https://wa.me/${AppConfig.whatsappNumber}?text=Hi%20there%20%26%20bye');
      expect(whatsappLink('x', '911'), 'https://wa.me/911?text=x');
    });

    test('pageReference points at the website', () {
      expect(pageReference('/faq'), 'Reference: ${AppConfig.siteUrl}/faq');
    });

    test('openExternal hands the URL to url_launcher', () async {
      await openExternal('https://example.com/a');
      expect(launcher.launched, ['https://example.com/a']);
    });

    test('callPhone adds tel: only when missing', () async {
      await callPhone();
      await callPhone('tel:123');
      await callPhone('456');
      expect(launcher.launched, ['tel:${AppConfig.phoneNumber}', 'tel:123', 'tel:456']);
    });

    test('openWhatsApp opens the wa.me link', () async {
      await openWhatsApp('Namaste');
      expect(launcher.launched.single, whatsappLink('Namaste'));
    });
  });

  group('AppConfig', () {
    test('api joins without doubling the slash', () {
      expect(AppConfig.apiHost.endsWith('/'), isTrue);
      expect(AppConfig.api('/pooja'), '${AppConfig.apiHost}pooja');
      expect(AppConfig.api('pooja'), '${AppConfig.apiHost}pooja');
    });
    test('contact numbers are consistent', () {
      expect(AppConfig.phoneNumber, '+${AppConfig.whatsappNumber}');
      expect(AppConfig.siteUrl, startsWith('https://'));
    });
  });

  group('constants', () {
    test('time slots are labelled and unique', () {
      expect(timeSlotOptions.toSet().length, timeSlotOptions.length);
      for (final s in timeSlotOptions) {
        expect(s, matches(RegExp(r'^(Morning|Afternoon|Evening) \(\d+[AP]M to \d+[AP]M\)$')));
      }
    });
    test('booking stages are in order', () {
      expect(poojaBookingStages, ['Booked', 'Assigning Pandit', 'Pandit Assigned', 'Pooja Completed']);
    });
    test('resolveSlotHighlightIcon matches the Ganesh pooja only', () {
      expect(resolveSlotHighlightIcon('Ganesh Sthapana and Visarjan Puja', 'pune', 'hindi'), '/icons/ganpati.svg');
      expect(resolveSlotHighlightIcon('  ganesh sthapana and visarjan puja ', null, null), '/icons/ganpati.svg');
      expect(resolveSlotHighlightIcon('Satyanarayan Puja', 'pune', 'hindi'), isNull);
      expect(resolveSlotHighlightIcon(null, null, null), isNull);
    });
    test('ePoojaLocationId is a Mongo id', () => expect(ePoojaLocationId, matches(RegExp(r'^[0-9a-f]{24}$'))));
  });
}
