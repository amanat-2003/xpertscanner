import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/utils/markdown_stripper.dart';
import '../../../core/constants/language_map.dart';

class AiTtsProvider extends ChangeNotifier {
  final FlutterTts _flutterTts = FlutterTts();
  
  String? _currentlySpeakingMessageId;
  String? get currentlySpeakingMessageId => _currentlySpeakingMessageId;

  bool _isPlaying = false;
  bool get isPlaying => _isPlaying;

  bool _isBuffering = false;
  bool get isBuffering => _isBuffering;

  // Speeds: 0.5, 1.0, 1.5, 2.0
  double _currentSpeedFactor = 1.0;
  double get currentSpeedFactor => _currentSpeedFactor;

  Map<String, String>? _selectedVoice;
  Map<String, String>? get selectedVoice => _selectedVoice;
  
  List<Map<Object?, Object?>> _availableVoices = [];
  List<Map<Object?, Object?>> get availableVoices => _availableVoices;

  List<String> _currentSentences = [];
  int _currentSentenceIndex = 0;

  AiTtsProvider() {
    _initTts();
  }

  Future<void> _initTts() async {
    await _flutterTts.setSharedInstance(true);
    await _flutterTts.setIosAudioCategory(
      IosTextToSpeechAudioCategory.playback,
      [
        IosTextToSpeechAudioCategoryOptions.allowBluetooth,
        IosTextToSpeechAudioCategoryOptions.allowBluetoothA2DP,
        IosTextToSpeechAudioCategoryOptions.mixWithOthers,
      ],
      IosTextToSpeechAudioMode.defaultMode,
    );
    await _flutterTts.awaitSpeakCompletion(false); // We use handlers instead

    _flutterTts.setStartHandler(() {
      _isBuffering = false;
      _isPlaying = true;
      notifyListeners();
    });

    _flutterTts.setCompletionHandler(() {
      _handleSentenceCompletion();
    });

    _flutterTts.setErrorHandler((msg) {
      _isBuffering = false;
      _isPlaying = false;
      notifyListeners();
    });

    await _loadVoicesAndPreferences();
  }

  Future<void> _loadVoicesAndPreferences() async {
    try {
      final voices = await _flutterTts.getVoices;
      if (voices != null) {
        // flutter_tts returns a List<dynamic> where each element is a map.
        // We need to cast it safely.
        _availableVoices = List<Map<Object?, Object?>>.from(voices);
      }

      final prefs = await SharedPreferences.getInstance();
      final savedVoiceName = prefs.getString('tts_voice_name');
      final savedVoiceLocale = prefs.getString('tts_voice_locale');

      if (savedVoiceName != null && savedVoiceLocale != null) {
        _selectedVoice = {"name": savedVoiceName, "locale": savedVoiceLocale};
        await _flutterTts.setVoice(_selectedVoice!);
      }
    } catch (e) {
      debugPrint("Error loading voices: $e");
    }
  }

  Future<void> setPreferredVoice(Map<String, String> voice) async {
    _selectedVoice = voice;
    await _flutterTts.setVoice(voice);
    
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('tts_voice_name', voice["name"]!);
    await prefs.setString('tts_voice_locale', voice["locale"]!);
    notifyListeners();
  }

  /// Plays a voice sample without permanently saving the preference.
  Future<void> previewVoice(Map<Object?, Object?> voiceMap) async {
    final name = voiceMap['name']?.toString() ?? 'unknown';
    final locale = voiceMap['locale']?.toString() ?? 'en';
    
    // Stop any current speech
    await stop();

    _currentlySpeakingMessageId = "preview_$name";
    final langCode = locale.split('-').first.toLowerCase();
    final sampleText = voicePreviewSamples[langCode] ?? 'Voice sample';
    
    _currentSentences = MarkdownStripper.chunkIntoSentences(sampleText);
    _currentSentenceIndex = 0;
    
    _isBuffering = true;
    _isPlaying = false;
    notifyListeners();

    await _applyCurrentSpeed();
    
    // Temporarily set the voice for this preview
    final stringVoiceMap = {
       "name": name,
       "locale": locale,
    };
    await _flutterTts.setVoice(stringVoiceMap);
    
    await _flutterTts.speak(_currentSentences[_currentSentenceIndex]);
  }

  /// Triggers a speak action. If it's a new message, resets state.
  /// If it's resuming the same message, continues from index.
  Future<void> speak(String messageId, String markdownText) async {
    // If it's a completely new message, prepare the chunking.
    if (_currentlySpeakingMessageId != messageId) {
      _currentlySpeakingMessageId = messageId;
      String cleanText = MarkdownStripper.stripMarkdown(markdownText);
      _currentSentences = MarkdownStripper.chunkIntoSentences(cleanText);
      _currentSentenceIndex = 0;
    }

    if (_currentSentenceIndex >= _currentSentences.length) {
      stop(); // Already finished
      return;
    }

    _isBuffering = true;
    _isPlaying = false;
    notifyListeners();

    await _applyCurrentSpeed();
    if (_selectedVoice != null) {
      await _flutterTts.setVoice(_selectedVoice!);
    }
    
    // Speak the current chunk
    await _flutterTts.speak(_currentSentences[_currentSentenceIndex]);
  }

  /// Called automatically when the current sentence chunk finishes playing.
  void _handleSentenceCompletion() {
    if (!_isPlaying) return; // Means it was manually paused/stopped

    _currentSentenceIndex++;
    
    if (_currentSentenceIndex < _currentSentences.length) {
      // Play next chunk
      _flutterTts.speak(_currentSentences[_currentSentenceIndex]);
    } else {
      // Finished all chunks
      stop();
    }
  }

  /// Pauses the speech but retains the current progress state.
  Future<void> pause() async {
    await _flutterTts.stop(); // Native stop
    _isPlaying = false;
    _isBuffering = false;
    notifyListeners();
  }

  /// Completely stops the speech and resets the progress state.
  Future<void> stop() async {
    await _flutterTts.stop();
    _isPlaying = false;
    _isBuffering = false;
    _currentlySpeakingMessageId = null;
    _currentSentences = [];
    _currentSentenceIndex = 0;
    notifyListeners();
  }

  /// Cycles the speed between 1.0, 1.5, 2.0, 0.5
  Future<void> cycleSpeed() async {
    if (_currentSpeedFactor == 1.0) {
      _currentSpeedFactor = 1.5;
    } else if (_currentSpeedFactor == 1.5) {
      _currentSpeedFactor = 2.0;
    } else if (_currentSpeedFactor == 2.0) {
      _currentSpeedFactor = 0.5;
    } else {
      _currentSpeedFactor = 1.0;
    }

    await _applyCurrentSpeed();
    
    // If currently speaking, we might need to restart the current chunk to apply the new speed immediately on some Androids,
    // but typically setSpeechRate applies to the next spoken text.
    // For seamless experience, we can restart the current chunk.
    if (_isPlaying && _currentSentenceIndex < _currentSentences.length) {
      await _flutterTts.stop();
      await _flutterTts.speak(_currentSentences[_currentSentenceIndex]);
    }
    
    notifyListeners();
  }

  Future<void> _applyCurrentSpeed() async {
    // flutter_tts uses 0.0 - 1.0, where default varies per OS. 
    // We map our factor (1.0 = normal) to an appropriate value.
    // On iOS, 0.5 is normal speed. On Android, 0.5 is normal (sometimes 1.0).
    // The library usually normalizes around 0.5.
    double rate = 0.5 * _currentSpeedFactor;
    if (rate > 1.0) rate = 1.0;
    if (rate < 0.1) rate = 0.1;
    await _flutterTts.setSpeechRate(rate);
  }

  @override
  void dispose() {
    _flutterTts.stop();
    super.dispose();
  }
}
