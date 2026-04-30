import 'dart:io';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import '../constants/app_constants.dart';

/// Generates compact JPEG thumbnails for a scan.
///
/// Saves up to [AppConstants.thumbnailMaxCount] thumbnails as
/// `<scanDir>/thumbnails/thumb_00N.jpg`. The set is fully regenerated on
/// every save (caller deletes the directory first via [_clean]).
///
/// Runs on the main isolate using `flutter_image_compress` which requires
/// platform channels — invoked AFTER the PDF isolate completes so the heavy
/// work (PDF) stays cancellable while thumbnails are tiny and fast.
class ThumbnailGenerator {
  ThumbnailGenerator._();

  /// Generate thumbnails for the first [AppConstants.thumbnailMaxCount]
  /// images of [imagePaths] inside `<scanDir>/thumbnails/`.
  static Future<void> generate({
    required String scanDir,
    required List<String> imagePaths,
  }) async {
    final thumbDir = Directory('$scanDir/${AppConstants.thumbnailsSubDir}');
    await _clean(thumbDir);
    await thumbDir.create(recursive: true);

    final count = imagePaths.length < AppConstants.thumbnailMaxCount
        ? imagePaths.length
        : AppConstants.thumbnailMaxCount;

    for (int i = 0; i < count; i++) {
      final src = imagePaths[i];
      if (!File(src).existsSync()) continue;
      final out = '${thumbDir.path}/thumb_${i.toString().padLeft(3, '0')}.jpg';
      await FlutterImageCompress.compressAndGetFile(
        src,
        out,
        quality: 70,
        minWidth: 512,
        minHeight: 512,
        format: CompressFormat.jpeg,
      );
    }
  }

  static Future<void> _clean(Directory dir) async {
    if (dir.existsSync()) await dir.delete(recursive: true);
  }
}
