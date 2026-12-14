import 'package:bmp_app/core/calendar/occasions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Occasions.build', () {
    // Shapes as served by BMP_BE GET /calendar (Drik Panchang, New Delhi 2027).
    final events = [
      {
        'key': 'purnima',
        'name': 'Shravana Purnima',
        'dates': {'main': '2027-08-17', 'vrat': '2027-08-16'},
      },
      {
        'key': 'purnima',
        'name': 'Pausha Purnima',
        'dates': {'main': '2027-01-22', 'vrat': '2027-01-22'},
      },
      {
        'key': 'amavasya',
        'name': 'Phalguna Amavasya',
        'dates': {'main': '2027-03-08', 'darsha': '2027-03-07'},
      },
    ];

    final byDate = Occasions.build(events);

    test('marks the main date with the full name and a short chip label', () {
      final o = byDate['2027-08-17']!.single;
      expect(o.key, 'purnima');
      expect(o.label, 'Shravana Purnima');
      expect(o.short, 'Purnima');
    });

    test('adds a separate vrat day only when it differs', () {
      expect(byDate['2027-08-16']!.single.label, 'Shravana Purnima Vrat');
      expect(byDate['2027-08-16']!.single.short, 'Purnima Vrat');
      expect(byDate['2027-01-22']!.map((o) => o.label), ['Pausha Purnima']);
    });

    test('adds Darsha Amavasya on its own day', () {
      expect(byDate['2027-03-07']!.single.label, 'Darsha Amavasya');
      expect(byDate['2027-03-08']!.single.label, 'Phalguna Amavasya');
      expect(byDate['2027-03-08']!.single.short, 'Amavasya');
    });

    test('ignores malformed rows', () {
      expect(
        Occasions.build([
          {'key': 'purnima', 'name': 'X'},
        ]),
        isEmpty,
      );
    });

    test('keys days as yyyy-MM-dd', () {
      expect(Occasions.keyOf(DateTime(2027, 8, 6)), '2027-08-06');
    });
  });
}
