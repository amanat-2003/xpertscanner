import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_colors.dart';
import '../utils/pdf_generator.dart';

/// 4-stop slider for selecting [PdfQuality]. Min = highest compression,
/// Max = original-quality bytes. Renders the label header
/// "Save PDF quality as" and tick labels under the track.
class PdfQualitySlider extends StatelessWidget {
  final PdfQuality value;
  final ValueChanged<PdfQuality> onChanged;

  const PdfQualitySlider({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? AppColors.accentBlue : AppColors.primary;
    final hint = isDark ? AppColors.darkTextHint : AppColors.textHint;

    final all = PdfQuality.values;
    final activeIndex = all.indexOf(value);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Save PDF quality as',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.textSecondary,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                value == PdfQuality.max
                    ? '${value.label} (Original)'
                    : value.label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: accent,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 4,
            activeTrackColor: accent,
            inactiveTrackColor: accent.withValues(alpha: 0.2),
            thumbColor: accent,
            overlayColor: accent.withValues(alpha: 0.15),
          ),
          child: Slider(
            value: activeIndex.toDouble(),
            min: 0,
            max: (all.length - 1).toDouble(),
            divisions: all.length - 1,
            onChanged: (v) {
              HapticFeedback.selectionClick();
              onChanged(all[v.round()]);
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: all
                .map(
                  (q) => Text(
                    q.label,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: q == value
                          ? FontWeight.w700
                          : FontWeight.w400,
                      color: q == value ? accent : hint,
                    ),
                  ),
                )
                .toList(),
          ),
        ),
      ],
    );
  }
}
