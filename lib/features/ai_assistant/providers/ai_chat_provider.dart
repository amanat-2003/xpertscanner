import 'dart:async';
import 'package:flutter/material.dart';
import '../models/scan_chat.dart';
import '../models/scan_message.dart';
import '../repository/ai_chat_repository.dart';
import '../../library/models/scan_model.dart';
import 'package:uuid/uuid.dart';

class AiChatProvider extends ChangeNotifier {
  final AiChatRepository _repo;
  final ScanModel _scan;
  
  ScanChat? _currentChat;
  List<ScanMessage> _messages = [];
  bool _isInitializing = false;
  bool _isGenerating = false;
  String? _error;
  
  StreamSubscription<String>? _streamSubscription;
  final _uuid = const Uuid();

  AiChatProvider({
    required AiChatRepository repo,
    required ScanModel scan,
  })  : _repo = repo,
        _scan = scan {
    _init();
  }

  // --- Getters ---
  List<ScanMessage> get messages => List.unmodifiable(_messages);
  List<String> get suggestedQuestions => _scan.suggestedQuestions;
  ScanModel get scan => _scan;
  bool get isInitializing => _isInitializing;
  bool get isGenerating => _isGenerating;
  String? get error => _error;
  bool get hasMessages => _messages.isNotEmpty;

  // --- Initialization ---
  Future<void> _init() async {
    _isInitializing = true;
    _error = null;
    notifyListeners();

    try {
      _currentChat = await _repo.getOrCreateChatForScan(_scan.id);
      _messages = await _repo.getMessagesForChat(_currentChat!.id);
    } catch (e) {
      _error = 'Failed to load chat history: $e';
    } finally {
      _isInitializing = false;
      notifyListeners();
    }
  }

  // --- Actions ---

  Future<void> sendMessage(String text) async {
    if (text.trim().isEmpty || _isGenerating || _currentChat == null) return;

    final userContent = text.trim();
    
    // 1. Save user message to DB and add to local state
    try {
      final userMessage = await _repo.saveMessage(_currentChat!.id, 'user', userContent);
      _messages.add(userMessage);
    } catch (e) {
      _error = 'Failed to send message: $e';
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

    try {
      final stream = _repo.streamAiResponse(
        scanId: _scan.id,
        history: history,
      );

      _streamSubscription = stream.listen(
        (chunk) {
          currentResponseText += chunk;
          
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
          _error = 'Stream error: $e';
          _finalizeGeneration(tempAssistantId, currentResponseText);
        },
        onDone: () {
          _finalizeGeneration(tempAssistantId, currentResponseText);
        },
      );
    } catch (e) {
      _error = 'Failed to generate response: $e';
      _finalizeGeneration(tempAssistantId, currentResponseText);
    }
  }

  /// Called when the stream completes, errors, or is manually stopped.
  Future<void> _finalizeGeneration(String tempId, String finalContent) async {
    _streamSubscription?.cancel();
    _streamSubscription = null;
    _isGenerating = false;

    if (finalContent.isNotEmpty && _currentChat != null) {
      try {
        // Save the generated content to DB
        final savedMessage = await _repo.saveMessage(_currentChat!.id, 'assistant', finalContent);
        
        // Replace temp message with the real one from DB
        final index = _messages.indexWhere((m) => m.id == tempId);
        if (index != -1) {
          _messages[index] = savedMessage;
        }
      } catch (e) {
        _error = 'Failed to save assistant message: $e';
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
      await _repo.clearChat(_currentChat!.id);
      _messages.clear();
      notifyListeners();
    } catch (e) {
      _error = 'Failed to clear chat: $e';
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _streamSubscription?.cancel();
    super.dispose();
  }
}
