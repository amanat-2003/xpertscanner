import 'dart:io';

import 'package:google_mlkit_language_id/google_mlkit_language_id.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import '../../../core/logger/app_logger.dart';

class OcrEngine {
  OcrEngine._();
  static final OcrEngine instance = OcrEngine._();

  final _languageIdentifier = LanguageIdentifier(confidenceThreshold: 0.5);

  /// Processes an image using a two-pass approach to auto-detect language.
  Future<String> processImage(File file) async {
    if (!await file.exists()) return '';

    final inputImage = InputImage.fromFile(file);
    String extractedText = '';

    // PASS 1: Latin (Fast scan)
    try {
      final latinRecognizer = TextRecognizer(script: TextRecognitionScript.latin);
      final recognizedText = await latinRecognizer.processImage(inputImage);
      extractedText = recognizedText.text;
      latinRecognizer.close();
    } catch (e) {
      logger.logRed('OcrEngine: Error in Pass 1 (Latin OCR): $e');
      // If pass 1 fails entirely, we can't do language ID. Return empty.
      return ''; 
    }

    // If no text was found in pass 1, return empty early
    if (extractedText.trim().isEmpty) {
      return extractedText;
    }

    // LANGUAGE ID: Detect language from Pass 1 text
    String languageCode = 'und';
    try {
      languageCode = await _languageIdentifier.identifyLanguage(extractedText);
      logger.logBlue('OcrEngine: Detected language code: $languageCode');
    } catch (e) {
      logger.logRed('OcrEngine: Error in Language Identification: $e');
      // Fall back to Pass 1 text
      return extractedText; 
    }

    // Determine if we need a specific script recognizer
    TextRecognitionScript? targetScript;
    
    // Map of language codes to ML Kit Text Recognition Scripts
    if (languageCode.startsWith('zh')) {
      targetScript = TextRecognitionScript.chinese;
    } else if (languageCode == 'ja') {
      targetScript = TextRecognitionScript.japanese;
    } else if (languageCode == 'ko') {
      targetScript = TextRecognitionScript.korean;
    } else if (languageCode == 'hi' || languageCode == 'mr' || languageCode == 'ne') {
      // Common languages using Devanagari script
      targetScript = TextRecognitionScript.devanagari;
    }
    
    // PASS 2: Accurate Scan if script is non-Latin
    if (targetScript != null) {
      logger.logYellow('OcrEngine: Performing Pass 2 with script: $targetScript');
      try {
        final specificRecognizer = TextRecognizer(script: targetScript);
        final recognizedText = await specificRecognizer.processImage(inputImage);
        final newText = recognizedText.text;
        specificRecognizer.close();
        
        // Replace extracted text if Pass 2 found something
        if (newText.trim().isNotEmpty) {
           extractedText = newText;
        }
      } catch (e) {
        logger.logRed('OcrEngine: Error in Pass 2 ($targetScript): $e');
        // Fall back to Pass 1 text on failure
      }
    }

    return extractedText;
  }
}
