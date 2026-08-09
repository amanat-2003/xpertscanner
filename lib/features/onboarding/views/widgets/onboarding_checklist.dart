import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/snackbar_utils.dart';
import '../../../../core/widgets/bouncy_tap.dart';
import '../../providers/tutorial_provider.dart';

class OnboardingChecklistSheet extends StatelessWidget {
  const OnboardingChecklistSheet({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<TutorialProvider>(
      builder: (context, tutorial, child) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final accentColor = isDark ? AppColors.accentBlue : AppColors.primary;
        final progress = tutorial.completedCount / 4;

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Master XpertScanner',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    IconButton(
                      icon: Icon(LucideIcons.x, size: 24, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                      onPressed: () {
                        tutorial.clearActiveTask();
                        Navigator.of(context).pop();
                      },
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: progress,
                          minHeight: 8,
                          backgroundColor: isDark ? Colors.white12 : Colors.black12,
                          valueColor: AlwaysStoppedAnimation<Color>(accentColor),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Text(
                      '${tutorial.completedCount}/4',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ],
                ),
                const SizedBox(height: 32),
                _ChecklistItem(
                  title: 'Scan your first document',
                  isCompleted: tutorial.hasScanned,
                  isActive: tutorial.activeTask == TutorialTask.scan,
                  onTap: () {
                    if (!tutorial.hasScanned) {
                      tutorial.setActiveTask(TutorialTask.scan);
                      Navigator.of(context).pop();
                    }
                  },
                ),
                _ChecklistItem(
                  title: 'Ask the AI a question',
                  isCompleted: tutorial.hasAskedAi,
                  isActive: tutorial.activeTask == TutorialTask.askAi,
                  isDisabled: !tutorial.hasScanned,
                  onTap: () {
                    if (!tutorial.hasAskedAi) {
                      tutorial.setActiveTask(TutorialTask.askAi);
                      Navigator.of(context).pop();
                    }
                  },
                ),
                _ChecklistItem(
                  title: 'Extract text (OCR)',
                  isCompleted: tutorial.hasOcr,
                  isActive: tutorial.activeTask == TutorialTask.ocr,
                  isDisabled: !tutorial.hasScanned,
                  onTap: () {
                    if (!tutorial.hasOcr) {
                      tutorial.setActiveTask(TutorialTask.ocr);
                      Navigator.of(context).pop();
                    }
                  },
                ),
                _ChecklistItem(
                  title: 'Lock a document with password',
                  isCompleted: tutorial.hasSetPassword,
                  isActive: tutorial.activeTask == TutorialTask.setPassword,
                  isDisabled: !tutorial.hasScanned,
                  onTap: () {
                    if (!tutorial.hasSetPassword) {
                      tutorial.setActiveTask(TutorialTask.setPassword);
                      Navigator.of(context).pop();
                    }
                  },
                ),
                const SizedBox(height: 8),
                Center(
                  child: TextButton(
                    onPressed: () {
                      tutorial.completeAllTasks();
                      Navigator.of(context).pop();
                      SnackbarUtils.showSuccess(context, 'Tutorial completed and dismissed!');
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                    ),
                    child: const Text('Skip Tutorial'),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ChecklistItem extends StatelessWidget {
  final String title;
  final bool isCompleted;
  final bool isActive;
  final VoidCallback onTap;
  final bool isDisabled;

  const _ChecklistItem({
    required this.title,
    required this.isCompleted,
    required this.isActive,
    required this.onTap,
    this.isDisabled = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accentColor = isDark ? AppColors.accentBlue : AppColors.primary;
    final Color textColor = isCompleted || isDisabled
        ? (isDark ? AppColors.darkTextHint : AppColors.textHint)
        : (isDark ? AppColors.darkTextPrimary : AppColors.textPrimary);
    
    return BouncyTap(
      onTap: isCompleted 
          ? () {} 
          : (isDisabled 
              ? () {
                  Navigator.of(context).pop();
                  SnackbarUtils.showInfo(context, 'Please complete the first scanning task to unlock this!');
                }
              : onTap),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        decoration: BoxDecoration(
          color: isActive 
            ? accentColor.withValues(alpha: 0.1) 
            : (isDark ? AppColors.darkCard : AppColors.surface),
          borderRadius: BorderRadius.circular(16),
          border: isActive 
            ? Border.all(color: accentColor.withValues(alpha: 0.5), width: 2)
            : Border.all(color: isDark ? AppColors.darkDivider : AppColors.divider),
        ),
        child: Row(
          children: [
            Icon(
              isDisabled 
                  ? LucideIcons.lock 
                  : (isCompleted ? LucideIcons.checkCircle2 : LucideIcons.circle),
              color: isCompleted ? AppColors.success : (isActive ? accentColor : (isDark ? AppColors.darkTextHint : AppColors.textHint)),
              size: 24,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: textColor,
                  decoration: isCompleted ? TextDecoration.lineThrough : null,
                  fontWeight: isActive ? FontWeight.w700 : FontWeight.w600,
                  fontSize: 15,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
