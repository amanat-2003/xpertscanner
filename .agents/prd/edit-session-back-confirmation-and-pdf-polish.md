# Edit Session back-confirmation and PDF polish

## Problem Statement

Today, five separate frustrations bite users around the **Edit Session** and the PDF flows:

1. **Shared PDFs arrive with an internal-looking filename.** When the user picks "Share PDF" anywhere, the recipient sees something like `1719456_compressed_high.pdf` instead of the friendly Scan name. The "Save PDF to Device" flow already sanitises the filename for the OS save dialog, but Share PDF does not — the two paths look inconsistent.

2. **Scan Detail's app bar disappears against the page image.** The page is `extendBodyBehindAppBar: true` with a transparent `AppBar`, so when the body shows a mostly-white scanned page in dark mode (or a mostly-black one in light mode), the back arrow, scan name, and more-menu icon vanish against the matching-colour image.

3. **Library/Finder thumbnails go stale after a first-page delete.** Only `thumb_000.jpg` is generated per scan (`AppConstants.thumbnailsPerScan = 1`). After deleting page 0 during an Edit Session, the on-disk thumbnail still shows the now-deleted page, the in-memory `LibraryProvider` model isn't synced, and the staleness even survives an app restart — the user said "I have tried restarting app also, but old thumbnail still exists".

4. **Hitting Back during an Edit Session silently discards some changes and keeps others, with no warning.** Per-page deletes are persisted immediately (file deleted, Supabase `pageNamesInOrder` updated), but rename, folder move, and added pages are dropped without confirmation. The PDF and thumbnail are never regenerated, so they diverge from the database state. The user has no way to recover the lost intent and no obvious indication that anything was destructive.

5. **The PDF generation overlay doesn't tell the user which quality is being used.** During a multi-second Min compression vs an instant Max copy, the only visible difference today is the duration of the wait.

Adjacent latent bug discovered during exploration: adding new pages during an **Edit Session** has been silently broken — `_prepareSaveWorkspace(isEdit=true)` collects basenames but doesn't move the staging-area files into the scan directory, so the PDF generation step then tries to read non-existent paths.

## Solution

Five paired user-facing changes plus three sub-fixes that fall out:

1. **Files arrive at the recipient with the Scan's name.** The Share PDF Flow now copies the resolved PDF to a temp file named `<sanitisedScanName>.pdf` (using the existing `PdfExportFlow.sanitizeFilenameForSave` helper) before invoking the system share sheet, matching what Save PDF to Device already does. The on-disk basename in `<scanDir>/pdf/` and the `pdf_filename` column stay unchanged — that suffix is load-bearing for `PdfExportFlow.qualityFromFilename`.

2. **The Scan Detail app bar stays readable on every page background.** The `AppBar` is wrapped in a `BackdropFilter` blur scrim using the `GlassContainer` aesthetic already shared by bottom sheets and the PDF Generation Overlay. The `extendBodyBehindAppBar: true` edge-to-edge feel is preserved.

3. **Library/Finder thumbnails reflect Edit Session deletes immediately and across restarts.** `ScannerProvider.removePage` / `removePages` regenerate `thumb_000.jpg` inline after each delete (matching the existing inline DB update) and sync `LibraryProvider`'s in-memory model. The thumbnail file on disk therefore stays in lock-step with the Supabase row through a force-quit / crash / battery-death.

4. **Hitting Back during an Edit Session with uncommitted changes opens a Save / Discard / Cancel chooser.** The new `EditSessionConfirmSheet`:
    - **Save** runs the existing Save PDF Flow at the slider's current quality.
    - **Discard** runs the new **Discard with Deletions** branch — reverts rename + folder + added pages; if any deletions occurred during the session, regenerates the PDF and thumbnail at the Scan's existing PDF Quality (from the existing `pdfFilename`, fall back High), under the original name and folder; syncs `LibraryProvider`.
    - **Cancel** closes the sheet and leaves the user on the Edit Scan page.
   The asymmetric discard semantic is documented in ADR 0002 so a future reader doesn't try to "fix" it.

5. **The PDF Generation Overlay shows a tinted chip with the current PDF Quality.** A static chip mirroring `PdfQualitySlider`'s active-quality badge, plumbed from both call sites (`EditScanPage._saveScan` and `PdfExportFlow.prepare`). `PdfQuality.max` renders as `"Max (Original)"`.

Sub-fixes folded in:

- **`SaveOptionsBar` initial quality.** Defaults to the Scan's existing PDF Quality when in edit-existing mode (mirrors `_ShareQualitySheet.initialQuality`), falling back to High for new scans. Without this, Save PDF silently upgrades a Min Scan to High when the user doesn't touch the slider.
- **Adding pages during an Edit Session is fixed.** `_prepareSaveWorkspace` is unified across edit/new modes to walk `_imagePaths` and move any path under `tempScannedImagesDir` into the scan directory before assembly.
- **CONTEXT.md gains the new terms** **Edit Session** and **Discard with Deletions**, plus a refined **Share PDF Flow** that captures the egress-sanitisation behaviour.

## User Stories

1. As a user sharing a Scan, I want the shared file to carry the Scan's name, so that recipients see "Tax Receipt 2026.pdf" not "1719456_compressed_high.pdf".
2. As a user sharing a Scan whose name contains illegal filename characters (slashes, colons, control chars), I want the share to still work with a sanitised filename, so that I don't have to rename the Scan first.
3. As a user sharing a Scan whose name is empty after sanitisation (e.g. all dots/spaces), I want the share filename to fall back to "Scan.pdf", so that the recipient always gets a valid filename.
4. As a user viewing a Scan with a mostly-white page in dark mode, I want the back arrow, scan name, and more-menu icon to remain readable, so that I can navigate without squinting or guessing where to tap.
5. As a user viewing a Scan with a mostly-black page in light mode, I want the same controls to remain readable for the same reason.
6. As a user, I want the readable app bar to keep the edge-to-edge feel of the rest of the app, so that the visual polish doesn't regress.
7. As a user who's deleted the first page of an existing Scan, I want the Library tab thumbnail to reflect the new first page within a couple of seconds, so that the gallery looks correct without me hunting for a refresh button.
8. As a user who's deleted the first page and then quit/crashed the app before backing out, I want the thumbnail on next launch to still show the correct page, so that the bug doesn't survive a restart.
9. As a user editing an existing Scan, when I rename it and tap Back, I want a confirmation that I might lose my rename, so that I don't quietly throw away my intent.
10. As a user editing an existing Scan, when I move it to a different folder and tap Back, I want the same confirmation, so that the move is committed deliberately.
11. As a user editing an existing Scan, when I add new pages and tap Back, I want a confirmation, so that I don't unintentionally lose the new pages OR commit them by accident.
12. As a user editing an existing Scan, when I delete pages and tap Back, I want a confirmation, so that I'm reminded the delete is irreversible and the Scan will be updated either way.
13. As a user who's mixed multiple changes (rename + add + delete) during an Edit Session and taps Back, I want a single dialog that lets me Save all of them, Discard the reversible ones (keeping the deletions), or Cancel, so that I don't have to undo each change individually.
14. As a user, when I tap Discard in that dialog, I want any added pages I scanned during this Edit Session to be cleaned up from the device, so that I don't leak storage.
15. As a user, when I tap Discard with no deletions in the session, I want no PDF regeneration to happen, so that the action is fast.
16. As a user, when I tap Discard with deletions, I want the PDF and thumbnail regenerated automatically at the Scan's existing PDF Quality, so that what I see on disk matches what's in the database without me having to think about it.
17. As a user who explored the quality slider during an Edit Session but didn't click Save, I want my exploratory slider movement ignored if I then Discard, so that I don't accidentally re-encode my Scan at a quality I never committed to.
18. As a user who opens "Edit Scan" on a Scan currently saved at Min quality, I want the slider to start at Min, not High, so that Save preserves the Scan's quality unless I change it.
19. As a user who's added new pages to an existing Scan via Edit Session and tapped Save, I want Save PDF to actually include those pages in the resulting PDF, so that the feature isn't broken (today the new pages silently drop on save).
20. As a user, when I tap Cancel in the Edit Session back dialog, I want to stay on the Edit Scan page with my in-progress changes untouched, so that I can keep editing.
21. As a user, when I tap Back during an Edit Session with no changes, I want no dialog at all, so that "back" feels light and immediate.
22. As a user watching the PDF Generation Overlay, I want to see a chip indicating which PDF Quality this run is using, so that I can tell at a glance whether the Scan is being re-encoded at Min, Low, High, or Max (Original).
23. As a user, when PDF generation is happening at Max quality, I want the chip to say "Max (Original)", so that I can tell my Scan isn't being recompressed.
24. As a user reading the overlay, I want the quality chip to remain static while compression progress updates, so that the chip reads as "configuration" rather than "progress".

## Implementation Decisions

### Domain language

- New term in `.agents/CONTEXT.md`: **Edit Session** — the in-place editing of an existing Scan on the Edit Scan page; deletes during a session are immediate-persist, all other changes are deferred until commit.
- New term: **Discard with Deletions** — the partial-save branch of the back-press confirmation when deletes have occurred during a session. Slider value is ignored on this path; quality comes from the existing `pdfFilename`.
- **Share PDF Flow** definition refined: the PDF is exposed to the system share sheet under a sanitised filename derived from the Scan's name, not under its on-disk basename.

### PDF egress sanitisation (Issue 1)

- **No schema change.** The on-disk basename `<timestamp>_<quality>.pdf` and the `scans.pdf_filename` column stay as-is — the suffix is the only way `PdfExportFlow.qualityFromFilename` can derive the PDF Quality without adding a `pdf_quality` column and migrating.
- **`ScanActions.sharePdf`** is the only sanitisation seam. After `PdfExportFlow.prepare` returns a path, copy the file to a process-temp directory under `<sanitisedScanName>.pdf`, hand that path to `Share.shareXFiles`, and clean the temp file up (best-effort) after the share returns or errors.
- **Reuse** `PdfExportFlow.sanitizeFilenameForSave` verbatim — it already has full test coverage for unicode, illegal chars, control chars, empty-after-sanitisation, and the 200-codepoint cap.

### Scan Detail glass-scrim app bar (Issue 2)

- Wrap the existing `AppBar` in `PreferredSize` + `ClipRect` + `BackdropFilter(ImageFilter.blur(sigmaX: 20, sigmaY: 20))`.
- AppBar `backgroundColor` becomes a low-opacity tint of the theme surface (e.g. ~55% of `darkSurface` / `surface`).
- `extendBodyBehindAppBar: true` stays. Foreground (back arrow, title, more icon) keeps its theme-default colour.
- The Edit Scan page app bar is **not** changed — it's opaque today and has no visibility issue. Surgical scope.

### Edit Session dirty tracking on `ScannerProvider` (Issue 4 prereq)

- On `loadExistingScan`, snapshot three private fields: `_originalScanName`, `_originalFolderId`, `_originalPageNames` (a `List<String>` of page basenames, not paths).
- Expose change-type queries (each a `bool` getter):
  - `hasRename` — `_scanName != _originalScanName`
  - `hasFolderMove` — `_targetFolderId != _originalFolderId`
  - `hasDeletions` — any name in `_originalPageNames` not present in the current scan-dir-resident `_imagePaths` basenames
  - `hasAdditions` — any path in `_imagePaths` starts with the resolved `tempScannedImagesDir` path
  - `isDirty` — the disjunction of the four
- All four queries are pure functions over the snapshot + current state — no async, no platform deps, no notifications. Unit-testable without widget infrastructure.

### Inline regen on Edit Session delete (Issue 3)

- `removePage` and `removePages` keep their current inline Supabase update via `_updateScanInDBifEditingScanMode`.
- After the DB update, regenerate `thumb_000.jpg` for the new page 0 (if any pages remain) via `ThumbnailGenerator.generate(max: 1)`. Run in its own short-lived isolate; failures are swallowed (the `ScanThumbnail` fallback path already handles missing thumbnails).
- After regen, sync `LibraryProvider` in-memory state — see the next decision.

### `LibraryProvider` in-memory-only update path

- Add a new method on `LibraryProvider`: `updateScanInMemory(ScanModel scan)` that updates `_scans` and notifies listeners but **does not** call `_repo.updateScan`. Used by the inline Edit Session delete path because Supabase has already been written by `ScannerProvider._updateScanInDBifEditingScanMode` — a second write would be redundant.
- The existing `updateScan` (which writes Supabase + updates in-memory) stays for the Save and Discard-with-Deletions code paths.

### `EditSessionConfirmSheet` (Issue 4 UX)

- New widget at `lib/features/scanner/views/widgets/edit_session_confirm_sheet.dart`.
- Uses `GlassContainer` + `DragHandle` (matches existing bottom sheets).
- Three buttons: primary "Save PDF", secondary "Discard", ghost "Cancel".
- Static API: `EditSessionConfirmSheet.show(BuildContext)` returns `Future<EditSessionDecision?>` where `EditSessionDecision` is a top-level enum `{save, discard}`. Tap-outside / Cancel / system back during the sheet → returns `null`.
- Body copy: short heading "Save changes?" plus one-line body indicating that any page deletes are irreversible.

### Edit Scan back-press wiring (Issue 4 controller)

`EditScanPage._handleBack`:

- **New scan path** (`!scanner.isEditingExisting`) → existing behaviour unchanged, including the existing `DiscardConfirmationDialog` flow.
- **Edit-existing, clean** (`scanner.isEditingExisting && !scanner.isDirty`) → pop immediately, then `scanner.discardScan()` (which clears the state).
- **Edit-existing, dirty** (`scanner.isEditingExisting && scanner.isDirty`) → show `EditSessionConfirmSheet`. On the result:
  - `EditSessionDecision.save` → call the existing `_saveScan(quality)` with the slider's current quality. (Existing path; no change to `_saveScan`.)
  - `EditSessionDecision.discard` → show `PdfLoadingOverlay` (no cancel — the user already chose this path), `await scanner.discardEditSession(library)`, dismiss overlay, pop the page.
  - `null` (Cancel / dismiss) → close sheet, stay on Edit Scan page.

### `ScannerProvider.discardEditSession(LibraryProvider library)` (Issue 4 service)

Behaviour, in order:

1. Drop staging-area additions: walk `_imagePaths`; for any path under `tempScannedImagesDir`, delete the file from disk and drop the path from the list.
2. Revert non-destructive intent: `_scanName = _originalScanName`, `_targetFolderId = _originalFolderId`.
3. Compute whether deletions occurred: count of scan-dir-resident basenames in current `_imagePaths` < `_originalPageNames.length`. (Order changes alone don't count, but the UI doesn't currently support reorder, so this is moot.)
4. If no deletions: emit `notifyListeners`, return.
5. If deletions:
   - Compute `quality = PdfExportFlow.qualityFromFilename(_editingScan!.pdfFilename) ?? PdfQuality.high`.
   - Drive the same compression + assembly + thumbnail pipeline used by `saveScan`, with `_imagePaths` (now the scan-dir set with deletions applied), `_originalScanName`, and `_originalFolderId`.
   - Build the updated `ScanModel`.
   - Call `library.updateScan(updated)` (which writes Supabase and syncs in-memory state).

### `SaveOptionsBar.initialQuality` (sub-fix)

- Add `final PdfQuality initialQuality` constructor parameter. Defaults to `PdfQuality.high` to preserve new-scan behaviour.
- `_SaveOptionsBarState._quality = widget.initialQuality`.
- `EditScanPage`'s `SaveOptionsBar` instantiation passes `PdfExportFlow.qualityFromFilename(scanner.editingScan?.pdfFilename) ?? PdfQuality.high` when editing.

### `_prepareSaveWorkspace` unified across edit/new (latent bug fix)

- Replace the `if (isEdit) {...} else {...}` branches with a single loop over `_imagePaths` in order. For each path:
  - If the path is under `tempScannedImagesDir` (resolved lazily once at the start of the method): move the file into `<scanDir>/<basename>`, add basename to `pageNames`.
  - Else: add basename to `pageNames` (already in the scan dir).
- This fixes "added pages during an Edit Session" silently dropping out of the saved PDF, and harmonises the new-scan and edit paths.

### `PdfLoadingOverlay` quality chip (Issue 5)

- Add optional `final PdfQuality? quality` field to the constructor and the static `show`.
- When non-null, render a chip below the icon and above the dynamic status text. Background `accent.withValues(alpha: 0.12)`, accent-coloured text, same shape as `PdfQualitySlider`'s active-quality badge (`BorderRadius.circular(6)`, horizontal padding 8, vertical 2).
- Chip text: `quality.label` for Min/Low/High, `"Max (Original)"` for Max.
- `EditScanPage._saveScan` passes the slider's current quality.
- `PdfExportFlow.prepare` passes the user-picked quality (already in scope after the picker).

## Testing Decisions

A good test for this work tests external behaviour through the user-visible surface — overlay text, button presence, snackbars, library state — driven through the same `pumpHost` + `runAsync` pattern already used in `test/core/utils/pdf_export_flow_test.dart`. Pure logic (dirty detection) gets pure unit tests with no widget plumbing. Tests must not assert on private fields or on the order of internal method calls — only on observable outcomes.

**Modules under test** (and the test types):

1. **`ScannerProvider` dirty detection** — pure unit tests. After `loadExistingScan`, exercise each change type in isolation and assert `isDirty`, `hasRename`, `hasFolderMove`, `hasDeletions`, `hasAdditions` flip correctly. Cases:
   - Loaded → clean: all four false, `isDirty` false.
   - Rename only → `hasRename` true, others false.
   - Folder change → `hasFolderMove` true.
   - `removePage` → `hasDeletions` true. (Even though this calls Supabase, the dirty-flag check happens before; we'd use a fake `ScanRepository` to no-op the network.)
   - `addPages` → `hasAdditions` true (requires the scanner repo seam — use a fake that returns pre-arranged staging paths).
   - Mixed: rename + delete → both predicates true, `isDirty` true.
   - Prior art: none directly for `ScannerProvider`; this establishes the pattern.

2. **`ScannerProvider.discardEditSession`** — widget-test-with-fakes mirroring `pdf_export_flow_test.dart`. Use `FakeLibraryProvider`, `FakePdfGenerator`, `path_provider_mock`. Scenarios:
   - **Pure delete** → `FakePdfGenerator` called once with the post-delete page set and the scan's existing quality; `FakeLibraryProvider.updateScanCalls` records one update with new `noOfPages` and `pageNamesInOrder`; thumb dir has been regenerated.
   - **Pure rename** (no deletions) → `FakePdfGenerator` calls are empty; `FakeLibraryProvider.updateScanCalls` is empty; `scanName` reverts to original.
   - **Mixed delete + added pages + rename** → staging-area files are gone from disk; `FakePdfGenerator` is called with the post-delete page set (no added pages); update goes to library with the original name.
   - **No quality in `pdfFilename`** → generator is called with `PdfQuality.high` (fall back).

3. **`EditScanPage._handleBack` → 3-button sheet** — widget test. Cases:
   - No changes → no sheet, scaffold pops.
   - Has changes → sheet appears with "Save PDF", "Discard", "Cancel" buttons visible.
   - Tap Cancel → sheet dismisses, still on Edit Scan page (some marker widget still findable).
   - Tap Save → `_saveScan` triggers (assert via the fake provider's `saveScan` count or via the overlay text appearing).
   - Tap Discard → `discardEditSession` triggers (assert via `FakePdfGenerator.calls` for the deletion case).

4. **`PdfLoadingOverlay` chip rendering** — widget test. Three pump cases:
   - `quality: PdfQuality.high` → `find.text('High')` finds the chip; status text "Generating PDF..." also visible.
   - `quality: PdfQuality.max` → `find.text('Max (Original)')` finds the chip.
   - `quality: null` → no chip text from any `PdfQuality.label` value is present.

**Skipped tests:**

- **`ScanActions.sharePdf` sanitised filename** — `Share.shareXFiles` is a platform plugin; verifying the basename of the file actually passed in would require a `ShareDelegate` wrapper indirection (more architectural change than the feature itself).
- **App bar glass scrim** — visual / golden territory; low automated-test value.
- **`_prepareSaveWorkspace` staging-area bug** — covered indirectly by test #2's mixed delete + added-pages scenario, which exercises the same code path.

## Out of Scope

- Schema change to store **PDF Quality** as a separate column on the `scans` table (Option A from the egress-sanitisation grilling — explicitly rejected because the suffix-in-filename mechanism still works).
- Atomic-discard semantics (rolling back deletes too). The asymmetric model is documented in ADR 0002 and is deliberate.
- Reorderable pages in Edit Scan — no current UI for it; not in the user's request.
- Bulk Edit Session across multiple Scans.
- Pixel-luminance-based contrast-aware app bar (Option C from the app-bar grilling — rejected as brittle).
- Force-quit safety for the PDF (only the thumbnail is regenerated inline). Save/Share/Save-to-Device flows already regenerate the PDF on quality mismatch, so a stale PDF on disk corrects itself the next time it's used.
- Renaming the existing `DiscardConfirmationDialog` or merging it with the new `EditSessionConfirmSheet`. The new-scan abandon flow uses a different button set ("Keep" / "Discard") and is a separate concern.
- Adding PDF Quality info to anywhere other than the PDF Generation Overlay (e.g., the share sheet itself or the scan card).

## Further Notes

- The `.agents/CONTEXT.md` glossary was extended during the grilling session — **Edit Session**, **Discard with Deletions** — and the **Share PDF Flow** definition was refined. Code comments and error messages should use these terms.
- ADR 0002 records why "Discard" runs a partial save instead of rolling back deletes. Required reading for anyone tempted to "fix" the asymmetry.
- Adding pages during an Edit Session has been silently broken; the staging-area fix in `_prepareSaveWorkspace` corrects that. Worth a one-liner in release notes.
- The `SaveOptionsBar.initialQuality` fix is small but user-visible (it stops Save PDF from silently upgrading a Min scan to High when the user doesn't touch the slider). Also worth release-note coverage.
- All implementation respects CLAUDE.md rules 2 and 3 — no `EditSessionTracker` extraction, no refactor of working adjacent code, surgical changes that trace directly to the user's request.
