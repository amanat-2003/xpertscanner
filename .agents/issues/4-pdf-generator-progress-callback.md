# #4 — PdfGenerator: add compression progress callback and cancellation flag

**GitHub:** https://github.com/amanat-2003/xpertscanner/issues/4
**Label:** ready-for-agent
**Blocked by:** None

## Parent

https://github.com/amanat-2003/xpertscanner/issues/3

## What to build

Add two optional callbacks to `PdfGenerator.generate()` that thread through to the internal `_compressImages()` loop:

- `void Function(int done, int total)? onCompressionProgress` — called after each image is compressed, with the 1-based count of images processed so far and the total.
- `bool Function()? isCancelled` — polled between each image in the compression loop. If it returns `true`, the loop stops immediately (the current image finishes, the next does not start) and the method throws a cancellation error before the isolate is spawned.

No UI changes in this slice. The Assembly Phase (isolate) is unchanged — it still sends a single `IsolateResult<String>` at completion.

## Acceptance criteria

- [ ] `onCompressionProgress` is called once per image during the Compression Phase, with correct `done` and `total` values (1-based `done`, total equals the number of pages).
- [ ] When `isCancelled` returns `true` mid-loop, the compression loop stops before processing the next image.
- [ ] When `isCancelled` fires, no isolate is spawned and the method surfaces a cancellation error to the caller.
- [ ] When neither callback is provided, `generate()` behaves identically to today (no regression).
- [ ] For `PdfQuality.max` (no compression), the `onCompressionProgress` callback is not called (compression is skipped entirely at max quality).

## Blocked by

None - can start immediately.
