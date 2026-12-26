import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/ui.dart';
import 'rating_models.dart';

const _starOn = Color(0xFFF5A623);
const _starOff = AppColors.gray300;

/// Five 48dp stars with the chosen star's label under them. Nothing is
/// selected until the customer taps.
class StarPicker extends StatelessWidget {
  const StarPicker({super.key, required this.value, required this.onChanged, this.semanticsPrefix = 'Rating'});
  final int? value;
  final ValueChanged<int>? onChanged;
  final String semanticsPrefix;

  @override
  Widget build(BuildContext context) {
    final v = value ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            for (var i = 1; i <= 5; i++)
              Semantics(
                button: true,
                selected: i == v,
                label: '$semanticsPrefix: $i of 5, ${starLabels[i]}',
                child: InkResponse(
                  onTap: onChanged == null ? null : () => onChanged!(i),
                  radius: 28,
                  child: SizedBox(
                    width: 52,
                    height: 52,
                    child: Icon(i <= v ? Icons.star_rounded : Icons.star_outline_rounded, size: 40, color: i <= v ? _starOn : _starOff),
                  ),
                ),
              ),
          ],
        ),
        SizedBox(
          height: 20,
          child: Padding(
            padding: const EdgeInsets.only(left: 6),
            child: Text(
              v == 0 ? 'Tap a star to rate' : starLabels[v]!,
              style: AppText.poppins(
                size: 13,
                weight: v == 0 ? FontWeight.w400 : FontWeight.w600,
                color: v == 0 ? AppColors.gray400 : (v <= lowRatingThreshold ? AppColors.red600 : AppColors.gray800),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Read-only stars.
class StarsDisplay extends StatelessWidget {
  const StarsDisplay({super.key, required this.rating, this.size = 16});
  final int rating;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '$rating of 5 stars',
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          Icon(i <= rating ? Icons.star_rounded : Icons.star_outline_rounded, size: size, color: i <= rating ? _starOn : _starOff),
      ],
    ),
  );
}

class RatingTagChip extends StatelessWidget {
  const RatingTagChip({super.key, required this.label, required this.selected, this.onTap});
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: Material(
      color: selected ? AppColors.orange50 : Colors.white,
      shape: StadiumBorder(side: BorderSide(color: selected ? AppColors.bluntRed : AppColors.gray200)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (selected) ...[const Icon(Icons.check_rounded, size: 16, color: AppColors.bluntRed), const SizedBox(width: 4)],
                Text(
                  label,
                  style: AppText.poppins(
                    size: 13,
                    weight: selected ? FontWeight.w600 : FontWeight.w400,
                    color: selected ? AppColors.bluntRed : AppColors.gray700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class RatingButton extends StatelessWidget {
  const RatingButton({super.key, required this.label, this.onTap, this.loading = false, this.outlined = false, this.icon});
  final String label;
  final VoidCallback? onTap;
  final bool loading;
  final bool outlined;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null && !loading;
    final bg = outlined ? Colors.white : (enabled || loading ? AppColors.bluntRed : AppColors.gray200);
    final fg = outlined ? AppColors.gray800 : (enabled || loading ? Colors.white : AppColors.gray500);
    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: outlined ? const BorderSide(color: AppColors.gray300) : BorderSide.none,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: enabled ? onTap : null,
        child: SizedBox(
          height: 52,
          child: Center(
            child: loading
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (icon != null) ...[Icon(icon, size: 18, color: fg), const SizedBox(width: 8)],
                      Text(
                        label,
                        style: AppText.poppins(size: 15, weight: FontWeight.w600, color: fg),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// The customer's submitted rating: stars, tags and comment.
class OrderRatingSummary extends StatelessWidget {
  const OrderRatingSummary({super.key, required this.rating, this.panditName, this.compact = false});
  final OrderRating rating;
  final String? panditName;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    Widget line(String label, int stars) => Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          SizedBox(
            width: compact ? 72 : 96,
            child: Text(label, style: AppText.poppins(size: 12, color: AppColors.gray500)),
          ),
          StarsDisplay(rating: stars, size: compact ? 16 : 18),
          const SizedBox(width: 6),
          Text(
            starLabels[stars] ?? '',
            style: AppText.poppins(size: 12, weight: FontWeight.w500, color: AppColors.gray700),
          ),
        ],
      ),
    );
    final date = rating.createdAt;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (rating.panditRating != null) line('Pandit Ji', rating.panditRating!),
        if (rating.poojaRating != null) line('Pooja', rating.poojaRating!),
        if (rating.tags.isNotEmpty) ...[
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final t in rating.tags)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: AppColors.gray100, borderRadius: BorderRadius.circular(999)),
                  child: Text(ratingTagLabels[t] ?? t, style: AppText.poppins(size: 11, color: AppColors.gray700)),
                ),
            ],
          ),
        ],
        if (rating.comment.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            '“${rating.comment}”',
            maxLines: compact ? 2 : null,
            overflow: compact ? TextOverflow.ellipsis : null,
            style: AppText.poppins(size: 12, color: AppColors.gray700, height: 1.5).copyWith(fontStyle: FontStyle.italic),
          ),
        ],
        if (!compact && date != null) ...[
          const SizedBox(height: 6),
          Text('Rated on ${DateFormat('d MMM yyyy').format(date)}', style: AppText.poppins(size: 11, color: AppColors.gray400)),
        ],
      ],
    );
  }
}

/// Completed, unrated order: tappable empty stars + "Rate your pooja".
class RateYourPoojaButton extends StatelessWidget {
  const RateYourPoojaButton({super.key, required this.onTap, this.busy = false});
  final VoidCallback onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Rate your pooja',
    child: InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: busy ? null : onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const StarsDisplay(rating: 0, size: 22),
            const SizedBox(height: 2),
            busy
                ? const AppSpinner(size: 14)
                : Text(
                    'Rate your pooja',
                    style: AppText.poppins(size: 12, weight: FontWeight.w600, color: AppColors.bluntRed),
                  ),
          ],
        ),
      ),
    ),
  );
}
