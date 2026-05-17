# #7 — Share PDF Flow: replace button spinner with PDF Generation Overlay

**GitHub:** https://github.com/amanat-2003/xpertscanner/issues/7
**Label:** ready-for-agent
**Blocked by:** #4, #5

## Parent

https://github.com/amanat-2003/xpertscanner/issues/3

## What to build

Replace the Share PDF Flow's current button spinner with a non-dismissible PDF Generation Overlay that shows live compression progress and a Cancel button — matching the Save PDF Flow's behaviour.

End-to-end behaviour:
1. User taps Share PDF on Scan Detail page and selects a quality.
2. If a PDF at that quality already exists on disk, it is shared immediately — no overlay shown (existing short-circuit preserved).
3. Otherwise, the PDF Generation Overlay appears **before** compression starts.
4. Status reads `"Compressing images (1 / N)"` as the first page is compressed, incrementing per page.
5. Status switches to `"Generating PDF…"` once compression finishes.
6. On completion, overlay dismisses, the scan record is updated (new `pdfFilename`), and the system share sheet opens.
7. Tapping Cancel during compression stops the loop before the next image; overlay dismisses; no PDF is written; no DB update occurs.
8. Tapping Cancel during assembly kills the isolate immediately; overlay dismisses; no DB update occurs.
9. If the page is disposed mid-operation (e.g. system navigation), the isolate is killed and the notifier is disposed cleanly.

Changes required:
- Remove the `_isSharingPdf` boolean and its button loading indicator.
- Add to Scan Detail page state: a `ValueNotifier<String>` for share status, a `CancellableIsolate<String>?` handle, a `bool _shareCancelled` flag, and a `_cancelSharePdf()` method that sets the flag and calls `isolate.cancel()`.
- Show `PdfLoadingOverlay` (from core) with `statusNotifier` and `onCancel: _cancelSharePdf` **before** calling `PdfGenerator.generate()`.
- Wire `onCompressionProgress` to update the status notifier with `"Compressing images (done / total)"`.
- Store the returned isolate handle so `_cancelSharePdf()` can reach it.
- After `await isolate.result`, if not cancelled and not error, dismiss overlay, update scan record, open share sheet.
- `dispose()` cancels any in-flight isolate and disposes the notifier.

## Acceptance criteria

- [ ] Tapping Share PDF and selecting a quality immediately shows the PDF Generation Overlay (no button spinner).
- [ ] If a PDF at the chosen quality already exists, the overlay is never shown and the share sheet opens directly.
- [ ] Status text reads `"Compressing images (1 / N)"` for the first page and increments correctly.
- [ ] Status text switches to `"Generating PDF…"` once compression is complete.
- [ ] Tapping Cancel during compression halts the loop; overlay dismisses; no PDF written; no DB update.
- [ ] Tapping Cancel during assembly kills the isolate; overlay dismisses; no DB update.
- [ ] The user cannot navigate away (back button, barrier tap) while the overlay is showing — they must use Cancel.
- [ ] On success, the scan's `pdfFilename` is updated in Supabase and the share sheet opens.
- [ ] Disposing the page mid-operation kills the isolate and disposes the notifier cleanly — no leaked resources.

## Blocked by

- https://github.com/amanat-2003/xpertscanner/issues/4 (PdfGenerator callbacks)
- https://github.com/amanat-2003/xpertscanner/issues/5 (shared overlay with statusNotifier)
