import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../notifications/notification_inbox.dart';
import '../../notifications/push_notifications.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text.dart';

/// Header bell: unread badge, opens the last 10 notifications received on
/// this phone ([NotificationInbox]).
class NotificationBell extends StatelessWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<InboxNotification>>(
      valueListenable: NotificationInbox.instance,
      builder: (context, items, _) {
        final unread = items.where((n) => !n.read).length;
        return IconButton(
          tooltip: unread == 0 ? 'Notifications' : 'Notifications, $unread unread',
          onPressed: () => showNotificationsSheet(context),
          icon: Badge(
            isLabelVisible: unread > 0,
            backgroundColor: AppColors.primary,
            label: Text(unread > 9 ? '9+' : '$unread', style: AppText.body(size: 10, weight: FontWeight.w700, color: Colors.white)),
            child: const Icon(LucideIcons.bell, size: 22, color: AppColors.foreground),
          ),
        );
      },
    );
  }
}

Future<void> showNotificationsSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppColors.background,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => const _NotificationsSheet(),
  );
}

class _NotificationsSheet extends StatelessWidget {
  const _NotificationsSheet();

  void _open(BuildContext context, InboxNotification n) {
    NotificationInbox.instance.markRead(n.id);
    final route = n.route;
    if (route == null) return;
    Navigator.of(context).pop();
    PushNotifications.instance.openRoute(route);
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * .75;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: ValueListenableBuilder<List<InboxNotification>>(
        valueListenable: NotificationInbox.instance,
        builder: (context, items, _) {
          final unread = items.where((n) => !n.read).length;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 10),
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 8, 8),
                child: Row(
                  children: [
                    Expanded(child: Text('Notifications', style: AppText.heading(size: 20))),
                    if (unread > 0)
                      TextButton(
                        onPressed: NotificationInbox.instance.markAllRead,
                        child: Text('Mark all read', style: AppText.body(size: 13, weight: FontWeight.w600, color: AppColors.primary)),
                      ),
                    if (items.isNotEmpty)
                      TextButton(
                        onPressed: NotificationInbox.instance.clear,
                        child: Text('Clear', style: AppText.body(size: 13, weight: FontWeight.w600, color: AppColors.mutedForeground)),
                      ),
                  ],
                ),
              ),
              const Divider(height: 1, color: AppColors.border),
              if (items.isEmpty)
                const _Empty()
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.only(bottom: 16),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const Divider(height: 1, indent: 20, endIndent: 20, color: AppColors.border),
                    itemBuilder: (context, i) => _Tile(n: items[i], onTap: () => _open(context, items[i])),
                  ),
                ),
              Padding(
                // Clear of the system navigation bar (gesture or 3-button).
                padding: EdgeInsets.fromLTRB(20, 4, 20, 16 + MediaQuery.viewPaddingOf(context).bottom),
                child: Text(
                  'Your last ${NotificationInbox.maxItems} notifications, saved on this phone only.',
                  textAlign: TextAlign.center,
                  style: AppText.body(size: 11, color: AppColors.mutedForeground),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.n, required this.onTap});

  final InboxNotification n;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: n.read ? Colors.transparent : AppColors.primary.withValues(alpha: .04),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 12, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: .08), shape: BoxShape.circle),
                child: const Icon(LucideIcons.bellRing, size: 17, color: AppColors.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            n.title.isEmpty ? 'BookMyPooja' : n.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.body(size: 14, weight: n.read ? FontWeight.w600 : FontWeight.w700),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(_when(n.receivedAt), style: AppText.body(size: 11, color: AppColors.mutedForeground)),
                      ],
                    ),
                    if (n.body.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        n.body,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.body(size: 13, color: AppColors.mutedForeground, height: 1.35),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 6),
              SizedBox(
                width: 18,
                child: Column(
                  children: [
                    if (!n.read)
                      Container(
                        width: 8,
                        height: 8,
                        margin: const EdgeInsets.only(top: 6, bottom: 8),
                        decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                      )
                    else
                      const SizedBox(height: 22),
                    if (n.route != null) const Icon(LucideIcons.chevronRight, size: 16, color: AppColors.mutedForeground),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _when(DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return 'Just now';
    if (d.inMinutes < 60) return '${d.inMinutes}m ago';
    if (d.inHours < 24) return '${d.inHours}h ago';
    if (d.inDays == 1) return 'Yesterday';
    if (d.inDays < 7) return '${d.inDays}d ago';
    return DateFormat('d MMM').format(t);
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 24),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(color: AppColors.muted, shape: BoxShape.circle),
            child: const Icon(LucideIcons.bellOff, size: 24, color: AppColors.mutedForeground),
          ),
          const SizedBox(height: 12),
          Text('No notifications yet', style: AppText.body(size: 15, weight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(
            'Booking updates will show up here.',
            textAlign: TextAlign.center,
            style: AppText.body(size: 13, color: AppColors.mutedForeground),
          ),
        ],
      ),
    );
  }
}
