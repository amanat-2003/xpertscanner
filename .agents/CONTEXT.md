# Domain Glossary

## Scan
A document consisting of one or more ordered page images captured by the device camera. Identified by a UUID. Stored on-disk under `file_system/<scanId>/` and tracked in Supabase.

## Page
A single scanned image belonging to a Scan. Stored as a JPEG file. Pages have an explicit order (`pageNamesInOrder`).

## PDF Quality
A four-level user-facing preset controlling how a Scan is compressed before PDF export. Ordered from smallest file to highest fidelity:
- **Min** — JPEG quality 35, max dimension 800 px
- **Low** — JPEG quality 55, max dimension 1000 px
- **High** — JPEG quality 75, max dimension 1400 px
- **Max** — original bytes, no downsampling

## Save PDF Flow
The operation initiated from the Edit Scan page. Compresses pages to the chosen PDF Quality, assembles a PDF, writes it to disk, and persists the scan record. Cancellable by the user.

## Share PDF Flow
The operation initiated from either the Scan Detail page's action bar or any scan More menu (Library card, Finder long-press, Scan Detail). The user picks a PDF Quality; if a PDF at that quality already exists it is shared immediately, otherwise a new PDF is generated. The PDF is then exposed to the system share sheet under a sanitised filename derived from the Scan's name (matching the Save PDF to Device Flow), not under its on-disk basename. Cancellable by the user.

## Save PDF to Device Flow
The operation initiated from any scan More menu (Library card, Finder long-press, Scan Detail) via the "Save PDF to device" entry. Runs the same picker → reuse-or-generate pipeline as the Share PDF Flow, then presents the OS save picker (UIDocumentPickerViewController on iOS, ACTION_CREATE_DOCUMENT on Android) with the Scan's name pre-filled and sanitised as the suggested filename. The user picks the destination folder and may edit the filename before confirming. No runtime permissions are requested. Cancellable by the user — cancelling the save dialog after a regeneration keeps the new PDF cached as the Scan's current PDF.

## PDF Generation Overlay
A non-dismissible full-screen dialog shown during both the Save PDF Flow and the Share PDF Flow. Displays a reactive status message reflecting the current phase of generation, and provides a Cancel button. The user cannot navigate away while it is visible.

## PDF Generation — Compression Phase
The first phase of PDF generation. Runs on the main thread. Each page image is compressed to the target PDF Quality using `flutter_image_compress`. Reports per-image progress (e.g. "Compressing images (3 / 12)").

## PDF Generation — Assembly Phase
The second phase of PDF generation. Runs in a cancellable background isolate. Assembles compressed (or original) images into a PDF document and writes it to disk. Shows a static status ("Generating PDF…") with no per-page progress.

## Cancellable Isolate
A handle to a background isolate used for the Assembly Phase. Can be killed immediately by the caller (e.g. when the user taps Cancel), completing the associated future with a cancellation failure.

## Edit Session
A user's in-place editing of an existing Scan on the Edit Scan page. Begins when "Edit Scan" is picked from a More menu and ends when the user saves, discards, or backs out. Per-page deletes performed during an Edit Session are immediately persisted to disk and Supabase (irreversible). All other changes — rename, folder move, page additions — are held in memory until commit.

## Discard with Deletions
The branch of the Edit Session back-press confirmation taken when the user picks "Discard" while one or more page deletes have occurred during the session. Reverts the rename, folder move, and staging-area page additions, then runs a partial save at the Scan's existing PDF Quality (the quality of the previously-stored PDF, falling back to High when no PDF exists yet) to regenerate the PDF and thumbnail under the original name and folder, and syncs the result through `LibraryProvider`. The slider's current value is ignored on this path.
