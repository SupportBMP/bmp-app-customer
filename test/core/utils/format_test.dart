import 'package:bmp_app/core/utils/format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('formatAmountPutComma', () {
    test('groups thousands western-style', () {
      expect(formatAmountPutComma(0), '0');
      expect(formatAmountPutComma(999), '999');
      expect(formatAmountPutComma(1000), '1,000');
      expect(formatAmountPutComma(1234567), '1,234,567');
      expect(formatAmountPutComma('2500'), '2,500');
    });
    test('keeps the decimals untouched', () {
      expect(formatAmountPutComma(1234.5), '1,234.5');
      expect(formatAmountPutComma('1000000.255'), '1,000,000.255');
    });
    test('null → empty', () => expect(formatAmountPutComma(null), ''));
  });

  group('formatDateToDDMMYYYY', () {
    test('formats a local date', () {
      expect(formatDateToDDMMYYYY('2026-01-05T10:00:00'), '05-01-2026');
      expect(formatDateToDDMMYYYY('2026-12-31'), '31-12-2026');
    });
    test('bad input → empty', () {
      expect(formatDateToDDMMYYYY(null), '');
      expect(formatDateToDDMMYYYY('not a date'), '');
      expect(formatDateToDDMMYYYY(12), '');
    });
  });

  group('isoDateToDDMMYYYY / ddmmyyyyToIsoDate', () {
    test('swap the parts both ways', () {
      expect(isoDateToDDMMYYYY('2026-01-05'), '05-01-2026');
      expect(ddmmyyyyToIsoDate('05-01-2026'), '2026-01-05');
      expect(ddmmyyyyToIsoDate(isoDateToDDMMYYYY('2024-02-29')), '2024-02-29');
    });
    test('empty or malformed → empty', () {
      for (final f in [isoDateToDDMMYYYY, ddmmyyyyToIsoDate]) {
        expect(f(null), '');
        expect(f(''), '');
        expect(f('2026-01'), '');
      }
    });
  });

  group('convertToIST', () {
    test('shifts UTC by +5:30', () {
      expect(convertToIST('2026-01-05T00:00:00Z'), '05/01/2026, 05:30');
      expect(convertToIST('2026-01-05T20:00:00Z'), '06/01/2026, 01:30');
    });
    test('bad input → empty', () {
      expect(convertToIST(null), '');
      expect(convertToIST('nope'), '');
    });
  });

  group('formatOrdinalDate', () {
    test('picks the right suffix', () {
      String day(int d) => formatOrdinalDate('2026-01-${d.toString().padLeft(2, '0')}T10:30:00Z');
      expect(day(1), '1st January 2026 - 10.30');
      expect(day(2), '2nd January 2026 - 10.30');
      expect(day(3), '3rd January 2026 - 10.30');
      expect(day(4), '4th January 2026 - 10.30');
      expect(day(11), '11th January 2026 - 10.30');
      expect(day(12), '12th January 2026 - 10.30');
      expect(day(13), '13th January 2026 - 10.30');
      expect(day(21), '21st January 2026 - 10.30');
      expect(day(22), '22nd January 2026 - 10.30');
      expect(day(23), '23rd January 2026 - 10.30');
      expect(day(31), '31st January 2026 - 10.30');
    });
    test('pads hours and minutes', () {
      expect(formatOrdinalDate('2026-03-09T04:05:00Z'), '9th March 2026 - 04.05');
    });
    test('returns unparseable input as text', () {
      expect(formatOrdinalDate('tomorrow'), 'tomorrow');
      expect(formatOrdinalDate(null), '');
    });
  });

  group('capitalizeWord', () {
    test('upper-cases the first letter only', () {
      expect(capitalizeWord('hELLO'), 'Hello');
      expect(capitalizeWord('a'), 'A');
    });
    test('blank → empty', () {
      expect(capitalizeWord(null), '');
      expect(capitalizeWord('   '), '');
    });
  });

  group('toDisplayName', () {
    test('turns slugs into titles', () {
      expect(toDisplayName('griha-pravesh-pooja'), 'Griha Pravesh Pooja');
      expect(toDisplayName('bangalore'), 'Bangalore');
      expect(toDisplayName(null), '');
    });
    test('special-cases E-Pooja', () {
      expect(toDisplayName('e-pooja'), 'E-Pooja');
      expect(toDisplayName('e-pooja-special'), 'E Pooja Special');
    });
  });

  group('cssCapitalize', () {
    test('capitalises after start, space, dash, slash and paren', () {
      expect(cssCapitalize('hello world'), 'Hello World');
      expect(cssCapitalize('e-pooja/home (online)'), 'E-Pooja/Home (Online)');
      expect(cssCapitalize('ALREADY'), 'ALREADY');
      expect(cssCapitalize(''), '');
    });
  });
}
