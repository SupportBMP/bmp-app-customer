import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../api/bmp_api.dart';
import '../utils/json.dart';

/// One Purnima / Amavasya marker on a calendar day.
@immutable
class Occasion {
  const Occasion(this.key, this.label, this.short);
  final String key; // 'purnima' | 'amavasya'
  final String
  label; // full: "Pausha Purnima", "Shravana Purnima Vrat", "Darsha Amavasya"
  final String
  short; // chip text: "Purnima", "Purnima Vrat", "Amavasya", "Darsha Amavasya"

  Color get dot => key == 'purnima'
      ? const Color(0xFFFBBF24)
      : const Color(0xFF64748B); // amber-400 / slate-500
  Color get chipBg =>
      key == 'purnima' ? const Color(0xFFFFFBEB) : const Color(0xFFF8FAFC);
  Color get chipFg =>
      key == 'purnima' ? const Color(0xFF92400E) : const Color(0xFF334155);
  Color get chipBorder =>
      key == 'purnima' ? const Color(0xFFFDE68A) : const Color(0xFFE2E8F0);
}

/// Verified Purnima / Amavasya dates from BMP_BE, keyed by "yyyy-MM-dd".
/// Loaded once per app session and shared; a failed load yields no markers
/// and is retried next time.
class Occasions {
  Occasions._();

  static const _rangeDays = 550; // ~18 months (BMP_BE allows up to 560)
  static Future<Map<String, List<Occasion>>>? _cache;
  static final _fmt = DateFormat('yyyy-MM-dd');

  static String keyOf(DateTime day) => _fmt.format(day);

  static Future<Map<String, List<Occasion>>> load() {
    return _cache ??= _fetch().catchError((Object _) {
      _cache = null;
      return <String, List<Occasion>>{};
    });
  }

  static Future<Map<String, List<Occasion>>> _fetch() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final res = await BmpApi.calendarOccasions(
      _fmt.format(today),
      _fmt.format(today.add(const Duration(days: _rangeDays))),
    );
    final root = obj(res.data);
    if (intOf(root['statusCode']) != 200) {
      throw StateError('calendar unavailable');
    }
    return build(objList(root['body']));
  }

  /// Same labelling as the website's buildOccasionsByDate.
  static Map<String, List<Occasion>> build(List<Json> events) {
    final out = <String, List<Occasion>>{};
    void add(String? date, String key, String label, String short) {
      if (date == null || date.isEmpty) return;
      final l = out.putIfAbsent(date, () => []);
      if (!l.any((o) => o.label == label)) l.add(Occasion(key, label, short));
    }

    for (final e in events) {
      final dates = obj(e['dates']);
      final main = strOrNull(dates['main']);
      final vrat = strOrNull(dates['vrat']);
      final darsha = strOrNull(dates['darsha']);
      final key = str(e['key']);
      final name = str(e['name']);
      final base = key == 'purnima' ? 'Purnima' : 'Amavasya';
      add(main, key, name, base);
      if (vrat != null && vrat != main) {
        add(vrat, key, '$name Vrat', 'Purnima Vrat');
      }
      if (darsha != null && darsha != main) {
        add(darsha, key, 'Darsha Amavasya', 'Darsha Amavasya');
      }
    }
    return out;
  }
}
