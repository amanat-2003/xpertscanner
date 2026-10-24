import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons/lucide_icons.dart';

/// Replaces the chat input once the daily free limit is used up.
class AiQuotaLockedBanner extends StatefulWidget {
  /// When the counter resets, already converted to the user's local time.
  final DateTime resetsAtLocal;

  const AiQuotaLockedBanner({super.key, required this.resetsAtLocal});

  @override
  State<AiQuotaLockedBanner> createState() => _AiQuotaLockedBannerState();
}

class _AiQuotaLockedBannerState extends State<AiQuotaLockedBanner> {
  @override
  void initState() {
    super.initState();
    HapticFeedback.lightImpact();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final errorColor = Theme.of(context).colorScheme.error;
    final resetTime = DateFormat.jm().format(widget.resetsAtLocal);

    return ClipRRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.only(left: 16, right: 16, top: 12, bottom: 24),
          color: (isDark ? Colors.black : Colors.white).withValues(alpha: 0.7),
          child: SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: errorColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: errorColor.withValues(alpha: 0.25)),
              ),
              child: Row(
                children: [
                  Icon(LucideIcons.lock, color: errorColor),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Daily limit reached. Resets at $resetTime.',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
