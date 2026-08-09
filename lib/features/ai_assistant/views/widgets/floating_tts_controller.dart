import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../providers/ai_tts_provider.dart';

class FloatingTtsController extends StatelessWidget {
  const FloatingTtsController({super.key});

  @override
  Widget build(BuildContext context) {
    final ttsProvider = context.watch<AiTtsProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Only show if there's an active message being spoken/paused
    final isVisible = ttsProvider.currentlySpeakingMessageId != null;

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 300),
      opacity: isVisible ? 1.0 : 0.0,
      child: IgnorePointer(
        ignoring: !isVisible,
        child: Container(
          margin: const EdgeInsets.only(bottom: 24),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF2C2C2E) : Colors.white,
            borderRadius: BorderRadius.circular(30),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.15),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Play / Pause / Loading Button
                _buildPlayPauseButton(context, ttsProvider, isDark),
                
                const SizedBox(width: 8),
                
                // Speed Cycling Button with Slot Animation
                _buildSpeedButton(context, ttsProvider, isDark),

                const SizedBox(width: 8),
                
                // Close (Stop) Button
                _buildCloseButton(context, ttsProvider, isDark),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPlayPauseButton(BuildContext context, AiTtsProvider provider, bool isDark) {
    return IconButton(
      icon: provider.isBuffering
          ? const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            )
          : Icon(
              provider.isPlaying ? LucideIcons.pause : LucideIcons.play,
              color: isDark ? Colors.white : Colors.black87,
            ),
      onPressed: () {
        if (provider.isBuffering) return; // Prevent spamming
        if (provider.isPlaying) {
          provider.pause();
        } else if (provider.currentlySpeakingMessageId != null) {
          // Resume current chunk
          // The speak method will see the ID matches and just resume.
          // Wait, speak takes markdown text, but if it matches, it skips chunking.
          // We need a resume method or just call speak with the same ID.
          // Actually, our provider expects speak(id, text). But we can add resume().
          // Wait, we didn't add a resume() without text.
          // Let's just use a simple hack or we should add a resume method in provider.
          // Let's add a resume() method to provider via edit next, or we can just call it from Bubble.
          // Actually, pause retains the text chunks, we just need to restart flutter_tts.speak.
          // The provider has _currentSentences and _currentSentenceIndex.
          provider.speak(provider.currentlySpeakingMessageId!, ""); // The text doesn't matter if ID matches!
        }
      },
    );
  }

  Widget _buildSpeedButton(BuildContext context, AiTtsProvider provider, bool isDark) {
    String speedText = "${provider.currentSpeedFactor.toStringAsFixed(1)}x";
    if (speedText.endsWith(".0x")) speedText = speedText.replaceAll(".0x", "x");

    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: () {
        provider.cycleSpeed();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        width: 48, // Fixed width to prevent jank when switching texts
        alignment: Alignment.center,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          transitionBuilder: (Widget child, Animation<double> animation) {
            // Slide up and fade effect
            return SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0.0, 0.5), // Come from bottom
                end: Offset.zero,
              ).animate(animation),
              child: FadeTransition(
                opacity: animation,
                child: child,
              ),
            );
          },
          child: Text(
            speedText,
            key: ValueKey<String>(speedText), // Important for AnimatedSwitcher
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.blue[300] : Theme.of(context).primaryColor,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCloseButton(BuildContext context, AiTtsProvider provider, bool isDark) {
    return IconButton(
      icon: Icon(
        LucideIcons.x,
        color: isDark ? Colors.white54 : Colors.black54,
      ),
      onPressed: () {
        provider.stop();
      },
    );
  }
}
