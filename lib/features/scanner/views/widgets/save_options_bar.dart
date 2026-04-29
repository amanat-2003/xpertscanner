import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/pdf_generator.dart';
import '../../../../core/widgets/bouncy_tap.dart';

/// Bottom bar with "Save as Original PDF" and "Save as Compressed PDF" buttons.
class SaveOptionsBar extends StatelessWidget {
  final bool isLoading;
  final void Function(PdfQuality quality) onSave;

  const SaveOptionsBar({
    super.key,
    required this.isLoading,
    required this.onSave,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.surface,
        border: Border(
          top: BorderSide(
            color: isDark ? AppColors.darkDivider : AppColors.divider,
          ),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: BouncyTap(
              onTap: isLoading
                  ? null
                  : () {
                      HapticFeedback.mediumImpact();
                      onSave(PdfQuality.compressed);
                    },
              child: OutlinedButton(
                onPressed: null,
                child: const Text('Compressed PDF', textAlign: TextAlign.center),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: BouncyTap(
              onTap: isLoading
                  ? null
                  : () {
                      HapticFeedback.mediumImpact();
                      onSave(PdfQuality.original);
                    },
              child: ElevatedButton(
                onPressed: null,
                child: const Text('Original PDF', textAlign: TextAlign.center),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
