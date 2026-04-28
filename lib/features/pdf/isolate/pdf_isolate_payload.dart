/// Plain-data payload sent into the PDF generator isolate.
///
/// Stays free of Flutter / dart:ui types so it survives Isolate serialisation.
class PdfIsolatePayload {
  const PdfIsolatePayload({
    required this.imagePaths,
    required this.outputDirectory,
    required this.outputFileName,
    required this.compressed,
  });

  final List<String> imagePaths;
  final String outputDirectory;
  final String outputFileName;
  final bool compressed;
}

/// Sealed-style message hierarchy for messages flowing back from the isolate.
sealed class PdfIsolateMessage {
  const PdfIsolateMessage();
}

class PdfProgress extends PdfIsolateMessage {
  const PdfProgress({required this.completed, required this.total});
  final int completed;
  final int total;
  double get fraction => total == 0 ? 0 : completed / total;
}

class PdfDone extends PdfIsolateMessage {
  const PdfDone(this.filePath);
  final String filePath;
}

class PdfError extends PdfIsolateMessage {
  const PdfError(this.message);
  final String message;
}
