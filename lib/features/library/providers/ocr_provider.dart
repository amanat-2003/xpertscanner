import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../services/ocr_queue_service.dart';
import '../../../core/constants/app_constants.dart';

class OcrProvider extends ChangeNotifier {
  String? _processingScanId;
  int _currentProgress = 0;
  int _totalPages = 0;

  String? get processingScanId => _processingScanId;
  int get currentProgress => _currentProgress;
  int get totalPages => _totalPages;
  bool get isProcessing => _processingScanId != null;

  OcrProvider() {
    OcrQueueService.instance.init(this);
    OcrQueueService.instance.processNext();
  }

  void setProcessing(String scanId, int progress, int total) {
    _processingScanId = scanId;
    _currentProgress = progress;
    _totalPages = total;
    notifyListeners();
  }

  void clearProcessing() {
    _processingScanId = null;
    _currentProgress = 0;
    _totalPages = 0;
    notifyListeners();
  }

  /// Manually starts OCR for a specific scan.
  /// This artificially sets its scan_content_updated_at to now and clears last_ocr_at,
  /// jumping it to the front of the queue.
  Future<void> startManualOcr(String scanId) async {
    try {
      final now = DateTime.now().toUtc().toIso8601String();
      await Supabase.instance.client
          .from(AppConstants.scansTable)
          .update({
            'scan_content_updated_at': now,
            'last_ocr_at': null,
          })
          .eq('id', scanId);
      
      // Kick off the queue
      OcrQueueService.instance.processNext();
    } catch (e) {
      debugPrint('Error manually starting OCR: $e');
    }
  }
}
