import '../../edit_scan/utils/pdf_quality.dart';
import '../../../core/utils/timestamp_utils.dart';

class PdfNaming {
  PdfNaming._();

  /// `scan_20260428_153022_compressed.pdf`
  static String generate(PdfQuality quality, {DateTime? when}) {
    final ts = TimestampUtils.fileSafe(when);
    final suffix = quality == PdfQuality.original ? 'original' : 'compressed';
    return 'scan_${ts}_$suffix.pdf';
  }
}
