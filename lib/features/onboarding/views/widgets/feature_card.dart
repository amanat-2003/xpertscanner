import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../models/feature_item_model.dart';

/// A card that displays a single feature with free/premium badge.
class FeatureCard extends StatelessWidget {
  final FeatureItemModel feature;

  const FeatureCard({super.key, required this.feature});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        children: [
          // ── Feature icon placeholder ──
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: feature.isFree
                  ? AppColors.freeBadge.withValues(alpha: 0.1)
                  : AppColors.premiumBadge.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              _iconForKey(feature.key),
              color: feature.isFree
                  ? AppColors.freeBadge
                  : AppColors.premiumBadge,
              size: 24,
            ),
          ),
          const SizedBox(width: 14),

          // ── Text ──
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  feature.label,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  feature.description,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),

          // ── Badge ──
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: feature.isFree
                  ? AppColors.freeBadge.withValues(alpha: 0.15)
                  : AppColors.premiumBadge.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              feature.isFree ? 'FREE' : 'PRO',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: feature.isFree
                    ? AppColors.freeBadge
                    : AppColors.premiumBadge,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Map feature keys to Material Icons.
  static IconData _iconForKey(String key) {
    return switch (key) {
      'scan' => Icons.document_scanner_outlined,
      'ocr' => Icons.text_fields_rounded,
      'pdf' => Icons.picture_as_pdf_outlined,
      'organize' => Icons.folder_outlined,
      'signature' => Icons.draw_outlined,
      'password' => Icons.lock_outline,
      'watermark' => Icons.branding_watermark_outlined,
      'cloud_sync' => Icons.cloud_sync_outlined,
      'ai_summarize' => Icons.auto_awesome_outlined,
      'ai_translate' => Icons.translate_outlined,
      'ai_ask_doc' => Icons.chat_outlined,
      'ai_rewrite' => Icons.edit_note_outlined,
      'unlimited_scans' => Icons.all_inclusive_rounded,
      _ => Icons.star_outline,
    };
  }
}
