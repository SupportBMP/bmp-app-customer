import 'dart:convert';
import 'dart:io';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// One push notification as kept in the bell's list.
@immutable
class InboxNotification {
  const InboxNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.receivedAt,
    this.route,
    this.read = false,
  });

  final String id;
  final String title;
  final String body;

  /// In-app path (or URL) the notification opens; null when it has none.
  final String? route;
  final DateTime receivedAt;
  final bool read;

  InboxNotification copyWith({bool? read}) => InboxNotification(
        id: id,
        title: title,
        body: body,
        route: route,
        receivedAt: receivedAt,
        read: read ?? this.read,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'body': body,
        'route': route,
        'receivedAt': receivedAt.millisecondsSinceEpoch,
        'read': read,
      };

  static InboxNotification? fromJson(dynamic j) {
    if (j is! Map) return null;
    final id = j['id'];
    final at = j['receivedAt'];
    if (id is! String || at is! int) return null;
    return InboxNotification(
      id: id,
      title: (j['title'] as String?) ?? '',
      body: (j['body'] as String?) ?? '',
      route: j['route'] as String?,
      receivedAt: DateTime.fromMillisecondsSinceEpoch(at),
      read: j['read'] == true,
    );
  }

  /// Null for messages with nothing to show (silent data messages).
  static InboxNotification? fromMessage(RemoteMessage m, {bool read = false}) {
    final n = m.notification;
    final title = n?.title ?? (m.data['title'] as String?) ?? '';
    final body = n?.body ?? (m.data['body'] as String?) ?? '';
    if (title.isEmpty && body.isEmpty) return null;
    return InboxNotification(
      id: m.messageId ?? '${m.sentTime?.millisecondsSinceEpoch ?? DateTime.now().millisecondsSinceEpoch}:$title',
      title: title,
      body: body,
      route: routeOf(m.data),
      receivedAt: m.sentTime ?? DateTime.now(),
      read: read,
    );
  }

  /// BMP sends the target as `data.route` (bmp_scripts fcm_push); `link` and
  /// `url` are accepted too for manual / console sends.
  static String? routeOf(Map<String, dynamic> data) {
    for (final key in const ['route', 'link', 'url']) {
      final v = data[key];
      if (v is String && v.trim().isNotEmpty) return v.trim();
    }
    return null;
  }
}

/// The bell's list: the last [maxItems] notifications, kept on this phone
/// only, in the app's *cache* directory, so "Clear cache" / "Clear storage",
/// reinstalling, or logging out empties it. Nothing goes to the server.
///
/// Messages that arrive while the app is in the background or killed are
/// written by the FCM background isolate ([recordInBackground]); the main
/// isolate re-reads the file when the app comes back ([reload]).
class NotificationInbox extends ValueNotifier<List<InboxNotification>> {
  NotificationInbox._() : super(const []);

  static final NotificationInbox instance = NotificationInbox._();

  static const maxItems = 10;
  static const _fileName = 'bmp_notifications.json';

  int get unreadCount => value.where((n) => !n.read).length;

  static Future<File> _file() async {
    final dir = await getApplicationCacheDirectory();
    return File('${dir.path}/$_fileName');
  }

  static Future<List<InboxNotification>> _read() async {
    try {
      final f = await _file();
      if (!await f.exists()) return const [];
      final list = jsonDecode(await f.readAsString());
      if (list is! List) return const [];
      return list.map(InboxNotification.fromJson).whereType<InboxNotification>().toList();
    } catch (e) {
      debugPrint('[inbox] read failed: $e');
      return const [];
    }
  }

  static Future<void> _write(List<InboxNotification> items) async {
    try {
      final f = await _file();
      await f.parent.create(recursive: true);
      await f.writeAsString(jsonEncode(items.map((n) => n.toJson()).toList()), flush: true);
    } catch (e) {
      debugPrint('[inbox] write failed: $e');
    }
  }

  /// Newest first, deduplicated by id, capped at [maxItems].
  static List<InboxNotification> _merge(List<InboxNotification> items, InboxNotification n) {
    final existing = items.where((i) => i.id == n.id).firstOrNull;
    final rest = items.where((i) => i.id != n.id);
    final merged = existing == null ? n : existing.copyWith(read: existing.read || n.read);
    final out = [merged, ...rest]..sort((a, b) => b.receivedAt.compareTo(a.receivedAt));
    return out.take(maxItems).toList();
  }

  /// From the FCM background isolate, which has no access to [instance]'s
  /// memory: read, merge, write.
  static Future<void> recordInBackground(RemoteMessage m) async {
    final n = InboxNotification.fromMessage(m);
    if (n == null) return;
    await _write(_merge(await _read(), n));
  }

  Future<void> reload() async {
    value = await _read();
  }

  Future<void> add(InboxNotification n) async {
    // Merge with the file too, in case the background isolate wrote to it.
    final items = _merge(await _read(), n);
    value = items;
    await _write(items);
  }

  Future<void> markRead(String id) async {
    if (!value.any((n) => n.id == id && !n.read)) return;
    value = [for (final n in value) n.id == id ? n.copyWith(read: true) : n];
    await _write(value);
  }

  Future<void> markAllRead() async {
    if (unreadCount == 0) return;
    value = [for (final n in value) n.copyWith(read: true)];
    await _write(value);
  }

  Future<void> clear() async {
    value = const [];
    try {
      final f = await _file();
      if (await f.exists()) await f.delete();
    } catch (e) {
      debugPrint('[inbox] clear failed: $e');
    }
  }
}
