import 'dart:io';
import 'dart:isolate';

import 'package:image/image.dart' as img;

import '../constants/app_constants.dart';
import 'isolate_helper.dart';

/// Payload for the thumbnail-generation isolate.
class _ThumbPayload {
  final SendPort sendPort;
  final List<String> sourceImagePaths;
  final String outputDir;
  final int maxCount;
  final int targetWidth;

  const _ThumbPayload({
    required this.sendPort,
    required this.sourceImagePaths,
    required this.outputDir,
    required this.maxCount,
    required this.targetWidth,
  });
}

/// Generates resized JPG thumbnails for the first N pages of a scan, into
/// `<scanDir>/thumbnail/thumb_NNN.jpg`. Runs in a cancellable isolate using
/// the pure-Dart `image` package (avoids platform-channel dependencies that
/// would prevent isolate execution).
class ThumbnailGenerator {
  ThumbnailGenerator._();

  /// Spawn an isolate that resizes up to [max] pages to [targetWidth]px wide
  /// and writes them as JPGs into `<outputDir>/thumbnail/`.
  ///
  /// Returns the on-disk paths of the generated thumbnails.
  static Future<CancellableIsolate<List<String>>> generate({
    required List<String> sourceImagePaths,
    required String outputDir,
    int max = AppConstants.thumbnailsPerScan,
    int targetWidth = AppConstants.thumbnailWidth,
  }) async {
    final thumbDir = Directory('$outputDir/${AppConstants.thumbnailSubDir}');
    if (!thumbDir.existsSync()) thumbDir.createSync(recursive: true);

    return CancellableIsolate.spawn<List<String>>((SendPort sendPort) {
      _generateInIsolate(
        _ThumbPayload(
          sendPort: sendPort,
          sourceImagePaths: sourceImagePaths,
          outputDir: outputDir,
          maxCount: max,
          targetWidth: targetWidth,
        ),
      );
    });
  }

  /// Wipe the existing thumbnail directory for a scan before regeneration.
  static void clearExisting(String scanDir) {
    final thumbDir = Directory('$scanDir/${AppConstants.thumbnailSubDir}');
    if (thumbDir.existsSync()) thumbDir.deleteSync(recursive: true);
  }

  static void _generateInIsolate(_ThumbPayload p) {
    try {
      final outPaths = <String>[];
      final count =
          p.sourceImagePaths.length < p.maxCount
              ? p.sourceImagePaths.length
              : p.maxCount;

      for (int i = 0; i < count; i++) {
        final src = File(p.sourceImagePaths[i]);
        if (!src.existsSync()) continue;

        final decoded = img.decodeImage(src.readAsBytesSync());
        if (decoded == null) continue;

        // Skip resize when the source is already smaller than the target.
        final resized = decoded.width <= p.targetWidth
            ? decoded
            : img.copyResize(
                decoded,
                width: p.targetWidth,
                interpolation: img.Interpolation.average,
              );

        final indexStr = i.toString().padLeft(3, '0');
        final outPath =
            '${p.outputDir}/${AppConstants.thumbnailSubDir}/thumb_$indexStr.jpg';
        File(outPath).writeAsBytesSync(img.encodeJpg(resized, quality: 70));
        outPaths.add(outPath);
      }

      p.sendPort.send(IsolateResult<List<String>>.success(outPaths));
    } catch (e) {
      p.sendPort.send(IsolateResult<List<String>>.failure(e.toString()));
    }
  }
}
