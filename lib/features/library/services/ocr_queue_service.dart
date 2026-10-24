import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/utils/file_utils.dart';
import '../models/scan_model.dart';
import '../providers/ocr_provider.dart';
import '../../ai_assistant/repository/ai_chat_repository.dart';
import '../../../core/logger/app_logger.dart';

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
    
    // Do not process if the user is not authenticated
    if (Supabase.instance.client.auth.currentSession == null) {
      return;
    }

    _isProcessing = true;
    logger.logBlue('OCR Queue: processNext started');

    try {
      final response = await Supabase.instance.client
          .from(AppConstants.scansTable)
          .select()
          .isFilter('last_ocr_at', null)
          .order('scan_content_updated_at', ascending: false, nullsFirst: false)
          .order('created_at', ascending: false);

      if (response.isEmpty) {
        logger.logBlue('OCR Queue: Queue is empty, stopping.');
        return;
      }

      final scans = response.map((json) => ScanModel.fromJson(json)).toList();
      for (final scan in scans) {
        if (Supabase.instance.client.auth.currentSession == null) {
          break;
        }

        final scanDir = await FileUtils.scanDirPath(scan.id);
        final dir = Directory(scanDir);
        if (!await dir.exists() || await dir.list().isEmpty) {
          logger.logYellow('OCR Queue: Skipping scan ${scan.id} as local files are not downloaded yet.');
          continue;
        }

        await _processScan(scan);
      }
    } catch (e) {
      logger.logRed('OCR Queue: Error in OCR queue: $e');
    } finally {
      _isProcessing = false;
      _ocrProvider?.clearProcessing();
    }
  }

  Future<void> _processScan(ScanModel scan) async {
    final totalPages = scan.pageNamesInOrder.length;
    logger.logYellow('OCR Queue: Processing scan ${scan.id} with $totalPages pages');
    _ocrProvider?.setProcessing(scan.id, 0, totalPages);

    // Atomicity Rule: Since scan was updated, nuke all old entries.
    await Supabase.instance.client
        .from(AppConstants.scanPagesTable)
        .delete()
        .eq('scan_id', scan.id);

    final scanDir = await FileUtils.scanDirPath(scan.id);
    final textRecognizer = TextRecognizer(script: TextRecognitionScript.latin);
    final List<Map<String, dynamic>> pagesToInsert = [];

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
          logger.logRed('OCR Queue: Error recognizing text for $imageName: $e');
        }
      }

      pagesToInsert.add({
        'scan_id': scan.id,
        'image_name': imageName,
        'ocr_text': extractedText,
      });

      progress++;
      _ocrProvider?.setProcessing(scan.id, progress, totalPages);
      await Future.delayed(const Duration(milliseconds: 50));
    }

    textRecognizer.close();

    if (pagesToInsert.isNotEmpty) {
      await Supabase.instance.client
          .from(AppConstants.scanPagesTable)
          .insert(pagesToInsert);
    }

    // Mark as done
    final now = DateTime.now().toUtc().toIso8601String();
    await Supabase.instance.client
        .from(AppConstants.scansTable)
        .update({'last_ocr_at': now})
        .eq('id', scan.id);
        
    logger.logGreen('OCR Queue: Completed scan ${scan.id}');

    // Update local state so UI instantly switches to 'OCR Again'
    _ocrProvider?.setCompleted(scan.id, now);

    // Fetch AI suggested questions in the background using the concatenated text.
    // Skipped when the scan already has them, so re-running OCR doesn't pay for
    // the same AI call again.
    if (pagesToInsert.isNotEmpty && scan.suggestedQuestions.isEmpty) {
      final fullText = pagesToInsert.map((p) => p['ocr_text']).join('\n\n');
      if (fullText.trim().isNotEmpty) {
        final aiRepo = AiChatRepository(supabase: Supabase.instance.client);
        aiRepo.fetchSuggestedQuestions(scan.id, fullText).catchError((e) {
          logger.logRed('OCR Queue: Error fetching AI suggestions: $e');
          return <String>[];
        });
      }
    }
  }
}
