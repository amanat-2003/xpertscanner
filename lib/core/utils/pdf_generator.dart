import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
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

/// PDF page size constraints applied during generation.
enum PdfPageSizeFormat {
  autoFit,
  a4,
  letter,
  legal,
}

/// Helper extensions describing each page size format.
extension PdfPageSizeFormatX on PdfPageSizeFormat {
  /// Internal label used for filenames and database storage.
  String get label {
    switch (this) {
      case PdfPageSizeFormat.autoFit:
        return 'auto_fit';
      case PdfPageSizeFormat.a4:
        return 'a4';
      case PdfPageSizeFormat.letter:
        return 'letter';
      case PdfPageSizeFormat.legal:
        return 'legal';
    }
  }

  /// Human-readable label for UI.
  String get displayName {
    switch (this) {
      case PdfPageSizeFormat.autoFit:
        return 'Auto Fit';
      case PdfPageSizeFormat.a4:
        return 'A4';
      case PdfPageSizeFormat.letter:
        return 'US Letter';
      case PdfPageSizeFormat.legal:
        return 'Legal';
    }
  }

  static PdfPageSizeFormat fromLabel(String? label) {
    switch (label?.toLowerCase()) {
      case 'a4':
        return PdfPageSizeFormat.a4;
      case 'letter':
        return PdfPageSizeFormat.letter;
      case 'legal':
        return PdfPageSizeFormat.legal;
      case 'auto_fit':
      default:
        return PdfPageSizeFormat.autoFit;
    }
  }
}

/// Payload sent into the PDF generation isolate.
class _PdfGenPayload {
  final SendPort sendPort;
  final List<String> imagePaths;
  final PdfQuality quality;
  final PdfPageSizeFormat pageSizeFormat;
  final String outputPath;
  final List<String> tempPathsToDelete;

  const _PdfGenPayload({
    required this.sendPort,
    required this.imagePaths,
    required this.quality,
    required this.pageSizeFormat,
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

  /// Build deterministic output filename based on quality and size format.
  /// Example: "_quality_high_size_autofit.pdf"
  static String buildPdfFilename(PdfQuality quality, PdfPageSizeFormat sizeFormat) {
    return '_quality_${quality.label.toLowerCase()}_size_${sizeFormat.label}.pdf';
  }

  /// Compress images on the main thread before handing paths to the isolate.
  /// flutter_image_compress requires platform channels, unavailable in isolates.
  ///
  /// [onCompressionProgress] is called after each image with 1-based [done] and [total].
  /// [isCancelled] is polled before each image; if it returns true the loop stops
  /// immediately and a [StateError] is thrown — no isolate will be spawned.
  static Future<List<String>> _compressImages(
    List<String> paths,
    String destDir,
    PdfQuality quality, {
    void Function(int done, int total)? onCompressionProgress,
    bool Function()? isCancelled,
  }) async {
    final result = <String>[];
    final total = paths.length;
    for (var i = 0; i < total; i++) {
      if (isCancelled != null && isCancelled()) {
        throw StateError('PDF generation cancelled');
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
      onCompressionProgress?.call(i + 1, total);
    }
    return result;
  }

  /// Compress images (if needed) on the main thread, then spawn a cancellable
  /// isolate that builds and writes the PDF. Temp compressed files are deleted
  /// inside the isolate once the PDF is written.
  ///
  /// [onCompressionProgress] is called after each image during the Compression
  /// Phase with 1-based [done] and total image count. Not called for [PdfQuality.max].
  ///
  /// [isCancelled] is polled between images during compression. If it returns
  /// true, compression stops immediately and this method throws before spawning
  /// the isolate.
  ///
  /// Returns a [CancellableIsolate] so the caller can kill it
  /// if the user dismisses the loading overlay.
  static Future<CancellableIsolate<String>> generate({
    required List<String> imagePaths,
    required PdfQuality quality,
    required PdfPageSizeFormat pageSizeFormat,
    required String outputDir,
    void Function(int done, int total)? onCompressionProgress,
    bool Function()? isCancelled,
  }) async {
    final pdfFilename = buildPdfFilename(quality, pageSizeFormat);
    final outputPath = '$outputDir/${AppConstants.pdfSubDir}/$pdfFilename';

    // Ensure pdf/ sub-directory exists.
    final pdfDir = Directory('$outputDir/${AppConstants.pdfSubDir}');
    if (!await pdfDir.exists()) await pdfDir.create(recursive: true);

    // Compress on the main thread; isolate receives already-compressed paths.
    final inputPaths = quality.isCompressed
        ? await _compressImages(
            imagePaths,
            outputDir,
            quality,
            onCompressionProgress: onCompressionProgress,
            isCancelled: isCancelled,
          )
        : imagePaths;
    final tempPaths = inputPaths
        .where((p) => p.contains('_compressed_tmp_'))
        .toList();

    return CancellableIsolate.spawn<String>((SendPort sendPort) {
      _generateInIsolate(
        _PdfGenPayload(
          sendPort: sendPort,
          imagePaths: inputPaths,
          quality: quality,
          pageSizeFormat: pageSizeFormat,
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
        Uint8List bytes = await file.readAsBytes();

        final image = pw.MemoryImage(bytes);

        PdfPageFormat pageFormat;
        switch (payload.pageSizeFormat) {
          case PdfPageSizeFormat.autoFit:
             double width = image.width!.toDouble();
             double height = image.height!.toDouble();
             final maxDim = width > height ? width : height;
             if (maxDim > PdfPageFormat.a4.height) { // 842.0
                final scale = PdfPageFormat.a4.height / maxDim;
                width *= scale;
                height *= scale;
             }
             pageFormat = PdfPageFormat(width, height);
             break;
          case PdfPageSizeFormat.a4:
             pageFormat = PdfPageFormat.a4;
             break;
          case PdfPageSizeFormat.letter:
             pageFormat = PdfPageFormat.letter;
             break;
          case PdfPageSizeFormat.legal:
             pageFormat = PdfPageFormat.legal;
             break;
        }

        pdf.addPage(
          pw.Page(
            pageFormat: pageFormat,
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
      await outputFile.create(recursive: true);
      final pdfBytes = await pdf.save();
      await outputFile.writeAsBytes(pdfBytes);

      // Delete compressed temp files — dart:io is available inside isolates.
      for (final p in payload.tempPathsToDelete) {
        try {
          final f = File(p);
          if (await f.exists()) await f.delete();
        } catch (_) {}
      }

      payload.sendPort.send(IsolateResult<String>.success(payload.outputPath));
    } catch (e) {
      payload.sendPort.send(IsolateResult<String>.failure(e.toString()));
    }
  }
}
