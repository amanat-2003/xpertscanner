import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'isolate_helper.dart';
import '../constants/app_constants.dart';

/// User-selectable PDF output level.
///
/// Drives both per-page JPEG quality and on-disk dimensions before bytes
/// reach the PDF isolate. Stored as ordinal index in SharedPreferences.
enum CompressionLevel {
  /// Aggressive — best for sharing on chat apps.
  smallest,

  /// Smaller file, still readable.
  small,

  /// Default — good balance of quality and size.
  balanced,

  /// No recompression — original-quality embed.
  original;

  /// Human-readable label for the slider.
  String get label => switch (this) {
    CompressionLevel.smallest => 'Smallest',
    CompressionLevel.small => 'Small',
    CompressionLevel.balanced => 'Balanced',
    CompressionLevel.original => 'Original',
  };

  /// Short helper text shown below the slider.
  String get description => switch (this) {
    CompressionLevel.smallest =>
      'Strongest compression — perfect for chat apps & email.',
    CompressionLevel.small => 'Smaller file, still clearly readable.',
    CompressionLevel.balanced => 'Good balance between quality and file size.',
    CompressionLevel.original =>
      'No recompression — keeps the original image quality.',
  };

  /// JPEG quality (1-100). `null` ⇒ skip recompression.
  int? get jpegQuality => switch (this) {
    CompressionLevel.smallest => 35,
    CompressionLevel.small => 55,
    CompressionLevel.balanced => 75,
    CompressionLevel.original => null,
  };

  /// Max long-edge in pixels for downscaling. `null` ⇒ keep original size.
  int? get maxDimension => switch (this) {
    CompressionLevel.smallest => 1080,
    CompressionLevel.small => 1440,
    CompressionLevel.balanced => 1920,
    CompressionLevel.original => null,
  };

  /// Suffix appended to the generated PDF filename.
  String get filenameSuffix => switch (this) {
    CompressionLevel.smallest => '_smallest',
    CompressionLevel.small => '_small',
    CompressionLevel.balanced => '_balanced',
    CompressionLevel.original => AppConstants.pdfOriginalSuffix,
  };
}

/// Payload sent into the PDF generation isolate.
class _PdfGenPayload {
  final SendPort sendPort;
  final List<String> imagePaths;
  final String outputPath;

  const _PdfGenPayload({
    required this.sendPort,
    required this.imagePaths,
    required this.outputPath,
  });
}

/// Generates a PDF from a list of (already-prepared) image paths.
///
/// Runs entirely inside an isolate to keep the UI responsive.
/// Processes images one-at-a-time to prevent OOM on older devices.
///
/// **Compression is applied BEFORE the isolate runs** (in the calling
/// provider) — `flutter_image_compress` requires platform channels which
/// are not available inside isolates. See [CompressionLevel].
class PdfGenerator {
  PdfGenerator._();

  /// Build output filename from timestamp + level suffix.
  static String buildPdfFilename(CompressionLevel level) {
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    return '$timestamp${level.filenameSuffix}.pdf';
  }

  /// Spawn a cancellable isolate that generates the PDF.
  static Future<CancellableIsolate<String>> generate({
    required List<String> imagePaths,
    required CompressionLevel level,
    required String outputDir,
  }) async {
    final pdfFilename = buildPdfFilename(level);
    final outputPath = '$outputDir/${AppConstants.pdfSubDir}/$pdfFilename';

    final pdfDir = Directory('$outputDir/${AppConstants.pdfSubDir}');
    if (!pdfDir.existsSync()) pdfDir.createSync(recursive: true);

    return CancellableIsolate.spawn<String>((SendPort sendPort) {
      _generateInIsolate(
        _PdfGenPayload(
          sendPort: sendPort,
          imagePaths: imagePaths,
          outputPath: outputPath,
        ),
      );
    });
  }

  /// The actual work that runs inside the isolate.
  static Future<void> _generateInIsolate(_PdfGenPayload payload) async {
    try {
      final pdf = pw.Document();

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
