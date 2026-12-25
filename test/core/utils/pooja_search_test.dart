import 'package:bmp_app/core/utils/pooja_search.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fixtures.dart';

void main() {
  group('nameMatches', () {
    for (final (q, name) in const [
      ('Tadinam', 'Taddinam '),
      ('thadhinam', 'Pitru Paksha Taddinam'),
      ('Tadinam Puja', 'Taddinam'),
      ('tadin', 'Taddinam'),
      ('tadinam tamil', 'Taddinam'),
      ('grihapravesh', 'Griha Pravesh Puja'),
      ('Satya Narayan', 'Satyanarayan Puja'),
      ('ganapati homam', 'Ganapathi Homam'),
      ('havan', 'Chandi Havan'),
    ]) {
      test('$q finds $name', () => expect(nameMatches(q, name, ['Tamil', 'Bangalore']), isTrue));
    }
    for (final (q, name) in const [
      ('Tadinam', 'Swayampaka/Seedha Daan For Brahmins'),
      ('Tadinam', 'Annadanam for Brahmins'),
      ('Tadinam Puja', 'Ganesh Puja'),
      ('Bhagavathi Seva', 'Satyanarayan Puja'),
    ]) {
      test('$q is not $name', () => expect(nameMatches(q, name), isFalse));
    }
  });

  test('searchText drops puja, languages and cities, but never everything', () {
    expect(searchText('Tadinam Puja in Tamil', ['Tamil']), 'tadinam in');
    expect(searchText(' Pooja ', const []), 'Pooja');
  });

  test('poojaLinkPath reads website links only', () {
    const path = '/telugu/bangalore/pooja/taddinam-';
    expect(poojaLinkPath('https://bookmypoojaonline.com/telugu/bangalore/pooja/taddinam-'), path);
    expect(poojaLinkPath('Book here: https://www.bookmypoojaonline.com/Telugu/Bangalore/pooja/taddinam-?utm=x thanks'), path);
    expect(poojaLinkPath('bookmypoojaonline.com/telugu/bangalore/pooja/taddinam-'), path);
    expect(poojaLinkPath('https://bookmypoojaonline.com/telugu/bangalore/pooja'), isNull);
    expect(poojaLinkPath('https://evil-bookmypoojaonline.com/a/b/pooja/c'), isNull);
    expect(poojaLinkPath('taddinam'), isNull);
  });

  group('sortPoojaResults', () {
    Map<String, dynamic> rec(String slug, List<String> lang, List<String> loc, {bool status = true}) =>
        {'name': slug, 'slug': slug, 'language': lang, 'location': loc, 'status': status};
    PoojaSearchResults run(List<Map<String, dynamic>> everywhere,
            {List<Map<String, dynamic>> selected = const [], String query = 'taddinam'}) =>
        sortPoojaResults(
          query: query,
          language: 'hindi',
          city: 'bangalore',
          languages: languages,
          locations: locations,
          selected: selected,
          everywhere: everywhere,
        );

    test('prefers the current city, merging per-city records', () {
      final r = run([rec('taddinam', ['lang-ta'], ['loc-pune']), rec('taddinam', ['lang-ta'], ['loc-blr'])]);
      expect(r.elsewhere.single.path, '/tamil/bangalore/pooja/taddinam');
    });

    test('drops pairs that cannot be opened', () {
      final r = run([
        rec('taddinam', ['inactive'], ['loc-blr']),
        rec('taddinam-2', ['lang-ta'], ['loc-kol']),
        rec('taddinam-3', ['lang-ta'], ['loc-blr'], status: false),
      ]);
      expect(r.isEmpty, isTrue);
    });

    test('the same record is not repeated as elsewhere', () {
      final p = rec('taddinam', ['lang-hi'], ['loc-blr']);
      final r = run([p], selected: [p]);
      expect(r.here, hasLength(1));
      expect(r.elsewhere, isEmpty);
    });

    test('another name for the pooja finds it, in any script', () {
      final p = {...rec('taddinam', ['lang-ta'], ['loc-blr']), 'aliases': ['Shraddham', 'തദ്ദിനം']};
      expect(run([p], query: 'shradham').elsewhere.single.matchedAlias, 'Shraddham');
      expect(run([p], query: 'തദ്ദിനം').elsewhere.single.matchedAlias, 'തദ്ദിനം');
      expect(run([p]).elsewhere.single.matchedAlias, isNull);
      expect(run([p], query: 'griha pravesh').isEmpty, isTrue);
    });

    test('a city typed in the query wins', () {
      final r = run([rec('taddinam', ['lang-ta'], ['loc-blr', 'loc-pune'])], query: 'taddinam pune');
      expect(r.elsewhere.single.city, 'Pune');
    });
  });
}
