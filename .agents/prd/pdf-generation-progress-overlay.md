# PRD: PDF Generation Progress Overlay

## Problem Statement

When generating a PDF for a large scan (many pages), the user has no visibility into what is happening or how long it will take. In the **Share PDF Flow** (Scan Detail page), only a small spinner appears on the button — the user can freely navigate away, which kills the in-progress operation without cleanly cancelling it. In the **Save PDF Flow** (Edit Scan page), a blocking overlay already exists, but it shows only a static "Generating PDF…" message with no indication of progress. In both cases, users cannot tell whether the app is compressing images, assembling the PDF, or stuck.

## Solution

Both the Save PDF Flow and the Share PDF Flow show a uniform, non-dismissible **PDF Generation Overlay** that:

- Blocks navigation for the duration of the operation (user cannot accidentally kill it).
- Displays a reactive status message that updates as the work progresses:
  - During image compression: `"Compressing images (N / total)"`
  - During PDF assembly: `"Generating PDF…"` (static)
- Provides a **Cancel** button that cleanly aborts the operation at any point — during compression or during assembly.

## User Stories

1. As a user sharing a PDF from the Scan Detail page, I want a blocking overlay shown immediately when generation starts, so that I cannot accidentally navigate away and lose my progress.
2. As a user sharing a PDF from the Scan Detail page, I want the overlay to show "Compressing images (1 / 12)" when the first page is being compressed, so that I know work has started.
3. As a user sharing a PDF from the Scan Detail page, I want the compression counter to increment as each page is processed (e.g. "Compressing images (2 / 12)", "Compressing images (3 / 12)"), so that I can gauge how much remains.
4. As a user sharing a PDF from the Scan Detail page, I want the status to change to "Generating PDF…" once compression is complete, so that I know the app has moved to the next phase.
5. As a user sharing a PDF from the Scan Detail page, I want a Cancel button in the overlay, so that I can abort the operation if I change my mind.
6. As a user sharing a PDF from the Scan Detail page, I want tapping Cancel during the compression phase to stop the loop immediately (not after all images finish), so that my cancel feels responsive.
7. As a user sharing a PDF from the Scan Detail page, I want tapping Cancel during the assembly phase to kill the background isolate immediately, so that I am not left waiting.
8. As a user sharing a PDF from the Scan Detail page, I want the overlay to dismiss automatically when the operation completes or is cancelled, so that I can continue using the app.
9. As a user saving a PDF from the Edit Scan page, I want the existing blocking overlay to show "Compressing images (N / total)" instead of a static message, so that I have the same progress visibility as in the share flow.
10. As a user saving a PDF from the Edit Scan page, I want the compression counter to increment as each page is processed, so that I can gauge how much remains.
11. As a user saving a PDF from the Edit Scan page, I want the status to switch to "Generating PDF…" once compression finishes, so that I know assembly has begun.
12. As a user saving a PDF from the Edit Scan page, I want the Cancel button to abort compression immediately (not after all images finish), so that my cancel feels responsive.
13. As a user saving a PDF from the Edit Scan page, I want tapping Cancel during assembly to kill the background isolate immediately, so that I am not left waiting.
14. As a user, I want the overlay's visual design (icon, glass container, cancel button style) to be identical between the save and share flows, so that the app feels consistent.
15. As a user on a large scan (50+ pages), I want to see page counts update in real time during compression, so that I can decide whether to wait or cancel.
16. As a user on a scan where the PDF already exists at the selected quality, I want the share to happen immediately without showing the overlay, so that I am not shown unnecessary loading UI.
17. As a developer, I want a single shared overlay component used by both flows, so that changes to its design or behaviour only need to be made in one place.

## Implementation Decisions

### Modules to build / modify

**1. PDF Generator — progress callback and cancellation**
- The `generate()` method gains two new optional parameters:
  - `void Function(int done, int total)? onCompressionProgress` — called after each image is compressed.
  - `bool Function()? isCancelled` — polled between each image in the compression loop; if it returns `true` the loop stops and throws a cancellation error before the isolate is spawned.
- The `_compressImages()` helper forwards both parameters and checks `isCancelled` between iterations.
- No changes are made to `CancellableIsolate` or the isolate communication protocol — the Assembly Phase remains a single-message send/receive.

**2. PDF Generation Overlay — shared widget in core**
- The existing overlay widget is moved from the scanner feature's widget folder to the shared core widgets folder, since it is now used by more than one feature (project rule: cross-feature widgets live in core).
- A new optional parameter `ValueNotifier<String>? statusNotifier` is added. When provided, the overlay's status text is driven by `ValueListenableBuilder`; when null, the static fallback text `"Generating PDF…"` is shown.
- The existing `onCancel` callback and `barrierDismissible: false` / `canPop: false` behaviour are unchanged.

**3. Scanner Provider — thread status callback through save**
- `saveScan()` gains a new optional parameter `void Function(String status)? onStatusUpdate`.
- Internally, this is converted into the `onCompressionProgress` and `isCancelled` callbacks expected by `PdfGenerator.generate()`.
- The cancellation flag (`bool _cancelled`) is managed by the provider: set when the user taps Cancel, checked between compression iterations.

**4. Scan Detail Page — replace button spinner with overlay**
- The `_isSharingPdf` boolean and its button spinner are removed.
- A `ValueNotifier<String>` (`_shareStatusNotifier`) and a `bool _shareCancelled` flag are added to the page state.
- A `CancellableIsolate<String>?` handle (`_pdfIsolate`) is stored so the assembly phase can be cancelled.
- A `_cancelSharePdf()` method sets `_shareCancelled = true` and calls `_pdfIsolate?.cancel()`.
- The overlay is shown (via the shared `PdfLoadingOverlay.show()`) **before** `PdfGenerator.generate()` is called, so compression progress is visible from the first image.
- The status notifier is updated with compression progress strings and the static assembly string, then the overlay is dismissed when the operation ends (success, error, or cancel).
- `dispose()` calls `_shareStatusNotifier.dispose()` and `_pdfIsolate?.cancel()` to prevent leaks if the page is destroyed mid-operation.

**5. Edit Scan Page — wire status notifier to existing overlay call**
- A `ValueNotifier<String>` (`_saveStatusNotifier`) is created in the page state and disposed in `dispose()`.
- `PdfLoadingOverlay.show()` is updated to receive `statusNotifier: _saveStatusNotifier`.
- `scanner.saveScan(quality)` is updated to receive an `onStatusUpdate` callback that writes to `_saveStatusNotifier`.

### Status string format
- Compression phase: `"Compressing images (N / total)"` where N is 1-based.
- Assembly phase: `"Generating PDF…"` (static, unchanged from today).

### Cancellation behaviour
- Tapping Cancel during compression: sets a flag that the compression loop checks between images; the current image completes, then the loop stops. No isolate exists yet.
- Tapping Cancel during assembly: calls `CancellableIsolate.cancel()` which kills the isolate with `Isolate.immediate` priority. The future completes with a failure result.
- In both cases the overlay is dismissed and the operation is treated as cancelled (no DB update, no share sheet).

## Testing Decisions

The project currently has no automated test suite. Given platform-channel dependencies (`flutter_image_compress` requires native code), unit testing the compression loop directly is not viable without mocking the plugin.

The most meaningful tests, when a test harness is added, would target:

- **PDF Generator cancellation logic** — supply a synthetic cancellation flag that fires after N images and assert the loop halts before processing the remaining images. Mock `FlutterImageCompress` at the plugin boundary.
- **PDF Generation Overlay widget** — supply a `ValueNotifier<String>` and assert the displayed text updates reactively. Assert `canPop: false` prevents dismissal. Assert tapping Cancel calls the `onCancel` callback.

Both are external-behaviour tests: they verify observable outcomes (loop halted, text updated, callback fired), not internal implementation details (which field holds the flag, how the notifier is structured).

## Out of Scope

- Progress reporting from the Assembly Phase (isolate). The isolate sends a single final `IsolateResult<String>` message; no per-page progress is emitted during assembly.
- Estimated time remaining or percentage-based progress bars.
- Background PDF generation (allowing the user to navigate away and receive a notification when done).
- Any changes to PDF Quality presets, compression algorithms, or output format.
- Cancellation of the thumbnail regeneration step that follows a successful save.

## Further Notes

- The overlay widget must live in the core shared widgets folder because it is imported by both the library feature (Scan Detail) and the scanner feature (Edit Scan). The project's architecture rules require any widget used across feature boundaries to live in core.
- The Share PDF Flow short-circuits when the PDF already exists at the chosen quality — in this case the overlay is never shown.
- The `CancellableIsolate` contract (one `SendPort`, one `IsolateResult<T>` response) is intentionally left unchanged. Future progress reporting for the assembly phase would require a more involved protocol change and is deferred.
