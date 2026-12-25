/// Search across every language and city, not just the selected pair.
///
/// `/pooja/find` filters by the selected language + city and also matches on
/// descriptions, so a pooja offered only in Telugu either vanishes or is
/// replaced by unrelated Hindi ones. These helpers sort what the backend
/// returns into "here", "elsewhere" and merely "related".
library;

import 'dart:math';

import '../config.dart';
import '../state/app_state.dart';
import 'json.dart';

/// Say nothing about which pooja is wanted; also left out of the API query.
const _noise = {'puja', 'pooja', 'pujas', 'poojas', 'pooje', 'poojai', 'pujai'};

/// Kinds of ritual: sent to the API, but no reason to call a name a match.
const _kinds = {'homam', 'homa', 'havan', 'hawan', 'the', 'for', 'and', 'of', 'in'};

/// A pooja in one language, with the city it should be opened in.
class PoojaHit {
  const PoojaHit(this.pooja, {required this.language, required this.city, this.matchedAlias});
  final Json pooja;
  final String language;
  final String city;

  /// The other name the visitor searched by, when [name] itself didn't match.
  final String? matchedAlias;

  String get name => str(pooja['name']).trim();
  String get path => '/${language.toLowerCase()}/${city.toLowerCase()}/pooja/${str(pooja['slug'])}';
}

class PoojaSearchResults {
  const PoojaSearchResults({this.here = const [], this.elsewhere = const [], this.related = const []});

  /// Name matches in the selected language and city.
  final List<PoojaHit> here;

  /// Name matches offered only in another language and/or city.
  final List<PoojaHit> elsewhere;

  /// In the selected language and city, but the name doesn't match.
  final List<PoojaHit> related;

  bool get isEmpty => here.isEmpty && elsewhere.isEmpty && related.isEmpty;
}

List<String> _words(String s) =>
    s.toLowerCase().split(RegExp(r'[^\p{L}\p{M}\p{N}]+', unicode: true)).where((w) => w.isNotEmpty).toList();

/// Folds the common ways of spelling one Indian word in English:
/// Tadinam / Taddinam / Thadhinam, Pooja / Puja, Shiva / Siva.
String _fold(String word) => word
    .replaceAll('ee', 'i')
    .replaceAll('oo', 'u')
    .replaceAll('w', 'v')
    .replaceAll('h', '')
    .replaceAllMapped(RegExp(r'(.)\1+'), (m) => m[1]!);

int _distance(String a, String b) {
  var prev = List.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final cur = [i, ...List.filled(b.length, 0)];
    for (var j = 1; j <= b.length; j++) {
      cur[j] = min(min(cur[j - 1], prev[j]) + 1, prev[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1));
    }
    prev = cur;
  }
  return prev.last;
}

bool _wordMatches(String q, String word) {
  if (word.startsWith(q) || (q.length >= 4 && word.contains(q))) return true;
  if (q.length < 5) return false;
  // Compare with the start of the word too, so half-typed words still match.
  final start = word.substring(0, min(q.length, word.length));
  return min(_distance(q, word), _distance(q, start)) <= (q.length >= 9 ? 2 : 1);
}

/// What to send to the API: [query] without "puja" and language/city names,
/// which otherwise fill the ten results with every "… Puja".
String searchText(String query, Iterable<String> places) {
  final skip = {..._noise, for (final p in places) ..._words(p)};
  final kept = _words(query).where((w) => !skip.contains(w)).join(' ');
  return kept.isEmpty ? query.trim() : kept;
}

/// Whether [name] is what the visitor typed, allowing for spelling.
bool nameMatches(String query, String name, [Iterable<String> places = const []]) {
  final all = _words(searchText(query, places));
  final specific = all.where((w) => !_kinds.contains(w)).toList();
  final wanted = (specific.isEmpty ? all : specific).map(_fold).where((w) => w.isNotEmpty).toList();
  final words = _words(name).map(_fold).toList();
  if (wanted.isEmpty) return false;
  if (wanted.every((q) => words.any((w) => _wordMatches(q, w)))) return true;
  // "Grihapravesh" for "Griha Pravesh".
  final joined = wanted.join();
  return joined.length >= 5 && words.join().contains(joined);
}

/// The in-app path of a pasted website link to a pooja, or null.
String? poojaLinkPath(String text) {
  final host = RegExp.escape(Uri.parse(AppConfig.siteUrl).host);
  final m = RegExp('(?:^|\\s|//|www\\.)$host/([^/\\s?#]+)/([^/\\s?#]+)/pooja/([^/\\s?#]+)', caseSensitive: false).firstMatch(text);
  return m == null ? null : '/${m[1]!.toLowerCase()}/${m[2]!.toLowerCase()}/pooja/${m[3]}';
}

/// Sorts API records into [PoojaSearchResults].
///
/// [selected] answered the query for [language] + [city]; [everywhere] the
/// wider ones. Records carry `language` and `location` id lists. Pairs the app
/// can't open (inactive language, hidden city, unpublished pooja) are dropped.
PoojaSearchResults sortPoojaResults({
  required String query,
  required String language,
  required String city,
  required List<Json> languages,
  required List<Json> locations,
  List<Json> selected = const [],
  List<Json> everywhere = const [],
}) {
  bool same(String a, String b) => a.toLowerCase() == b.toLowerCase();
  final langNames = {for (final l in languages) str(l['_id']): str(l['languageName'])};
  final cityNames = {for (final l in filterVisibleLocations(locations)) str(l['_id']): str(l['locationName'])};
  final places = [...langNames.values, ...cityNames.values];

  // slug + language → record and all its cities. The backend keeps some
  // poojas as one record per city.
  final found = <(String, String), (Json, Set<String>)>{};
  void add(Json p, String lang, Iterable<String> cities) {
    if (cities.isEmpty) return;
    found.putIfAbsent((str(p['slug']), lang.toLowerCase()), () => (p, <String>{})).$2.addAll(cities);
  }

  for (final (records, isSelected) in [(selected, true), (everywhere, false)]) {
    for (final p in records) {
      if (p['status'] == false || str(p['slug']).isEmpty) continue;
      final langIds = list(p['language']), cityIds = list(p['location']);
      if (isSelected && langIds.isEmpty && cityIds.isEmpty) {
        add(p, language, [city]);
        continue;
      }
      final cities = cityIds.map((id) => cityNames[id]).nonNulls.toList();
      for (final lang in langIds.map((id) => langNames[id]).nonNulls) {
        add(p, lang, cities);
      }
    }
  }

  final here = <PoojaHit>[], elsewhere = <PoojaHit>[], related = <PoojaHit>[];
  final typed = _words(query).toSet();
  bool isTyped(String place) => _words(place).every(typed.contains);
  for (final MapEntry(key: (_, lang), value: (pooja, cities)) in found.entries) {
    final langName = langNames.values.firstWhere((l) => same(l, lang), orElse: () => lang);
    final target = cities.where(isTyped).firstOrNull ??
        cities.where((c) => same(c, city)).firstOrNull ??
        cities.first;
    final byName = nameMatches(query, str(pooja['name']), places);
    final alias = byName
        ? null
        : list(pooja['aliases']).map(str).where((a) => nameMatches(query, a, places)).firstOrNull;
    final hit = PoojaHit(pooja, language: langName, city: target, matchedAlias: alias);
    final matches = byName || alias != null;
    if (same(lang, language) && same(target, city)) {
      (matches ? here : related).add(hit);
    } else if (matches) {
      elsewhere.add(hit);
    }
  }

  // A language or city the visitor typed first, then their own city.
  int rank(PoojaHit h) =>
      (isTyped(h.language) || isTyped(h.city) ? 0 : 4) + (same(h.city, city) ? 0 : 2) + (same(h.language, language) ? 0 : 1);
  final order = {for (final (i, h) in elsewhere.indexed) h: i};
  elsewhere.sort((a, b) => rank(a) != rank(b) ? rank(a) - rank(b) : order[a]! - order[b]!);
  return PoojaSearchResults(here: here, elsewhere: elsewhere, related: related);
}
