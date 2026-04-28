import 'package:flutter/material.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../utils/pdf_quality.dart';

class PdfQualitySelector extends StatelessWidget {
  const PdfQualitySelector({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final PdfQuality value;
  final ValueChanged<PdfQuality> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(AppStrings.pdfQuality, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: AppSpacing.sm),
        SegmentedButton<PdfQuality>(
          segments: const [
            ButtonSegment(
              value: PdfQuality.original,
              label: Text(AppStrings.original),
              icon: Icon(Icons.high_quality_outlined),
            ),
            ButtonSegment(
              value: PdfQuality.compressed,
              label: Text(AppStrings.compressed),
              icon: Icon(Icons.compress),
            ),
          ],
          selected: {value},
          onSelectionChanged: (s) => onChanged(s.first),
        ),
      ],
    );
  }
}
