# Domain Glossary

## Scan
A named collection of photographed pages captured by the user. Stored on-device under `file_system/{scan.id}/` and indexed in Supabase. A scan may have zero or one associated PDF at any given time.

## Page
A single image within a Scan, stored as a JPEG file. Pages are ordered and identified by filename within the scan directory.

## PDF Generation
The two-phase pipeline that converts a Scan's pages into a PDF file.

- **Compression phase** — runs on the main thread. Each page image is resampled and JPEG-compressed according to the chosen `PdfQuality`. Cancellable between images via a predicate.
- **Assembly phase** — runs in a background isolate. Compressed images are loaded one at a time and written into a `pdf` document. Cancellable via `Isolate.kill()`.

## PdfQuality
A four-level enum (`min` / `low` / `high` / `max`) that controls JPEG quality and downsampling during the compression phase. `max` skips compression entirely and uses original image bytes.

## CancellableIsolate
A handle to a background isolate that exposes a `result` Future and a `cancel()` method. Used for all heavy background work (PDF generation, thumbnail generation) so the UI can abort in-flight operations.

## PdfLoadingOverlay
A non-dismissible full-screen overlay shown during PDF generation. Displays live status text (e.g. "Compressing images… 3 / 7", "Generating PDF…") via a `ValueNotifier<String>` and exposes a Cancel button. Used on both the Edit Scan and Scan Detail screens.
