import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/utils/file_utils.dart';
import '../models/scan_model.dart';
import '../providers/ocr_provider.dart';

class OcrQueueService {
  OcrQueueService._();
  static final OcrQueueService instance = OcrQueueService._();

  bool _isProcessing = false;
  OcrProvider? _ocrProvider;

  void init(OcrProvider provider) {
    _ocrProvider = provider;
  }

  /// Triggers the background queue to start processing if it isn't already.
  Future<void> processNext() async {
    if (_isProcessing) return;
    _isProcessing = true;

    try {
      while (true) {
        // Fetch the next pending scan. Priority goes to most recently updated.
        final response = await Supabase.instance.client
            .from(AppConstants.scansTable)
            .select()
            .isFilter('last_ocr_at', null)
            .order('scan_content_updated_at', ascending: false, nullsFirst: false)
            .order('created_at', ascending: false)
            .limit(1);

        if (response.isEmpty) {
          break; // Queue is empty
        }

        final scan = ScanModel.fromJson(response.first);
        await _processScan(scan);
      }
    } catch (e) {
      debugPrint('Error in OCR queue: $e');
    } finally {
      _isProcessing = false;
      _ocrProvider?.clearProcessing();
    }
  }

  Future<void> _processScan(ScanModel scan) async {
    final totalPages = scan.pageNamesInOrder.length;
    _ocrProvider?.setProcessing(scan.id, 0, totalPages);

    // Atomicity Rule: Since scan was updated, nuke all old entries.
    await Supabase.instance.client
        .from(AppConstants.scanPagesTable)
        .delete()
        .eq('scan_id', scan.id);

    final scanDir = await FileUtils.scanDirPath(scan.id);
    final textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);

    int progress = 0;
    for (final imageName in scan.pageNamesInOrder) {
      final imagePath = '$scanDir/$imageName';
      final file = File(imagePath);
      
      String extractedText = '';
      if (await file.exists()) {
        final inputImage = InputImage.fromFile(file);
        try {
          final recognizedText = await textRecognizer.processImage(inputImage);
          extractedText = recognizedText.text;
        } catch (e) {
          debugPrint('Error recognizing text for $imageName: $e');
        }
      }

      await Supabase.instance.client
          .from(AppConstants.scanPagesTable)
          .insert({
            'scan_id': scan.id,
            'image_name': imageName,
            'ocr_text': extractedText,
          });

      progress++;
      _ocrProvider?.setProcessing(scan.id, progress, totalPages);
    }

    textRecognizer.close();

    // Mark as done
    final now = DateTime.now().toUtc().toIso8601String();
    await Supabase.instance.client
        .from(AppConstants.scansTable)
        .update({'last_ocr_at': now})
        .eq('id', scan.id);
  }
}
