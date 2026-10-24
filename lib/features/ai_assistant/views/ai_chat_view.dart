import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../library/models/scan_model.dart';
import '../providers/ai_chat_provider.dart';
import '../providers/ai_quota_provider.dart';
import '../providers/ai_tts_provider.dart';
import '../repository/ai_chat_repository.dart';
import 'widgets/ai_chat_bubble.dart';
import 'widgets/floating_tts_controller.dart';
import 'widgets/ai_chat_empty_state.dart';
import 'widgets/ai_chat_input.dart';
import 'widgets/ai_quota_chip.dart';
import 'widgets/ai_quota_locked_banner.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AiChatView extends StatelessWidget {
  final ScanModel scan;

  const AiChatView({super.key, required this.scan});

  @override
  Widget build(BuildContext context) {
    final repo = AiChatRepository(supabase: Supabase.instance.client);
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AiQuotaProvider(repo)),
        ChangeNotifierProvider(
          create: (ctx) => AiChatProvider(
            repo: repo,
            quota: ctx.read<AiQuotaProvider>(),
            scan: scan,
          ),
        ),
      ],
      child: const _AiChatContent(),
    );
  }
}

class _AiChatContent extends StatefulWidget {
  const _AiChatContent();

  @override
  State<_AiChatContent> createState() => _AiChatContentState();
}

class _AiChatContentState extends State<_AiChatContent> {
  final ScrollController _scrollController = ScrollController();
  bool _showScrollToBottom = false;
  late final AiTtsProvider _ttsProvider;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_scrollListener);
    _ttsProvider = context.read<AiTtsProvider>();
  }

  @override
  void dispose() {
    // Stop any ongoing speech when leaving the chat
    _ttsProvider.stop();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollListener() {
    if (!_scrollController.hasClients) return;
    
    final maxScroll = _scrollController.position.maxScrollExtent;
    final currentScroll = _scrollController.offset;
    
    // If user scrolled up by more than 100 pixels, show the button
    final shouldShow = maxScroll - currentScroll > 100;
    if (shouldShow != _showScrollToBottom) {
      setState(() => _showScrollToBottom = shouldShow);
    }
  }

  void _scrollToBottom() {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      _scrollController.position.maxScrollExtent,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AiChatProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Auto-scroll when new chunks arrive, if we are near the bottom
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients && provider.isGenerating && !_showScrollToBottom) {
        _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
      }
    });

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF121212) : const Color(0xFFF8F9FA),
      extendBodyBehindAppBar: true,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(kToolbarHeight),
        child: ClipRRect(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: AppBar(
              backgroundColor: (isDark ? Colors.black : Colors.white).withValues(alpha: 0.7),
              elevation: 0,
              title: const Text(
                'AI Assistant',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              centerTitle: true,
              actions: [
                // Rebuilds only the chip when the count changes.
                Consumer<AiQuotaProvider>(
                  builder: (_, quota, _) => quota.isLoaded
                      ? AiQuotaChip(remaining: quota.remaining)
                      : const SizedBox.shrink(),
                ),
                if (provider.hasMessages)
                  IconButton(
                    icon: const Icon(LucideIcons.trash2),
                    onPressed: () => _showClearDialog(context, provider),
                  ),
                const SizedBox(width: 8),
              ],
            ),
          ),
        ),
      ),
      body: Stack(
        children: [
          _buildBody(provider),
          
          if (_showScrollToBottom)
            Positioned(
              bottom: 160, // Above the input area
              right: 16,
              child: FloatingActionButton(
                mini: true,
                onPressed: _scrollToBottom,
                child: const Icon(LucideIcons.arrowDown),
              ),
            ),
            
          Align(
            alignment: Alignment.bottomCenter,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const FloatingTtsController(),
                Consumer<AiQuotaProvider>(
                  // Keep the input (and its stop button) while the last
                  // allowed reply is still streaming.
                  builder: (_, quota, _) => quota.isExhausted && !provider.isGenerating
                      ? AiQuotaLockedBanner(resetsAtLocal: quota.nextResetLocal)
                      : AiChatInput(
                          isGenerating: provider.isGenerating,
                          onSend: (text) {
                            provider.sendMessage(text);
                            Future.delayed(const Duration(milliseconds: 100), _scrollToBottom);
                          },
                          onStop: provider.stopGeneration,
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(AiChatProvider provider) {
    if (provider.isInitializing) {
      return const Center(child: CircularProgressIndicator());
    }

    if (provider.error != null && !provider.hasMessages) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(LucideIcons.alertTriangle, size: 48, color: Colors.red),
            const SizedBox(height: 16),
            Text(provider.error!, textAlign: TextAlign.center),
          ],
        ),
      );
    }

    if (!provider.hasMessages) {
      // Empty state with context pill
      // Since AiChatProvider was initialized with the scan, we can use it to pass page count
      return AiChatEmptyState(
        pageCount: provider.scan.noOfPages,
        suggestedQuestions: provider.suggestedQuestions,
        isFetchingSuggestions: provider.isFetchingSuggestions,
        isLocked: context.watch<AiQuotaProvider>().isExhausted,
        onQuestionTap: (question) {
          provider.sendMessage(question);
          Future.delayed(const Duration(milliseconds: 100), _scrollToBottom);
        },
      );
    }

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.only(
        top: kToolbarHeight + 24,
        bottom: 160, // Space for the input area
      ),
      itemCount: provider.messages.length,
      itemBuilder: (context, index) {
        return AiChatBubble(message: provider.messages[index]);
      },
    );
  }

  void _showClearDialog(BuildContext context, AiChatProvider provider) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear Chat?'),
        content: const Text('This will delete all messages in this conversation.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              provider.clearChat();
              Navigator.of(ctx).pop();
            },
            child: const Text('Clear', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}
