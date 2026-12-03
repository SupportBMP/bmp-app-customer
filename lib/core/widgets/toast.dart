import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';

/// react-hot-toast replacement (`toast`, `toast.success`, `toast.error`),
/// shown at the bottom like the website's `<Toaster position="bottom-right" />`.
class Toast {
  Toast._();

  static final messengerKey = GlobalKey<ScaffoldMessengerState>();

  static void show(String message) => _show(message, null, null);
  static void success(String message) => _show(message, LucideIcons.circleCheck, AppColors.green500);
  static void error(String message) => _show(message, LucideIcons.circleX, AppColors.red500);

  /// A push notification received while the app is open (Android doesn't
  /// draw those itself). Tapping anywhere on the banner calls [onOpen];
  /// swiping it away dismisses it.
  static void notification(String title, String body, {VoidCallback? onOpen}) {
    final m = messengerKey.currentState;
    if (m == null) return;
    m.hideCurrentSnackBar();
    m.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        elevation: 8,
        backgroundColor: Colors.white,
        padding: EdgeInsets.zero,
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 20),
        dismissDirection: DismissDirection.horizontal,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: AppColors.primary.withValues(alpha: .15)),
        ),
        duration: const Duration(seconds: 7),
        content: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onOpen == null
                ? null
                : () {
                    m.hideCurrentSnackBar(reason: SnackBarClosedReason.action);
                    onOpen();
                  },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: .08),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(LucideIcons.bellRing, size: 19, color: AppColors.primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (title.isNotEmpty)
                          Text(title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.body(size: 14, weight: FontWeight.w700, color: AppColors.foreground)),
                        if (body.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(body,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.body(size: 13, color: AppColors.mutedForeground, height: 1.3)),
                        ],
                        if (onOpen != null) ...[
                          const SizedBox(height: 4),
                          Text('Tap to view',
                              style: AppText.body(size: 12, weight: FontWeight.w600, color: AppColors.primary)),
                        ],
                      ],
                    ),
                  ),
                  if (onOpen != null)
                    const Icon(LucideIcons.chevronRight, size: 18, color: AppColors.mutedForeground),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static void _show(String message, IconData? icon, Color? iconColor) {
    final m = messengerKey.currentState;
    if (m == null) return;
    m.hideCurrentSnackBar();
    m.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        elevation: 6,
        backgroundColor: Colors.white,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        duration: const Duration(seconds: 3),
        content: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, size: 20, color: iconColor),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Text(message, style: AppText.sans(size: 14, color: const Color(0xFF363636))),
            ),
          ],
        ),
      ),
    );
  }
}
