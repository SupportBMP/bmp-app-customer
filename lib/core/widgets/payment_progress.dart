import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/app_colors.dart';
import '../theme/app_text.dart';
import '../utils/payment_flow.dart';

/// Covers [child] with a blocking progress card while a payment is running
/// (`stage != null`), and stops back / swipe-to-dismiss from abandoning it.
class PaymentProgressOverlay extends StatelessWidget {
  const PaymentProgressOverlay({super.key, required this.stage, required this.child});

  final PaymentStage? stage;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final s = stage;
    return PopScope(
      canPop: s == null,
      child: Stack(children: [
        child,
        if (s != null)
          Positioned.fill(
            // Eats taps and drags, so the sheet under it can't be swiped
            // away mid-payment (its drag handler is an ancestor and would
            // still see the gesture through an AbsorbPointer).
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {},
              onVerticalDragUpdate: (_) {},
              onHorizontalDragUpdate: (_) {},
              child: ColoredBox(
                color: Colors.black.withValues(alpha: .45),
                child: Center(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 32),
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const SizedBox(
                        width: 36,
                        height: 36,
                        child: CircularProgressIndicator(strokeWidth: 3, color: AppColors.primary),
                      ),
                      const SizedBox(height: 16),
                      Text(s.title,
                          textAlign: TextAlign.center,
                          style: AppText.poppins(size: 15, weight: FontWeight.w600)),
                      const SizedBox(height: 4),
                      Text(s.subtitle,
                          textAlign: TextAlign.center,
                          style: AppText.poppins(size: 12, color: AppColors.gray500)),
                    ]),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

/// A payment message shown inside a sheet, where a toast would be hidden
/// behind it. [info] styles "we're confirming your payment" as non-error.
class PaymentNotice extends StatelessWidget {
  const PaymentNotice({super.key, required this.message, this.info = false, this.onClose});

  final String message;
  final bool info;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final color = info ? const Color(0xFFB45309) : AppColors.red500;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: .3)),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(info ? LucideIcons.clock : LucideIcons.circleAlert, size: 16, color: color),
        const SizedBox(width: 8),
        Expanded(child: Text(message, style: AppText.poppins(size: 12, color: color, height: 1.35))),
        if (onClose != null)
          GestureDetector(
            onTap: onClose,
            child: Padding(
              padding: const EdgeInsets.only(left: 6),
              child: Icon(LucideIcons.x, size: 14, color: color),
            ),
          ),
      ]),
    );
  }
}
