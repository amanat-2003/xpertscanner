# Plan: XpertScanner Multi-Improvement Batch

## Context
The user requested improvements across Settings, Scanner workflow, Share PDF, Finder tab, and Light mode. Each change is surgical — touching only the minimum files required.

---

## Root Causes & Fixes

### 1. Snackbar dark mode contrast (Settings)
**Root cause**: `showInfo()` in `snackbar_utils.dart` creates a `SnackBar` with no `backgroundColor` or `contentTextStyle`. Material3 picks `inverseSurface` as the default snackbar bg, which is **light** in dark mode — visually identical to the light-mode snackbar. Black text on a semi-white bubble is invisible on dark backgrounds.

**Fix**: Add `contentTextStyle` to `SnackBarThemeData` in both light and dark themes.

**File**: `lib/core/theme/app_theme.dart`
- Light (~line 177): add `contentTextStyle: const TextStyle(color: AppColors.textPrimary)`
- Dark (~line 313): add `contentTextStyle: const TextStyle(color: AppColors.darkTextPrimary)`

---

### 2. LinkedIn/GitHub buttons not opening (Settings)
**Root cause**: Android 11+ requires explicit `<queries>` in `AndroidManifest.xml` for HTTPS URLs. The current `queries` block only declares `text/plain`. `canLaunchUrl("https://...")` returns `false`, so `openExternalUrl()` silently does nothing.

**Fix A**: Add the https scheme to `AndroidManifest.xml` queries:
```xml
<intent>
  <action android:name="android.intent.action.VIEW" />
  <data android:scheme="https" />
</intent>
```

**Fix B**: Remove the `canLaunchUrl` gate in `share_app_utils.dart`, use try-catch instead:
```dart
static Future<bool> openExternalUrl(String url) async {
  try {
    return await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}
```

**Files**:
- `android/app/src/main/AndroidManifest.xml` (inside existing `<queries>` block, ~line 37)
- `lib/core/utils/share_app_utils.dart` (lines 36-42)

---

### 3. Developer section redesign (Settings)
**Current state**: Plain circular avatar, "Crafted by" text, two solid-colored buttons.

**Redesign approach** — keep the same file, replace the interior only:
- Slightly taller gradient card with improved padding
- Profile photo area: large `CircleAvatar` (radius 32) with gradient background + initials "AS", plus a subtle glow ring in accent color
- Name "Amanat Singh" in bold title style, subtitle "Flutter App Developer" in secondary color
- Two social buttons with **brand colors**:
  - LinkedIn: bg `Color(0xFF0077B5)` with white text + `Icons.work_outline_rounded`
  - GitHub: bg `isDark ? Color(0xFF30363D) : Color(0xFF24292E)` with white text + `Icons.code_rounded`
- Subtle "view portfolio" or no extra link — keep it clean

**File**: `lib/features/settings/widgets/developer_section.dart`

---

### 4. Edit scan discard leaves user stuck (Scanner)
**Root cause**: `ScanLoadingOverlay` uses `context.pushReplacement(RoutePaths.editScan)`. Nav stack = `[shell_route → edit-scan]`. On discard, `_navigateBack()` calls `context.go('/library')`. This **races** with the `discardScan()` rebuild (imagePaths cleared → Consumer rebuilds to empty state), and `context.go()` can fail or get eaten before firing.

**Fix**: Refactor into a single `_handleBack()` method:
1. Navigate (`context.pop()`) **BEFORE** `discardScan()` — no rebuild race, no empty-state flash.
2. Use `context.pop()` for new scans too (not `context.go('/library')`). Since edit-scan was pushed via `pushReplacement`, `pop()` correctly returns to whichever tab (Library or Finder) the user was on.

```dart
Future<void> _handleBack() async {
  final scanner = context.read<ScannerProvider>();
  
  if (scanner.isEditingExisting) {
    context.pop();
    return;
  }
  if (scanner.pageCount == 0) {
    context.pop();
    return;
  }
  final shouldDiscard = await DiscardConfirmationDialog.show(context);
  if (!shouldDiscard || !context.mounted) return;
  context.pop();           // Navigate first — avoids empty-state flash
  scanner.discardScan();   // Fire-and-forget cleanup
}
```

Update `PopScope.onPopInvokedWithResult` and the leading back button `onPressed` to call `_handleBack()`. Remove `_onWillPop()` and `_navigateBack()`.

**File**: `lib/features/scanner/views/edit_scan_page.dart` (lines 52-73, 200-223)

---

### 5. Share PDF button: show current quality (Scan Detail)
**Current**: Button label is simply "Share PDF". Quality is pre-selected inside the sheet but the button gives no indication.

**Fix**: Resolve `_qualityFromFilename(_currentScan.pdfFilename)` in `build()` and render a small quality subtitle below "Share PDF" on the button. Example: `"Share PDF  ·  High"` as two lines or a badge below.

```dart
// Inside the Share PDF button content:
Column(
  mainAxisSize: MainAxisSize.min,
  children: [
    Row(children: [Icon, SizedBox, Text('Share PDF')]),
    if (currentQuality != null)
      Text(currentQuality.label, style: TextStyle(fontSize: 11, color: accentColor.withOpacity(0.7))),
  ],
)
```

**File**: `lib/features/library/views/scan_detail_page.dart` (lines 285-302)

---

### 6. Finder: haptic feedback on long press
**Current**: `onLongPress` callbacks have no haptic. Haptic only fires later on sheet action taps.

**Fix**: Add `HapticFeedback.mediumImpact()` at the start of each `onLongPress` lambda.

**File**: `lib/features/finder/views/finder_tab.dart`
- Line 440: folder long press `_showFolderManagement`
- Line 466: gallery scan long press `ScanActions.showMoreSheet`
- Line 493: list folder long press `_showFolderManagement`
- Line 519: list scan long press `ScanActions.showMoreSheet`

---

### 7. Finder: UI not refreshing after move via MoveScanPage
**Current**: Drag-drop `_moveScanToFolder()` correctly calls `FinderProvider.loadFileSystem()`. But `MoveScanPage._move()` (move via the "Move" option in the more sheet) only calls `LibraryProvider.moveScan()` — it does NOT refresh the Finder UI.

**Finding**: The drag-drop path already works correctly (user's code change is right). The `MoveScanPage` path is still broken.

**Fix**: In `MoveScanPage._move()`, after the move succeeds, fire `FinderProvider.loadFileSystem()` (no need to await — just trigger and pop):
```dart
await context.read<LibraryProvider>().moveScan(widget.scan, _selectedFolder);
if (mounted) {
  context.read<FinderProvider>().loadFileSystem(); // refresh finder UI
  SnackbarUtils.showSuccess(context, 'Scan moved.');
  Navigator.pop(context);
}
```

**File**: `lib/features/finder/views/move_scan_page.dart` (lines 52-63)

---

### 8. Light mode: bottom sheets unreadable
**Root cause**: `glassLight = Color(0x26FFFFFF)` (white 15% opacity). The `BackdropFilter` blurs whatever content sits behind the sheet — dark scan images, thumbnails — and the 15% white tint is not enough to lighten it. Result: dark-ish blurred bg with black text → poor contrast.

**Fix**: Increase `glassLight` to 90% white opacity and switch `glassBorderLight` to a subtle dark border (visible on light backgrounds):
```dart
static const Color glassLight = Color(0xE6FFFFFF);       // white 90% — was 15%
static const Color glassBorderLight = Color(0x1A000000); // black 10% border
```
This applies uniformly to all `GlassContainer` usages (bottom sheets, nav bar, dialogs) — all improve in light mode.

**File**: `lib/core/theme/app_colors.dart` (lines 54, 56)

---

---

### 9. Icon replacement — Lucide Icons (user choice)
**Scope**: Replace all `Icons.*` (Material) usages with `LucideIcons.*` from the `lucide_icons` pub package.

**Steps**:
1. Add `lucide_icons: ^latest` to `pubspec.yaml` dependencies
2. Run `flutter pub get`
3. Global search-and-replace icon references across all `.dart` files

**Key Material → Lucide mappings** (to use during implementation):

| Material | Lucide |
|---|---|
| `Icons.edit_outlined` | `LucideIcons.pencil` |
| `Icons.delete_outline` / `_rounded` | `LucideIcons.trash2` |
| `Icons.folder_rounded` / `_outlined` | `LucideIcons.folder` |
| `Icons.share_outlined` | `LucideIcons.share2` |
| `Icons.save_alt_outlined` | `LucideIcons.download` |
| `Icons.arrow_back` / `_ios_new_rounded` | `LucideIcons.arrowLeft` |
| `Icons.chevron_right` / `_rounded` | `LucideIcons.chevronRight` |
| `Icons.more_vert_rounded` | `LucideIcons.ellipsisVertical` |
| `Icons.close` | `LucideIcons.x` |
| `Icons.add` / `Icons.add_a_photo_outlined` | `LucideIcons.plus` / `LucideIcons.camera` |
| `Icons.document_scanner_rounded` | `LucideIcons.scanLine` |
| `Icons.workspace_premium_outlined` | `LucideIcons.gem` |
| `Icons.person_outline_rounded` | `LucideIcons.user` |
| `Icons.logout_rounded` | `LucideIcons.logOut` |
| `Icons.dark_mode_outlined` | `LucideIcons.moon` |
| `Icons.light_mode_outlined` | `LucideIcons.sun` |
| `Icons.help_outline_rounded` | `LucideIcons.helpCircle` |
| `Icons.star_outline_rounded` | `LucideIcons.star` |
| `Icons.drive_file_rename_outline` | `LucideIcons.filePen` |
| `Icons.drive_file_move_outlined` | `LucideIcons.folderInput` |
| `Icons.lock_outline` | `LucideIcons.lock` |
| `Icons.draw_outlined` | `LucideIcons.penLine` |
| `Icons.print_outlined` | `LucideIcons.printer` |
| `Icons.home_outlined` | `LucideIcons.home` |
| `Icons.create_new_folder_outlined` | `LucideIcons.folderPlus` |
| `Icons.grid_view_rounded` | `LucideIcons.layoutGrid` |
| `Icons.view_list_rounded` | `LucideIcons.list` |
| `Icons.refresh` | `LucideIcons.refreshCw` |
| `Icons.code_rounded` | `LucideIcons.code2` |
| `Icons.work_outline_rounded` | `LucideIcons.briefcase` |
| `Icons.broken_image_outlined` | `LucideIcons.imageOff` |
| `Icons.broken_image_outlined` | `LucideIcons.imageOff` |
| `Icons.settings_outlined` | `LucideIcons.settings` |
| `Icons.camera_alt_outlined` | `LucideIcons.camera` |
| `Icons.info_outline` | `LucideIcons.info` |

**Note**: Some icons may not have direct Lucide equivalents — pick the closest semantic match. Import `package:lucide_icons/lucide_icons.dart` in each file that uses Lucide icons.

---

## Implementation Order
1. `pubspec.yaml` — add `lucide_icons` dependency
2. `app_colors.dart` — glass constants (no deps)
3. `app_theme.dart` — snackbar `contentTextStyle`
4. `AndroidManifest.xml` — add https query
5. `share_app_utils.dart` — remove `canLaunchUrl` gate
6. `developer_section.dart` — redesign
7. `edit_scan_page.dart` — back/discard fix
8. `scan_detail_page.dart` — quality label on Share PDF button
9. `finder_tab.dart` — haptic on long press
10. `move_scan_page.dart` — add `FinderProvider.loadFileSystem()` after move
11. All `.dart` files — replace `Icons.*` with `LucideIcons.*`

## Verification Checklist
- [ ] Dark mode: tap Subscription → snackbar has dark bg, white readable text
- [ ] LinkedIn/GitHub buttons open in browser on Android
- [ ] Scan → new scan → discard → user pops back to correct tab (Library or Finder), no empty-state flash
- [ ] Share PDF button shows current quality (e.g., "High") below the label
- [ ] Long press scan/folder in Finder → physical haptic feedback on device
- [ ] Move scan via "Move" action → Finder tab refreshes automatically, no manual refresh needed
- [ ] Light mode: all bottom sheets (scan options, folder management, rename, delete, discard) have clearly visible white background, readable text
