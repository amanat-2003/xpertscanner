import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../data/feature_model.dart';

/// Visual card for a single feature row. Style derives from `is_free` and
/// `is_yet_to_be_implemented` so the onboarding screen never branches on copy.
class FeatureCard extends StatelessWidget {
  const FeatureCard({super.key, required this.feature});

  final FeatureItem feature;

  Color _accent() {
    if (feature.isYetToBeImplemented) return AppColors.comingSoon;
    return feature.isFree ? AppColors.free : AppColors.paid;
  }

  String _badgeLabel() {
    if (feature.isYetToBeImplemented) return 'Coming soon';
    return feature.isFree ? 'Free' : 'Pro';
  }

  IconData _iconFor(String key) {
    switch (key) {
      case 'scan':
        return Icons.document_scanner_outlined;
      case 'ocr':
        return Icons.text_fields;
      case 'pdf':
        return Icons.picture_as_pdf_outlined;
      case 'organize':
        return Icons.folder_outlined;
      case 'signature':
        return Icons.draw_outlined;
      case 'password':
        return Icons.lock_outline;
      case 'watermark':
        return Icons.branding_watermark_outlined;
      case 'cloud_sync':
        return Icons.cloud_outlined;
      case 'ai_summarize':
        return Icons.auto_awesome_outlined;
      case 'ai_translate':
        return Icons.translate_outlined;
      case 'ai_ask_doc':
        return Icons.chat_outlined;
      case 'ai_rewrite':
        return Icons.edit_note_outlined;
      case 'unlimited_scans':
        return Icons.all_inclusive_outlined;
      default:
        return Icons.star_outline;
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = _accent();
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
        border: Border.all(
          color: colors.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            ),
            child: Icon(_iconFor(feature.key), color: accent),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(feature.label,
                    style: Theme.of(context).textTheme.titleMedium),
                if (feature.description != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    feature.description!,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          _Badge(label: _badgeLabel(), color: accent),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label, required this.color});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
    );
  }
}
