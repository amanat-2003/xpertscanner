---
name: flutter-add-tutorial-task
description: Guide for AI agents on how to add a new task to the gamified Quest Badge / Tutorial engine in XpertScanner. Use this when the user asks to "add a new tutorial task", "gamify a new feature", or "add a checklist item".
---

# Adding a Tutorial Task in XpertScanner

The XpertScanner gamification engine consists of a persistent Quest Badge in the App Bar and a modal bottom sheet checklist. When requested to add a new tutorial task, follow these exact 4 steps:

## Step 1: Update the State (`lib/features/onboarding/providers/tutorial_provider.dart`)
1. Add the new task to the `TutorialTask` enum (e.g., `TutorialTask.createFolder`).
2. Add a new `SharedPreferences` string key (e.g., `static const String _kTaskCreateFolder = 'tutorial_task_create_folder';`).
3. Add a boolean tracker `bool _hasCreatedFolder = false;` and its getter.
4. Update `loadState()` to read from `prefs` and assign to the boolean.
5. Update `markTaskCompleted()` to write to `prefs` and update the boolean.
6. Update `resetTutorial()` to remove the key from `prefs` and reset the boolean.
7. Update `completedCount` to include the new boolean.
8. Update the denominator in `isAllCompleted` (e.g., change `completedCount == 4` to `completedCount == 5`).

## Step 2: Update the Checklist UI (`lib/features/onboarding/views/widgets/onboarding_checklist.dart`)
1. Increment the hardcoded total in the progress bar text (e.g., change `'${tutorial.completedCount}/4'` to `'/5'`).
2. Add a new `_ChecklistItem` to the `Column`.
3. Set `title`, `isCompleted`, and `isActive` appropriately.
4. **Sequential Unlocking (Optional but Recommended):** If the task requires scans to exist, pass `isDisabled: !tutorial.hasScanned`.
5. Inside the `onTap`, implement the task activation and immediately pop the modal:
```dart
  onTap: () {
    if (!tutorial.hasNewTask) {
      tutorial.setActiveTask(TutorialTask.newTask);
      Navigator.of(context).pop();
    }
  }
```

## Step 3: Wrap the Target UI (`TutorialHighlight`)
1. Locate the exact button or tile the user must interact with to complete the task.
2. Wrap it in a `TutorialHighlight` widget.
3. Pass `targetTask: TutorialTask.newTask` and a short `tooltipMessage`.
4. Inside the target widget's `onPressed` or `onTap` callback, ensure you permanently complete the task:
```dart
context.read<TutorialProvider>().markTaskCompleted(TutorialTask.newTask);
```

## Step 4: Handle Auto-Scrolling for Hidden Options
If the target UI element is located deep inside a `Scrollable` (like at the bottom of a `ListView` or `BottomSheet`), the tooltip package will instantly abort rendering because the widget is not visible on the screen. 
To fix this, you must add an auto-scroll mechanism to the target `Scrollable`'s parent widget:
```dart
// Example implementation in a build method
final tutorial = context.read<TutorialProvider>();
if (tutorial.activeTask == TutorialTask.newTask && scrollController != null) {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (scrollController!.hasClients) {
      scrollController!.animateTo(
        scrollController!.position.maxScrollExtent, // Or a specific offset
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeOut,
      );
    }
  });
}
```
This ensures the screen physically scrolls the targeted widget into view so the pulsing animation and tooltip can successfully trigger.
