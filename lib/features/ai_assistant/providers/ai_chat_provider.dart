import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/scan_chat.dart';
import '../models/scan_message.dart';
import '../repository/ai_chat_repository.dart';
import 'ai_quota_provider.dart';
import '../../library/models/scan_model.dart';
import 'package:uuid/uuid.dart';
import '../../../core/logger/app_logger.dart';
import '../../../core/utils/snackbar_utils.dart';
import '../../../core/utils/retry_utils.dart';

class AiChatProvider extends ChangeNotifier {
  final AiChatRepository _repo;
  final AiQuotaProvider _quota;
  final ScanModel _scan;

  ScanChat? _currentChat;
  List<ScanMessage> _messages = [];
  List<String> _suggestedQuestions = [];
  bool _isInitializing = false;
  bool _isGenerating = false;
  bool _isFetchingSuggestions = false;
  String? _ocrText;
  String? _error;
  
  StreamSubscription<String>? _streamSubscription;
  final _uuid = const Uuid();

  AiChatProvider({
    required AiChatRepository repo,
    required AiQuotaProvider quota,
    required ScanModel scan,
  })  : _repo = repo,
        _quota = quota,
        _scan = scan,
        _suggestedQuestions = List.from(scan.suggestedQuestions) {
    _init();
  }

  // --- Getters ---
  List<ScanMessage> get messages => List.unmodifiable(_messages);
  List<String> get suggestedQuestions => List.unmodifiable(_suggestedQuestions);
  ScanModel get scan => _scan;
  bool get isInitializing => _isInitializing;
  bool get isFetchingSuggestions => _isFetchingSuggestions;
  bool get isGenerating => _isGenerating;
  String? get error => _error;
  bool get hasMessages => _messages.isNotEmpty;

  // --- Initialization ---
  Future<void> _init() async {
    _isInitializing = true;
    _error = null;
    notifyListeners();

    try {
      _currentChat = await RetryUtils.withRetry(() => _repo.getOrCreateChatForScan(_scan.id));
      _messages = await RetryUtils.withRetry(() => _repo.getMessagesForChat(_currentChat!.id));
    } catch (e) {
      _error = 'Failed to load chat history: $e';
      SnackbarUtils.showError(null, _error!);
    } finally {
      _isInitializing = false;
      notifyListeners();
    }

    if (_suggestedQuestions.isEmpty || _ocrText == null) {
      _fetchSuggestions();
    }
  }

  Future<void> _fetchSuggestions() async {
    _isFetchingSuggestions = true;
    notifyListeners();

    try {
      if (_ocrText == null) {
        logger.logBlue('AiChatProvider: Fetching OCR text for scan ${_scan.id} to get suggestions');
        _ocrText = await RetryUtils.withRetry(() => _repo.fetchOcrTextForScan(_scan.id));
      }
      
      if (_ocrText != null && _ocrText!.trim().isNotEmpty && _suggestedQuestions.isEmpty) {
        logger.logBlue('AiChatProvider: Requesting suggestions from Edge Function...');
        _suggestedQuestions = await RetryUtils.withRetry(() => _repo.fetchSuggestedQuestions(_scan.id, _ocrText!));
        logger.logGreen('AiChatProvider: Successfully loaded ${_suggestedQuestions.length} suggestions');
      } else if (_ocrText == null || _ocrText!.trim().isEmpty) {
        logger.logYellow('AiChatProvider: OCR text is empty, cannot fetch suggestions yet.');
      }
    } catch (e) {
      logger.logRed('AiChatProvider: Error fetching suggestions: $e');
      // Ignore errors for suggestions so UI still loads
    } finally {
      _isFetchingSuggestions = false;
      notifyListeners();
    }
  }

  // --- Actions ---

  Future<void> sendMessage(String text) async {
    if (text.trim().isEmpty || _isGenerating || _currentChat == null) return;
    // The server enforces the limit; this just avoids a doomed round trip.
    if (_quota.isExhausted) return;

    final userContent = text.trim();
    
    // 1. Save user message to DB and add to local state
    try {
      final userMessage = await RetryUtils.withRetry(() => _repo.saveMessage(_currentChat!.id, 'user', userContent));
      _messages.add(userMessage);
    } catch (e) {
      _error = 'Failed to send message: $e';
      SnackbarUtils.showError(null, _error!);
      notifyListeners();
      return;
    }

    // 2. Add temporary Assistant message for loading state
    final tempAssistantId = _uuid.v4();
    _messages.add(ScanMessage(
      id: tempAssistantId,
      chatId: _currentChat!.id,
      role: 'assistant',
      content: '',
      createdAt: DateTime.now().toUtc(),
      isLoading: true,
    ));
    
    _isGenerating = true;
    _error = null;
    notifyListeners();

    // Prepare history format for the Edge Function
    final history = _messages
        .where((m) => !m.isLoading && m.id != tempAssistantId) // Exclude the temp one
        .map((m) => {'role': m.role, 'content': m.content})
        .toList();

    String currentResponseText = '';

    // Make sure we have OCR text
    if (_ocrText == null) {
      try {
        _ocrText = await RetryUtils.withRetry(() => _repo.fetchOcrTextForScan(_scan.id));
      } catch (e) {
        logger.logRed('AiChatProvider: Failed to fetch OCR text for chat: $e');
      }
    }

    try {
      _quota.markRequestSent();
      final stream = _repo.streamAiResponse(
        scanId: _scan.id,
        history: history,
        ocrText: _ocrText ?? '',
      );

      bool isHapticPlaying = false;

      _streamSubscription = stream.listen(
        (chunk) {
          currentResponseText += chunk;
          
          // Future-based lock for haptics to prevent platform channel queue build-up
          if (!isHapticPlaying) {
            isHapticPlaying = true;
            HapticFeedback.selectionClick().then((_) {
              // Add a small buffer after the haptic finishes before allowing the next one
              Future.delayed(const Duration(milliseconds: 80), () {
                isHapticPlaying = false;
              });
            }).catchError((_) {
              isHapticPlaying = false;
            });
          }
          
          // Update the temp message
          final index = _messages.indexWhere((m) => m.id == tempAssistantId);
          if (index != -1) {
            _messages[index] = _messages[index].copyWith(
              content: currentResponseText,
              isLoading: false, // Turn off loading indicator once first chunk arrives
            );
            notifyListeners();
          }
        },
        onError: (e) {
          _handleRequestError(e, 'Stream error');
          _finalizeGeneration(tempAssistantId, currentResponseText);
        },
        onDone: () {
          _finalizeGeneration(tempAssistantId, currentResponseText);
        },
      );
    } catch (e) {
      _handleRequestError(e, 'Failed to generate response');
      _finalizeGeneration(tempAssistantId, currentResponseText);
    }
  }

  /// A 429 is shown by the input lock, not an error snackbar. Any failure
  /// re-reads the quota, which also reflects the server's refund.
  void _handleRequestError(Object e, String message) {
    if (e is! QuotaExceededException) {
      _error = '$message: $e';
      SnackbarUtils.showError(null, _error!);
    }
    _quota.refresh();
  }

  /// Called when the stream completes, errors, or is manually stopped.
  Future<void> _finalizeGeneration(String tempId, String finalContent) async {
    _streamSubscription?.cancel();
    _streamSubscription = null;
    _isGenerating = false;

    if (finalContent.isNotEmpty && _currentChat != null) {
      try {
        // Save the generated content to DB
        final savedMessage = await RetryUtils.withRetry(() => _repo.saveMessage(_currentChat!.id, 'assistant', finalContent));
        
        // Replace temp message with the real one from DB
        final index = _messages.indexWhere((m) => m.id == tempId);
        if (index != -1) {
          _messages[index] = savedMessage;
        }
      } catch (e) {
        _error = 'Failed to save assistant message: $e';
        SnackbarUtils.showError(null, _error!);
      }
    } else if (finalContent.isEmpty) {
      // If it failed before generating anything, remove the empty bubble
      _messages.removeWhere((m) => m.id == tempId);
    }
    
    notifyListeners();
  }

  void stopGeneration() {
    if (_isGenerating && _streamSubscription != null) {
      // Cancelling the stream triggers `onDone` (if implemented that way) 
      // or we just manually call `_finalizeGeneration` here.
      // Usually, cancelling a StreamSubscription just stops listening. 
      // We must explicitly finalize to save the partial text.
      _streamSubscription!.cancel();
      _streamSubscription = null;
      
      final tempMessage = _messages.lastWhere((m) => m.role == 'assistant' && m.isLoading == false, orElse: () => _messages.last);
      _finalizeGeneration(tempMessage.id, tempMessage.content);
    }
  }

  Future<void> clearChat() async {
    if (_currentChat == null) return;
    
    try {
      await RetryUtils.withRetry(() => _repo.clearChat(_currentChat!.id));
      _messages.clear();
      notifyListeners();
    } catch (e) {
      _error = 'Failed to clear chat: $e';
      SnackbarUtils.showError(null, _error!);
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _streamSubscription?.cancel();
    super.dispose();
  }
}
