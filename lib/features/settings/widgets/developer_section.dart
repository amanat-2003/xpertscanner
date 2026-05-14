import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/share_app_utils.dart';
import '../../../core/widgets/bouncy_tap.dart';

/// Footer card crediting the developer with external profile links.
class DeveloperSection extends StatelessWidget {
  const DeveloperSection({super.key});

  static const String _name = 'Amanat Singh';
  static const String _title = 'Full-Stack & AI Engineer';
  static const String _linkedIn = 'https://www.linkedin.com/in/amanat-coder/';
  static const String _github = 'https://github.com/amanat-2003';

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? AppColors.accentBlue : AppColors.primary;
    final cardBg = isDark ? AppColors.darkCard : Colors.white;
    final textPrimary = isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final textSecondary = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: accent.withValues(alpha: 0.2),
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: accent.withValues(alpha: isDark ? 0.1 : 0.08),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          children: [
            // ── Avatar + glow ring ──
            Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        accent.withValues(alpha: 0.25),
                        accent.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [accent, accent.withValues(alpha: 0.7)],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: accent.withValues(alpha: 0.4),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Center(
                    child: Text(
                      'AS',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // ── Name + title ──
            Text(
              _name,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: textPrimary,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _title,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: accent,
                letterSpacing: 0.2,
              ),
            ),

            const SizedBox(height: 6),

            // ── Stack tags ──
            Text(
              'AI · LLM/RAG · Flutter · React · Node.js · FastAPI',
              style: TextStyle(
                fontSize: 11,
                color: textSecondary,
                letterSpacing: 0.1,
              ),
              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 20),

            // ── Divider ──
            Divider(
              color: isDark ? AppColors.darkDivider : AppColors.divider,
              height: 1,
            ),

            const SizedBox(height: 20),

            // ── Social buttons ──
            Row(
              children: [
                Expanded(
                  child: _SocialButton(
                    icon: LucideIcons.linkedin,
                    label: 'LinkedIn',
                    url: _linkedIn,
                    bgColor: const Color(0xFF0077B5),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _SocialButton(
                    icon: LucideIcons.github,
                    label: 'GitHub',
                    url: _github,
                    bgColor: const Color(0xFF24292E),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SocialButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final String url;
  final Color bgColor;

  const _SocialButton({
    required this.icon,
    required this.label,
    required this.url,
    required this.bgColor,
  });

  @override
  Widget build(BuildContext context) {
    return BouncyTap(
      onTap: () => ShareAppUtils.openExternalUrl(url),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: Colors.white),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Colors.white,
                letterSpacing: 0.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
