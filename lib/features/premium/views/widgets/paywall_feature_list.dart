import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/theme/app_colors.dart';

/// Bullet list of Pro benefits shown on the paywall.
///
/// All features are currently available to everyone. Update this list when
/// features start being gated behind [PremiumProvider.requirePro].
class PaywallFeatureList extends StatelessWidget {
  const PaywallFeatureList({super.key});

  static const _features = [
    'Unlimited PDF exports',
    'Multi-page scans',
    'Cloud backup & sync',
    'Priority customer support',
    'Early access to new features',
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? AppColors.accentBlue : AppColors.primary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: _features
          .map((f) => _FeatureRow(text: f, accent: accent, isDark: isDark))
          .toList(),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  final String text;
  final Color accent;
  final bool isDark;

  const _FeatureRow({
    required this.text,
    required this.accent,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(LucideIcons.checkCircle2, size: 18, color: accent),
          const SizedBox(width: 10),
          Text(
            text,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
