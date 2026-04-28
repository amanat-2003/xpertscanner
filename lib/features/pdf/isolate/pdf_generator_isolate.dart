import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/isolates/isolate_manager.dart';
import '../../../core/utils/image_compress_utils.dart';
import 'pdf_isolate_payload.dart';

/// Top-level entry point for the PDF generation isolate.
///
/// Memory hygiene: each iteration scopes the bytes buffer so the GC can free
/// it before the next image is read. We never accumulate all pages in RAM.
@pragma('vm:entry-point')
Future<void> pdfGeneratorEntryPoint(
    IsolateBootstrap<PdfIsolatePayload> bootstrap) async {
  final port = bootstrap.sendPort;
  final payload = bootstrap.payload;

  try {
    final doc = pw.Document(compress: true);
    final total = payload.imagePaths.length;

    for (var i = 0; i < total; i++) {
      final path = payload.imagePaths[i];

      // Tightly scoped: bytes go out of scope at end of loop body.
      final Uint8List bytes = payload.compressed
          ? await ImageCompressUtils.compressForPdf(path)
          : await ImageCompressUtils.readOriginal(path);

      final image = pw.MemoryImage(bytes);

      doc.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          margin: pw.EdgeInsets.zero,
          build: (_) => pw.Center(child: pw.Image(image, fit: pw.BoxFit.contain)),
        ),
      );

      port.send(PdfProgress(completed: i + 1, total: total));
    }

    final outDir = Directory(payload.outputDirectory);
    if (!await outDir.exists()) await outDir.create(recursive: true);
    final outPath = p.join(payload.outputDirectory, payload.outputFileName);
    final file = File(outPath);
    final pdfBytes = await doc.save();
    await file.writeAsBytes(pdfBytes, flush: true);

    port.send(PdfDone(outPath));
  } catch (e, st) {
    port.send(PdfError('PDF generation failed: $e\n$st'));
  }
}
