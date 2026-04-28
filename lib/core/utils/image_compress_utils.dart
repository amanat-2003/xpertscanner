import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_image_compress/flutter_image_compress.dart';

/// Pure helpers used inside the PDF isolate.
///
/// Sequential design: caller passes one path at a time, awaits the result,
/// then disposes the buffer before requesting the next. This is critical for
/// 20+ page jobs on memory-constrained devices.
class ImageCompressUtils {
  ImageCompressUtils._();

  /// Reads bytes as-is. Use for `PdfQuality.original`.
  static Future<Uint8List> readOriginal(String path) async {
    return File(path).readAsBytes();
  }

  /// Re-encodes JPEG at lower quality with a max dimension cap.
  ///
  /// Default values target ~A4 at 200 DPI which is sufficient for OCR and
  /// keeps file size well below 1 MB per page.
  static Future<Uint8List> compressForPdf(
    String path, {
    int quality = 70,
    int maxWidth = 1700,
    int maxHeight = 2200,
  }) async {
    final result = await FlutterImageCompress.compressWithFile(
      path,
      quality: quality,
      minWidth: maxWidth,
      minHeight: maxHeight,
      format: CompressFormat.jpeg,
      autoCorrectionAngle: true,
    );
    if (result == null) {
      // Fallback to original bytes — we never want PDF generation to fail
      // silently because a single page could not be downsampled.
      return File(path).readAsBytes();
    }
    return Uint8List.fromList(result);
  }
}
