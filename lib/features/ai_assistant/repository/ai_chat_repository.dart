import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/constants/app_constants.dart';
import '../models/ai_quota.dart';
import '../models/scan_chat.dart';
import '../models/scan_message.dart';

/// Thrown when the edge function answers 429 (daily free limit reached).
class QuotaExceededException implements Exception {
  @override
  String toString() => 'Daily AI limit reached';
}

class AiChatRepository {
  final SupabaseClient _supabase;
  final http.Client _httpClient;

  AiChatRepository({
    required SupabaseClient supabase,
    http.Client? httpClient,
  })  : _supabase = supabase,
        _httpClient = httpClient ?? http.Client();

  /// Gets the existing chat for a scan, or creates a new one if it doesn't exist.
  Future<ScanChat> getOrCreateChatForScan(String scanId) async {
    final userId = _supabase.auth.currentSession?.user.id;
    if (userId == null) throw Exception('User not logged in');

    // Try to find an existing chat
    final existingChats = await _supabase
        .from('scan_chats')
        .select()
        .eq('scan_id', scanId)
        .eq('user_id', userId)
        .order('created_at', ascending: false)
        .limit(1);

    if (existingChats.isNotEmpty) {
      return ScanChat.fromJson(existingChats.first);
    }

    // Create a new chat
    final newChat = await _supabase.from('scan_chats').insert({
      'scan_id': scanId,
      'user_id': userId,
    }).select().single();

    return ScanChat.fromJson(newChat);
  }

  /// Fetches all messages for a specific chat.
  Future<List<ScanMessage>> getMessagesForChat(String chatId) async {
    final response = await _supabase
        .from('scan_messages')
        .select()
        .eq('chat_id', chatId)
        .order('created_at', ascending: true);

    return (response as List).map((json) => ScanMessage.fromJson(json)).toList();
  }

  /// Saves a message to the database.
  Future<ScanMessage> saveMessage(String chatId, String role, String content) async {
    final response = await _supabase.from('scan_messages').insert({
      'chat_id': chatId,
      'role': role,
      'content': content,
    }).select().single();

    return ScanMessage.fromJson(response);
  }

  /// Clears the chat history from the database.
  Future<void> clearChat(String chatId) async {
    await _supabase.from('scan_messages').delete().eq('chat_id', chatId);
  }

  /// Streams the AI response from the Edge Function.
  /// Streams the AI response for a chat.
  Stream<String> streamAiResponse({
    required String scanId,
    required List<Map<String, dynamic>> history,
    required String ocrText,
  }) async* {
    final session = _supabase.auth.currentSession;
    if (session == null) throw Exception('User not logged in');

    final functionUrl = Uri.parse('${_supabase.rest.url.replaceAll('/rest/v1', '')}/functions/v1/ai-assistant-v2');
    
    final request = http.Request('POST', functionUrl)
      ..headers.addAll({
        'Authorization': 'Bearer ${session.accessToken}',
        'Content-Type': 'application/json',
      })
      ..body = jsonEncode({
        'mode': 'chat',
        'scanId': scanId,
        'history': history,
        'ocrText': ocrText,
      });

    final response = await _httpClient.send(request);

    if (response.statusCode == 429) throw QuotaExceededException();
    if (response.statusCode != 200) {
      final errorBody = await response.stream.bytesToString();
      throw Exception('Failed to get AI response: $errorBody');
    }

    // Stream the raw response chunks
    await for (final chunk in response.stream.transform(utf8.decoder)) {
      yield chunk;
    }
  }

  /// Fetches suggested questions from the AI based on OCR text, and saves them to the DB.
  Future<List<String>> fetchSuggestedQuestions(String scanId, String ocrText) async {
    final session = _supabase.auth.currentSession;
    if (session == null) throw Exception('User not logged in');

    final functionUrl = Uri.parse('${_supabase.rest.url.replaceAll('/rest/v1', '')}/functions/v1/ai-assistant-v2');
    
    final request = http.Request('POST', functionUrl)
      ..headers.addAll({
        'Authorization': 'Bearer ${session.accessToken}',
        'Content-Type': 'application/json',
      })
      ..body = jsonEncode({
        'mode': 'suggest',
        'ocrText': ocrText,
      });

    final response = await _httpClient.send(request);
    if (response.statusCode != 200) {
      final errorBody = await response.stream.bytesToString();
      throw Exception('Failed to fetch suggestions: $errorBody');
    }

    final responseString = await response.stream.bytesToString();
    final List<dynamic> jsonList = jsonDecode(responseString);
    final List<String> suggestions = jsonList.map((e) => e.toString()).toList();

    // Save to the scans table
    await _supabase
        .from('scans')
        .update({'suggested_questions': suggestions})
        .eq('id', scanId);

    return suggestions;
  }

  /// Reads the current user's daily AI usage from their `users` row.
  Future<AiQuota> fetchQuota() async {
    final userId = _supabase.auth.currentSession?.user.id;
    if (userId == null) throw Exception('User not logged in');

    final row = await _supabase
        .from(AppConstants.usersTable)
        .select('free_ai_requests_used_today, free_ai_last_reset_date')
        .eq('user_id', userId)
        .single();

    return AiQuota.fromJson(row);
  }

  /// Fetches the full OCR text for a scan from the scan_pages table.
  Future<String> fetchOcrTextForScan(String scanId) async {
    final response = await _supabase
        .from('scan_pages')
        .select('ocr_text')
        .eq('scan_id', scanId)
        .order('image_name', ascending: true);

    return (response as List).map((row) => row['ocr_text'] as String).join('\n\n');
  }
}
