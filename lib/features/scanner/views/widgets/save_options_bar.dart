import 'package:lucide_icons/lucide_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/pdf_generator.dart';
import '../../../../core/widgets/bouncy_tap_button.dart';
import '../../../../core/widgets/pdf_quality_slider.dart';

/// Bottom bar — quality slider on top, single primary Save button.
class SaveOptionsBar extends StatefulWidget {
  final bool isLoading;
  final void Function(PdfQuality quality) onSave;

  const SaveOptionsBar({
    super.key,
    required this.isLoading,
    required this.onSave,
  });

  @override
  State<SaveOptionsBar> createState() => _SaveOptionsBarState();
}

class _SaveOptionsBarState extends State<SaveOptionsBar> {
  PdfQuality _quality = PdfQuality.high;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : AppColors.surface,
          border: Border(
            top: BorderSide(
              color: isDark ? AppColors.darkDivider : AppColors.divider,
            ),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PdfQualitySlider(
              value: _quality,
              onChanged: (q) => setState(() => _quality = q),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: BouncyTapButton(
                variant: ButtonVariant.primary,
                onPressed: widget.isLoading
                    ? null
                    : () {
                        HapticFeedback.mediumImpact();
                        widget.onSave(_quality);
                      },
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: const [
                    Icon(LucideIcons.save, size: 18),
                    SizedBox(width: 8),
                    Text('Save PDF'),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
