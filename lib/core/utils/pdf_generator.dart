import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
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

  const _PdfGenPayload({
    required this.sendPort,
    required this.imagePaths,
    required this.quality,
    required this.outputPath,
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

  /// Spawn a cancellable isolate that generates the PDF.
  ///
  /// Returns a [CancellableIsolate] so the caller can kill it
  /// if the user dismisses the loading overlay.
  static Future<CancellableIsolate<String>> generate({
    required List<String> imagePaths,
    required PdfQuality quality,
    required String outputDir,
  }) async {
    final pdfFilename = buildPdfFilename(quality);
    final outputPath = '$outputDir/${AppConstants.pdfSubDir}/$pdfFilename';

    // Ensure pdf/ sub-directory exists.
    final pdfDir = Directory('$outputDir/${AppConstants.pdfSubDir}');
    if (!pdfDir.existsSync()) pdfDir.createSync(recursive: true);

    return CancellableIsolate.spawn<String>((SendPort sendPort) {
      _generateInIsolate(
        _PdfGenPayload(
          sendPort: sendPort,
          imagePaths: imagePaths,
          quality: quality,
          outputPath: outputPath,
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

        // For compressed quality, we downsample in the main code before
        // sending to isolate OR use raw bytes here. Since flutter_image_compress
        // requires platform channels (unavailable in isolates), compression
        // must happen BEFORE spawning the isolate. We accept raw bytes here.
        // The calling code is responsible for pre-compressing if needed.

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

      payload.sendPort.send(IsolateResult<String>.success(payload.outputPath));
    } catch (e) {
      payload.sendPort.send(IsolateResult<String>.failure(e.toString()));
    }
  }
}
