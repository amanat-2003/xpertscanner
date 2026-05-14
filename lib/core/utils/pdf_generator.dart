import 'dart:io';
import 'dart:isolate';
import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'isolate_helper.dart';
import '../constants/app_constants.dart';

/// PDF compression presets, ordered low → high quality. The slider in the
/// edit-scan UI maps these 4 stops to the labels Min / Low / High / Max,
/// where Max writes original bytes and Min produces the smallest file.
enum PdfQuality {
  min,
  low,
  high,
  max,
}

/// Helper extensions describing each quality level.
extension PdfQualityX on PdfQuality {
  /// Human-readable label shown on the slider.
  String get label {
    switch (this) {
      case PdfQuality.min:
        return 'Min';
      case PdfQuality.low:
        return 'Low';
      case PdfQuality.high:
        return 'High';
      case PdfQuality.max:
        return 'Max';
    }
  }

  /// JPEG quality (0–100) for compression. Max returns -1 = use original bytes.
  int get jpegQuality {
    switch (this) {
      case PdfQuality.min:
        return 35;
      case PdfQuality.low:
        return 55;
      case PdfQuality.high:
        return 75;
      case PdfQuality.max:
        return -1;
    }
  }

  /// Min image dimension (px) when downsampling. Max uses the original.
  int get minDimension {
    switch (this) {
      case PdfQuality.min:
        return 800;
      case PdfQuality.low:
        return 1000;
      case PdfQuality.high:
        return 1400;
      case PdfQuality.max:
        return 0;
    }
  }

  /// Whether this quality level requires pre-compression before writing.
  bool get isCompressed => this != PdfQuality.max;
}

/// Payload sent into the PDF generation isolate.
class _PdfGenPayload {
  final SendPort sendPort;
  final List<String> imagePaths;
  final PdfQuality quality;
  final String outputPath;
  final List<String> tempPathsToDelete;

  const _PdfGenPayload({
    required this.sendPort,
    required this.imagePaths,
    required this.quality,
    required this.outputPath,
    this.tempPathsToDelete = const <String>[],
  });
}

/// Generates a PDF from a list of image paths.
///
/// Runs entirely inside an isolate to keep the UI responsive.
/// Processes images one-at-a-time to prevent OOM on older devices.
class PdfGenerator {
  PdfGenerator._();

  /// Build output filename from timestamp + quality suffix.
  /// Max → "_original", everything else → "_compressed_LEVEL".
  static String buildPdfFilename(PdfQuality quality) {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final suffix = quality == PdfQuality.max
        ? AppConstants.pdfOriginalSuffix
        : '${AppConstants.pdfCompressedSuffix}_${quality.label.toLowerCase()}';
    return '$timestamp$suffix.pdf';
  }

  /// Compress images on the main thread before handing paths to the isolate.
  /// flutter_image_compress requires platform channels, unavailable in isolates.
  ///
  /// Checks [isCancelled] before each image. If cancelled, deletes already-
  /// created temp files and throws so the caller aborts cleanly.
  static Future<List<String>> _compressImages(
    List<String> paths,
    String destDir,
    PdfQuality quality, {
    void Function(int current, int total)? onProgress,
    bool Function()? isCancelled,
  }) async {
    final result = <String>[];
    final total = paths.length;
    for (int i = 0; i < total; i++) {
      if (isCancelled?.call() == true) {
        for (final p in result) {
          if (p.contains('_compressed_tmp_')) {
            try {
              File(p).deleteSync();
            } catch (_) {}
          }
        }
        throw Exception('cancelled');
      }

      final path = paths[i];
      final fileName = path.split('/').last;
      final outPath = '$destDir/_compressed_tmp_$fileName';
      final compressed = await FlutterImageCompress.compressAndGetFile(
        path,
        outPath,
        quality: quality.jpegQuality,
        minWidth: quality.minDimension,
        minHeight: quality.minDimension,
      );
      result.add(compressed?.path ?? path);
      onProgress?.call(i + 1, total);
    }
    return result;
  }

  /// Compress images (if needed) on the main thread, then spawn a cancellable
  /// isolate that builds and writes the PDF. Temp compressed files are deleted
  /// inside the isolate once the PDF is written.
  ///
  /// [statusNotifier] receives live phase messages ("Compressing images… X / N",
  /// "Generating PDF…") for display in [PdfLoadingOverlay].
  ///
  /// [isCancelled] is checked between compression iterations and once after
  /// compression completes. If true at either point, throws before the isolate
  /// is spawned. The caller is responsible for also cancelling the returned
  /// [CancellableIsolate] if [isCancelled] fires after spawn.
  static Future<CancellableIsolate<String>> generate({
    required List<String> imagePaths,
    required PdfQuality quality,
    required String outputDir,
    ValueNotifier<String>? statusNotifier,
    bool Function()? isCancelled,
  }) async {
    final pdfFilename = buildPdfFilename(quality);
    final outputPath = '$outputDir/${AppConstants.pdfSubDir}/$pdfFilename';

    // Ensure pdf/ sub-directory exists.
    final pdfDir = Directory('$outputDir/${AppConstants.pdfSubDir}');
    if (!pdfDir.existsSync()) pdfDir.createSync(recursive: true);

    List<String> inputPaths;
    if (quality.isCompressed) {
      statusNotifier?.value = 'Compressing images…';
      inputPaths = await _compressImages(
        imagePaths,
        outputDir,
        quality,
        onProgress: (current, total) {
          statusNotifier?.value = 'Compressing images… ($current / $total)';
        },
        isCancelled: isCancelled,
      );
    } else {
      inputPaths = imagePaths;
    }

    // Guard: cancel may have fired between last compression and isolate spawn.
    if (isCancelled?.call() == true) throw Exception('cancelled');

    statusNotifier?.value = 'Generating PDF…';

    final tempPaths = inputPaths
        .where((p) => p.contains('_compressed_tmp_'))
        .toList();

    return CancellableIsolate.spawn<String>((SendPort sendPort) {
      _generateInIsolate(
        _PdfGenPayload(
          sendPort: sendPort,
          imagePaths: inputPaths,
          quality: quality,
          outputPath: outputPath,
          tempPathsToDelete: tempPaths,
        ),
      );
    });
  }

  /// The actual work that runs inside the isolate.
  static Future<void> _generateInIsolate(_PdfGenPayload payload) async {
    try {
      final pdf = pw.Document();

      // Process images ONE AT A TIME to cap memory usage.
      for (final path in payload.imagePaths) {
        final file = File(path);
        Uint8List bytes = file.readAsBytesSync();

        final image = pw.MemoryImage(bytes);

        pdf.addPage(
          pw.Page(
            pageFormat: PdfPageFormat.a4,
            margin: pw.EdgeInsets.zero,
            build: (context) {
              return pw.Center(child: pw.Image(image, fit: pw.BoxFit.contain));
            },
          ),
        );

        // Let GC reclaim bytes for this image before loading next.
        bytes = Uint8List(0);
      }

      // Write PDF to disk.
      final outputFile = File(payload.outputPath);
      outputFile.createSync(recursive: true);
      final pdfBytes = await pdf.save();
      outputFile.writeAsBytesSync(pdfBytes);

      // Delete compressed temp files — dart:io is available inside isolates.
      for (final p in payload.tempPathsToDelete) {
        try {
          final f = File(p);
          if (f.existsSync()) f.deleteSync();
        } catch (_) {}
      }

      payload.sendPort.send(IsolateResult<String>.success(payload.outputPath));
    } catch (e) {
      payload.sendPort.send(IsolateResult<String>.failure(e.toString()));
    }
  }
}
