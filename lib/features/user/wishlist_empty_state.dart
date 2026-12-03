import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/brand_icons.dart';
import '../../core/widgets/ui.dart';

/// The Wishlist page with nothing to show: an empty wishlist invites the
/// user to explore pujas; a failed load offers Retry instead.
class WishlistEmptyState extends StatelessWidget {
  const WishlistEmptyState({super.key, required this.failed, required this.onExplore, required this.onRetry, required this.onChat});
  final bool failed;
  final VoidCallback onExplore;
  final VoidCallback onRetry;
  final VoidCallback onChat;

  static const _gold = Color(0xFFE6B422);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 36, bottom: 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Column(children: [
            SizedBox(
              width: 150,
              height: 150,
              child: Stack(alignment: Alignment.center, children: [
                Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(colors: [_gold.o(.28), AppColors.primary.o(.06), Colors.transparent], stops: const [0, .62, 1]),
                  ),
                ),
                Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: _gold.o(.55), width: 2),
                    boxShadow: [BoxShadow(color: AppColors.primary.o(.07), blurRadius: 24, spreadRadius: 2)],
                  ),
                  child: Icon(
                    failed ? Icons.cloud_off_rounded : Icons.favorite_border_rounded,
                    size: 44,
                    color: failed ? AppColors.mutedForeground : AppColors.primary,
                  ),
                ),
                if (!failed) ...[
                  const Positioned(top: 18, right: 22, child: Icon(LucideIcons.sparkles, size: 20, color: _gold)),
                  Positioned(bottom: 22, left: 20, child: Icon(LucideIcons.sparkle, size: 14, color: _gold.o(.8))),
                ],
              ]),
            ),
            const SizedBox(height: 20),
            Text(
              failed ? "Couldn't load your wishlist" : 'Your wishlist is empty',
              textAlign: TextAlign.center,
              style: AppText.heading(size: 22, color: AppColors.foreground),
            ),
            const SizedBox(height: 8),
            Text(
              failed
                  ? 'Please check your internet connection and try again.'
                  : 'Tap the heart on any puja to save it here, and book it whenever you are ready.',
              textAlign: TextAlign.center,
              style: AppText.body(size: 14, color: AppColors.mutedForeground, height: 1.5),
            ),
            const SizedBox(height: 24),
            AppButton(
              onPressed: failed ? onRetry : onExplore,
              label: failed ? 'Retry' : 'Explore Pujas',
              icon: failed ? LucideIcons.refreshCw : null,
              trailingIcon: failed ? null : LucideIcons.arrowRight,
              size: BtnSize.lg,
              expand: true,
              textStyle: AppText.body(size: 15, weight: FontWeight.w600),
            ),
            if (!failed) ...[
              const SizedBox(height: 14),
              GestureDetector(
                onTap: onChat,
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const WhatsAppIcon(size: 16, color: AppColors.whatsapp),
                    const SizedBox(width: 8),
                    Text.rich(
                      TextSpan(children: [
                        const TextSpan(text: 'Need help choosing? '),
                        TextSpan(text: 'Chat with us', style: AppText.body(size: 14, weight: FontWeight.w600, color: AppColors.primary)),
                      ]),
                      style: AppText.body(size: 14, color: AppColors.mutedForeground),
                    ),
                  ]),
                ),
              ),
            ],
          ]),
        ),
      ),
    );
  }
}
