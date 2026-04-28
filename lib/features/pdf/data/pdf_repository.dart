import '../../../core/isolates/isolate_handle.dart';
import '../../../core/isolates/isolate_manager.dart';
import '../isolate/pdf_generator_isolate.dart';
import '../isolate/pdf_isolate_payload.dart';

/// Public façade around the PDF isolate. Returns the [IsolateHandle] so the
/// provider can listen for [PdfIsolateMessage]s and call `kill()` when the
/// user cancels the loading dialog.
class PdfRepository {
  PdfRepository();

  Future<IsolateHandle> spawnPdfGeneration(PdfIsolatePayload payload) async {
    return IsolateManager.spawn<PdfIsolatePayload>(
      entryPoint: pdfGeneratorEntryPoint,
      payload: payload,
    );
  }
}
