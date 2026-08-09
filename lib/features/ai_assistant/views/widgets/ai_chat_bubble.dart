import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:share_plus/share_plus.dart';
import 'package:provider/provider.dart';
import '../../models/scan_message.dart';
import '../../providers/ai_tts_provider.dart';

class AiChatBubble extends StatelessWidget {
  final ScanMessage message;

  const AiChatBubble({
    super.key,
    required this.message,
  });

  bool get isUser => message.role == 'user';

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ttsProvider = context.watch<AiTtsProvider>();
    final isSpeaking = ttsProvider.currentlySpeakingMessageId == message.id;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 16.0),
      child: Column(
        crossAxisAlignment: isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (!isUser) ...[
                CircleAvatar(
                  backgroundColor: isDark 
                      ? Colors.blue[400]!.withValues(alpha: 0.2)
                      : Theme.of(context).primaryColor.withValues(alpha: 0.2),
                  radius: 14,
                  child: Icon(
                    LucideIcons.sparkles,
                    size: 16,
                    color: isDark ? Colors.blue[400] : Theme.of(context).primaryColor,
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: isUser
                        ? (isDark ? Colors.blue[700] : Theme.of(context).primaryColor)
                        : (isDark ? Colors.grey[800] : Colors.grey[200]),
                    borderRadius: BorderRadius.circular(20).copyWith(
                      bottomRight: isUser ? const Radius.circular(4) : null,
                      bottomLeft: !isUser ? const Radius.circular(4) : null,
                    ),
                  ),
                  child: message.isLoading && message.content.isEmpty
                      ? _buildLoadingIndicator(isDark)
                      : _buildMessageContent(context, isDark),
                ),
              ),
            ],
          ),
          if (!isUser && message.content.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 36, top: 4),
              child: Row(
                children: [
                  _ActionButton(
                    icon: LucideIcons.copy,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      Clipboard.setData(ClipboardData(text: message.content));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Copied to clipboard')),
                      );
                    },
                  ),
                  _ActionButton(
                    icon: LucideIcons.share,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      Share.share(message.content);
                    },
                  ),
                  _ActionButton(
                    icon: isSpeaking ? LucideIcons.square : LucideIcons.volume2,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      if (isSpeaking) {
                        ttsProvider.stop();
                      } else {
                        ttsProvider.speak(message.id, message.content);
                      }
                    },
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildLoadingIndicator(bool isDark) {
    return SizedBox(
      height: 24,
      width: 40,
      child: Center(
        child: Text(
          '...',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: isDark ? Colors.white54 : Colors.black54,
            height: 0.5,
          ),
        ),
      ),
    );
  }

  Widget _buildMessageContent(BuildContext context, bool isDark) {
    if (isUser) {
      return Text(
        message.content,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 16,
        ),
      );
    } else {
      return MarkdownBody(
        data: message.isLoading ? '${message.content} ▌' : message.content, // Blinking cursor effect during stream
        selectable: true,
        styleSheet: MarkdownStyleSheet(
          p: TextStyle(
            color: isDark ? Colors.white : Colors.black87,
            fontSize: 16,
          ),
        ),
      );
    }
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _ActionButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Icon(
          icon,
          size: 16,
          color: Theme.of(context).textTheme.bodySmall?.color,
        ),
      ),
    );
  }
}
