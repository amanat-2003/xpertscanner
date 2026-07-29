import 'dart:io';
import 'dart:isolate';

import 'package:image/image.dart' as img;

import '../constants/app_constants.dart';
import 'isolate_helper.dart';

/// Payload for the thumbnail-generation isolate.
class _ThumbPayload {
  final SendPort sendPort;
  final String sourceImagePath;
  final String outputDir;
  final int targetWidth;

  const _ThumbPayload({
    required this.sendPort,
    required this.sourceImagePath,
    required this.outputDir,
    required this.targetWidth,
  });
}

/// Generates a resized JPG thumbnail for a single scan page, written to
/// `<scanDir>/thumbnail/thumb.jpg`. Runs in a cancellable isolate using
/// the pure-Dart `image` package (avoids platform-channel dependencies that
/// would prevent isolate execution).
class ThumbnailGenerator {
  ThumbnailGenerator._();

  /// Spawn an isolate that resizes [sourceImagePath] to [targetWidth]px wide
  /// and writes it as `thumb.jpg` into `<outputDir>/thumbnail/`.
  static Future<CancellableIsolate<String>> generate({
    required String sourceImagePath,
    required String outputDir,
    int targetWidth = AppConstants.thumbnailWidth,
  }) async {
    final thumbDir = Directory('$outputDir/${AppConstants.thumbnailSubDir}');
    if (!await thumbDir.exists()) await thumbDir.create(recursive: true);

    return CancellableIsolate.spawn<String>((SendPort sendPort) {
      _generateInIsolate(
        _ThumbPayload(
          sendPort: sendPort,
          sourceImagePath: sourceImagePath,
          outputDir: outputDir,
          targetWidth: targetWidth,
        ),
      );
    });
  }

  /// Wipe the existing thumbnail directory for a scan before regeneration.
  static Future<void> clearExisting(String scanDir) async {
    final thumbDir = Directory('$scanDir/${AppConstants.thumbnailSubDir}');
    if (await thumbDir.exists()) await thumbDir.delete(recursive: true);
  }

  static Future<void> _generateInIsolate(_ThumbPayload p) async {
    try {
      final src = File(p.sourceImagePath);
      if (!await src.exists()) {
        p.sendPort.send(
          IsolateResult<String>.failure('Source image not found: ${p.sourceImagePath}'),
        );
        return;
      }

      final decoded = img.decodeImage(await src.readAsBytes());
      if (decoded == null) {
        p.sendPort.send(
          IsolateResult<String>.failure('Failed to decode image: ${p.sourceImagePath}'),
        );
        return;
      }

      // Skip resize when the source is already smaller than the target.
      final resized = decoded.width <= p.targetWidth
          ? decoded
          : img.copyResize(
              decoded,
              width: p.targetWidth,
              interpolation: img.Interpolation.average,
            );

      final outPath =
          '${p.outputDir}/${AppConstants.thumbnailSubDir}/thumb.jpg';
      await File(outPath).writeAsBytes(img.encodeJpg(resized, quality: 70));
      p.sendPort.send(IsolateResult<String>.success(outPath));
    } catch (e) {
      p.sendPort.send(IsolateResult<String>.failure(e.toString()));
    }
  }
}
