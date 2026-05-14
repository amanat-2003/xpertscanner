# ADR 0001 — PDF Generation Progress Architecture

**Status:** Accepted

## Context

PDF generation is a two-phase pipeline: compression (main thread) followed by isolate assembly. Both the Edit Scan and Scan Detail screens need to show live progress and block navigation during generation. The implementation must share a single overlay widget and avoid duplicated cancellation logic.

## Decisions

### 1. `PdfLoadingOverlay` lives in `lib/core/widgets/`
It is imported by both the `scanner` and `library` features. Per project convention, any widget imported by more than one feature belongs in `core/`.

### 2. Progress is communicated via `ValueNotifier<String>`
The calling screen creates a `ValueNotifier<String>`, passes it to `PdfLoadingOverlay.show()` and to `PdfGenerator.generate()`. The generator updates it — `"Compressing images… (X / N)"` during compression, `"Generating PDF…"` before spawning the isolate.

**Why not `Stream<String>`?** There are only two state transitions. A `StreamController` lifecycle (create, add, close, error-handling) is heavier machinery than warranted. `ValueListenableBuilder` inside the overlay provides granular rebuilds with zero boilerplate.

### 3. Isolate phase shows a static `"Generating PDF…"` — no per-page progress from the isolate
Emitting per-page progress from the isolate would require extending the `CancellableIsolate` protocol from a single-message result to a typed stream. The compression phase already gives meaningful page-level feedback; the isolate phase is typically faster and a static label is sufficient.

### 4. Cancellation during compression uses a `bool Function() isCancelled` predicate
`_compressImages()` checks the predicate before each image. If cancelled, it deletes already-created temp files and throws. The isolate is never spawned.

**Why throw instead of returning null?** Changing `generate()`'s return type to nullable would make cancellation indistinguishable from a logic bug (both return `null`). Both callers already have `try/catch`; the catch block checks a `_cancelledByUser` flag to suppress the error snackbar on user-initiated cancellation.

### 5. `CancellableIsolate` handle for Scan Detail lives in `_ScanDetailPageState`
Scan Detail does not use `ScannerProvider`. Storing the handle in `_ScanDetailPageState` mirrors the pattern in `ScannerProvider` without promoting PDF-sharing concerns into `LibraryProvider`.
