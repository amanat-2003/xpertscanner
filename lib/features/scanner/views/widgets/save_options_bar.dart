import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/pdf_generator.dart';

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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.divider)),
      ),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: isLoading ? null : () => onSave(PdfQuality.compressed),
              child: const Text('Compressed PDF', textAlign: TextAlign.center),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: ElevatedButton(
              onPressed: isLoading ? null : () => onSave(PdfQuality.original),
              child: const Text('Original PDF', textAlign: TextAlign.center),
            ),
          ),
        ],
      ),
    );
  }
}
