import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/pdf_generator.dart';
import '../../../../core/widgets/bouncy_tap.dart';

/// Bottom bar with a 4-stop quality slider (Smallest → Original) plus a
/// single "Save PDF" action. Replaces the old two-button bar so the user
/// can choose precisely how aggressively the PDF is compressed.
///
/// The chosen level is persisted in [SharedPreferences] so it sticks
/// across sessions.
class SaveOptionsBar extends StatefulWidget {
  final bool isLoading;
  final void Function(CompressionLevel level) onSave;

  const SaveOptionsBar({
    super.key,
    required this.isLoading,
    required this.onSave,
  });

  @override
  State<SaveOptionsBar> createState() => _SaveOptionsBarState();
}

class _SaveOptionsBarState extends State<SaveOptionsBar> {
  static const _prefsKey = 'pdf_compression_level';

  CompressionLevel _level = CompressionLevel.balanced;

  @override
  void initState() {
    super.initState();
    _restorePreference();
  }

  Future<void> _restorePreference() async {
    final prefs = await SharedPreferences.getInstance();
    final idx = prefs.getInt(_prefsKey);
    if (idx == null) return;
    final values = CompressionLevel.values;
    if (idx < 0 || idx >= values.length) return;
    if (mounted) setState(() => _level = values[idx]);
  }

  Future<void> _persistPreference() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefsKey, _level.index);
  }

  void _onSliderChanged(double value) {
    HapticFeedback.selectionClick();
    final next = CompressionLevel.values[value.round()];
    if (next == _level) return;
    setState(() => _level = next);
    _persistPreference();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? AppColors.accentBlue : AppColors.primary;
    final maxIndex = (CompressionLevel.values.length - 1).toDouble();

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.surface,
        border: Border(
          top: BorderSide(
            color: isDark ? AppColors.darkDivider : AppColors.divider,
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ── Caption ──
            Row(
              children: [
                const Icon(
                  Icons.tune_rounded,
                  size: 16,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: 8),
                Text(
                  'Save PDF quality as',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.textSecondary,
                  ),
                ),
                const Spacer(),
                Text(
                  _level.label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: accent,
                  ),
                ),
              ],
            ),

            // ── Slider ──
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: accent,
                inactiveTrackColor: accent.withValues(alpha: 0.18),
                thumbColor: accent,
                overlayColor: accent.withValues(alpha: 0.15),
                trackHeight: 4,
              ),
              child: Slider(
                value: _level.index.toDouble(),
                min: 0,
                max: maxIndex,
                divisions: CompressionLevel.values.length - 1,
                onChanged: widget.isLoading ? null : _onSliderChanged,
              ),
            ),

            // ── Stop labels ──
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: CompressionLevel.values.map((l) {
                  final selected = l == _level;
                  return Text(
                    l.label,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected
                          ? accent
                          : (isDark
                                ? AppColors.darkTextHint
                                : AppColors.textHint),
                    ),
                  );
                }).toList(),
              ),
            ),

            const SizedBox(height: 8),

            // ── Helper text ──
            Text(
              _level.description,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.35,
                color: isDark ? AppColors.darkTextHint : AppColors.textHint,
              ),
            ),

            const SizedBox(height: 12),

            // ── Save button ──
            BouncyTap(
              onTap: widget.isLoading
                  ? null
                  : () {
                      HapticFeedback.mediumImpact();
                      widget.onSave(_level);
                    },
              child: ElevatedButton.icon(
                onPressed: null,
                icon: const Icon(Icons.save_rounded, size: 18),
                label: const Text('Save PDF'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  backgroundColor: accent,
                  foregroundColor: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
