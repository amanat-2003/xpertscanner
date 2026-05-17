# #6 — Save PDF Flow: wire compression progress into Edit Scan overlay

**GitHub:** https://github.com/amanat-2003/xpertscanner/issues/6
**Label:** ready-for-agent
**Blocked by:** #4, #5

## Parent

https://github.com/amanat-2003/xpertscanner/issues/3

## What to build

Update the Save PDF Flow so the existing PDF Generation Overlay shows live compression progress instead of a static message.

End-to-end behaviour:
1. User taps Save on Edit Scan page.
2. Overlay appears immediately (as today).
3. Status reads `"Compressing images (1 / N)"` as the first page is compressed, incrementing to `"Compressing images (2 / N)"`, etc.
4. Once all images are compressed, status switches to `"Generating PDF…"` (static) while the isolate assembles the PDF.
5. Overlay dismisses automatically on success or error (as today).
6. Tapping Cancel during compression stops the loop before the next image and dismisses the overlay. Tapping Cancel during assembly kills the isolate immediately (existing behaviour).

Changes required:
- `ScannerProvider.saveScan()` gains an optional `void Function(String status)? onStatusUpdate` parameter. Internally this is wired to the `onCompressionProgress` and `isCancelled` callbacks on `PdfGenerator.generate()`. The cancellation flag is set by the existing `cancelPdfGeneration()` method.
- Edit Scan page creates a local `ValueNotifier<String>` for save status, disposes it in `dispose()`, passes it to `PdfLoadingOverlay.show()` as `statusNotifier`, and passes a matching `onStatusUpdate` callback to `scanner.saveScan()`.

## Acceptance criteria

- [ ] Overlay appears before compression starts (no change to existing timing).
- [ ] Status text reads `"Compressing images (1 / N)"` when the first page begins, incrementing correctly through all pages.
- [ ] Status text switches to `"Generating PDF…"` immediately after compression completes and before the isolate finishes.
- [ ] Tapping Cancel during compression halts the loop before the next image; overlay dismisses; no PDF is written; no DB update occurs.
- [ ] Tapping Cancel during assembly kills the isolate; overlay dismisses; no DB update occurs (existing behaviour preserved).
- [ ] On successful save, overlay dismisses and success snackbar appears (existing behaviour preserved).
- [ ] `ValueNotifier` is disposed when the Edit Scan page is disposed — no memory leak.

## Blocked by

- https://github.com/amanat-2003/xpertscanner/issues/4 (PdfGenerator callbacks)
- https://github.com/amanat-2003/xpertscanner/issues/5 (shared overlay with statusNotifier)
