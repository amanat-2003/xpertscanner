import 'package:flutter/material.dart';
import 'package:lucide_icons/lucide_icons.dart';
import 'package:provider/provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/glass_container.dart';
import '../../../../core/widgets/bouncy_tap.dart';
import '../../providers/tutorial_provider.dart';

class OnboardingChecklistSliver extends StatefulWidget {
  const OnboardingChecklistSliver({super.key});

  @override
  State<OnboardingChecklistSliver> createState() => _OnboardingChecklistSliverState();
}

class _OnboardingChecklistSliverState extends State<OnboardingChecklistSliver> {
  bool _isExpanded = false;

  @override
  Widget build(BuildContext context) {
    return Consumer<TutorialProvider>(
      builder: (context, tutorial, child) {
        if (tutorial.isDismissed || tutorial.isAllCompleted) {
          return const SliverToBoxAdapter(child: SizedBox.shrink());
        }

        final isDark = Theme.of(context).brightness == Brightness.dark;
        final accentColor = isDark ? AppColors.accentBlue : AppColors.primary;
        final progress = tutorial.completedCount / 4;

        return SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: GlassContainer(
              borderRadius: BorderRadius.circular(20),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () {
                  setState(() {
                    _isExpanded = !_isExpanded;
                  });
                },
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Master XpertScanner',
                            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                          Row(
                            children: [
                              Icon(
                                _isExpanded ? LucideIcons.chevronUp : LucideIcons.chevronDown,
                                size: 20,
                                color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary,
                              ),
                              const SizedBox(width: 8),
                              IconButton(
                                icon: Icon(LucideIcons.x, size: 20, color: isDark ? AppColors.darkTextSecondary : AppColors.textSecondary),
                                onPressed: tutorial.dismissTutorial,
                                constraints: const BoxConstraints(),
                                padding: EdgeInsets.zero,
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: progress,
                                minHeight: 6,
                                backgroundColor: isDark ? Colors.white12 : Colors.black12,
                                valueColor: AlwaysStoppedAnimation<Color>(accentColor),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            '${tutorial.completedCount}/4',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ],
                      ),
                      AnimatedSize(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeInOut,
                        child: _isExpanded
                            ? Column(
                                children: [
                                  const SizedBox(height: 16),
                                  _ChecklistItem(
                                    title: 'Scan your first document',
                                    isCompleted: tutorial.hasScanned,
                                    isActive: tutorial.activeTask == TutorialTask.scan,
                                    onTap: () {
                                      if (!tutorial.hasScanned) tutorial.setActiveTask(TutorialTask.scan);
                                    },
                                  ),
                                  _ChecklistItem(
                                    title: 'Ask the AI a question',
                                    isCompleted: tutorial.hasAskedAi,
                                    isActive: tutorial.activeTask == TutorialTask.askAi,
                                    onTap: () {
                                      if (!tutorial.hasAskedAi) tutorial.setActiveTask(TutorialTask.askAi);
                                    },
                                  ),
                                  _ChecklistItem(
                                    title: 'Extract text (OCR)',
                                    isCompleted: tutorial.hasOcr,
                                    isActive: tutorial.activeTask == TutorialTask.ocr,
                                    onTap: () {
                                      if (!tutorial.hasOcr) tutorial.setActiveTask(TutorialTask.ocr);
                                    },
                                  ),
                                  _ChecklistItem(
                                    title: 'Lock a document with password',
                                    isCompleted: tutorial.hasSetPassword,
                                    isActive: tutorial.activeTask == TutorialTask.setPassword,
                                    onTap: () {
                                      if (!tutorial.hasSetPassword) tutorial.setActiveTask(TutorialTask.setPassword);
                                    },
                                  ),
                                ],
                              )
                            : const SizedBox(width: double.infinity, height: 0),
                      ),
                    ],
                  ),
                ),
              ),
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

  const _ChecklistItem({
    required this.title,
    required this.isCompleted,
    required this.isActive,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accentColor = isDark ? AppColors.accentBlue : AppColors.primary;
    
    return BouncyTap(
      onTap: isCompleted ? () {} : onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isActive 
            ? accentColor.withValues(alpha: 0.1) 
            : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: isActive 
            ? Border.all(color: accentColor.withValues(alpha: 0.5))
            : Border.all(color: Colors.transparent),
        ),
        child: Row(
          children: [
            Icon(
              isCompleted ? LucideIcons.checkCircle2 : LucideIcons.circle,
              color: isCompleted ? AppColors.success : (isActive ? accentColor : (isDark ? AppColors.darkTextHint : AppColors.textHint)),
              size: 20,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: isCompleted 
                      ? (isDark ? AppColors.darkTextHint : AppColors.textHint)
                      : (isDark ? AppColors.darkTextPrimary : AppColors.textPrimary),
                  decoration: isCompleted ? TextDecoration.lineThrough : null,
                  fontWeight: isActive ? FontWeight.w600 : FontWeight.normal,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
