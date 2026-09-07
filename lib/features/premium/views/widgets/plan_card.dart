import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/bouncy_tap.dart';
import '../../../../core/widgets/glass_container.dart';
import '../../models/subscription_plan.dart';

/// Glass card representing a single subscription plan on the paywall.
///
/// Shows plan title, price, per-day cost, and a radio selection indicator.
/// Badges (trial label or savings %) float above the card's top-right corner.
class PlanCard extends StatelessWidget {
  final SubscriptionPlan plan;
  final bool isSelected;
  final VoidCallback onTap;

  const PlanCard({
    super.key,
    required this.plan,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? AppColors.accentBlue : AppColors.primary;

    return Padding(
      // Badge overflows the card's top edge, so we need extra top padding.
      padding: EdgeInsets.only(
        top: (plan.trialLabel != null || plan.savingsBadge != null) ? 12 : 0,
        bottom: 10,
      ),
      child: BouncyTap(
        onTap: onTap,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // Main glass card.
            GlassContainer(
              borderRadius: BorderRadius.circular(16),
              borderColor: isSelected ? accent : null,
              // Tint the background slightly when selected.
              tintColor: isSelected
                  ? accent.withValues(alpha: isDark ? 0.15 : 0.07)
                  : null,
              blur: 12,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Row(
                children: [
                  // Left: plan info.
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          plan.title,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.textPrimary,
                          ),
                        ),
                        if (plan.description.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            plan.description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark
                                  ? AppColors.darkTextSecondary
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ],
                        const SizedBox(height: 2),
                        Text(
                          plan.priceString,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: isSelected
                                ? accent
                                : (isDark
                                    ? AppColors.darkTextSecondary
                                    : AppColors.textSecondary),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          plan.perDayPrice,
                          style: TextStyle(
                            fontSize: 11,
                            color: isDark
                                ? AppColors.darkTextHint
                                : AppColors.textHint,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Right: radio indicator.
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isSelected
                            ? accent
                            : (isDark
                                ? AppColors.darkDivider
                                : AppColors.divider),
                        width: 2,
                      ),
                      color: isSelected ? accent : Colors.transparent,
                    ),
                    child: isSelected
                        ? const Icon(Icons.check, size: 13, color: Colors.white)
                        : null,
                  ),
                ],
              ),
            ),

            // Floating badge (trial label takes priority over savings badge).
            if (plan.trialLabel != null || plan.savingsBadge != null)
              Positioned(
                top: -10,
                right: 12,
                child: _Badge(
                  label: plan.trialLabel ?? plan.savingsBadge!,
                  // Trial = accent blue; savings = orange premium badge.
                  color: plan.trialLabel != null ? accent : AppColors.premiumBadge,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String label;
  final Color color;

  const _Badge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: Colors.white,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}
