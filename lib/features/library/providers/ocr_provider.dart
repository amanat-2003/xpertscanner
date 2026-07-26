import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/scan_model.dart';
import '../services/ocr_queue_service.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/logger/app_logger.dart';

class OcrProvider extends ChangeNotifier {
  String? _processingScanId;
  int _currentProgress = 0;
  int _totalPages = 0;
  
  // Local state override so the UI instantly updates when a scan finishes or is queued,
  // without waiting for a full LibraryProvider pull-to-refresh from Supabase.
  final Map<String, DateTime?> _localOcrTimestamps = {};

  String? get processingScanId => _processingScanId;
  int get currentProgress => _currentProgress;
  int get totalPages => _totalPages;
  bool get isProcessing => _processingScanId != null;
  
  DateTime? getEffectiveLastOcrAt(ScanModel scan) {
    if (_localOcrTimestamps.containsKey(scan.id)) {
      return _localOcrTimestamps[scan.id];
    }
    return scan.lastOcrAt;
  }

  OcrProvider() {
    OcrQueueService.instance.init(this);
    // OcrQueueService.instance.processNext(); // Temporarily disabled for hypothesis testing
  }

  void setProcessing(String scanId, int progress, int total) {
    _processingScanId = scanId;
    _currentProgress = progress;
    _totalPages = total;
    notifyListeners();
  }

  void setCompleted(String scanId, String iso8601Time) {
    _localOcrTimestamps[scanId] = DateTime.parse(iso8601Time).toUtc();
    if (_processingScanId == scanId) {
      _processingScanId = null;
      _currentProgress = 0;
      _totalPages = 0;
    }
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
      logger.logYellow('OcrProvider: Manually starting OCR for scan $scanId');
      
      _localOcrTimestamps[scanId] = null; // Instantly marks as 'Waiting in queue'
      notifyListeners();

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
      _localOcrTimestamps.remove(scanId); // Revert on failure
      notifyListeners();
      logger.logRed('OcrProvider: Error manually starting OCR: $e');
    }
  }
}
