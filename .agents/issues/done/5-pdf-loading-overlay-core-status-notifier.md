# #5 — PdfLoadingOverlay: move to core, add reactive status notifier

**GitHub:** https://github.com/amanat-2003/xpertscanner/issues/5
**Label:** ready-for-agent
**Blocked by:** None

## Parent

https://github.com/amanat-2003/xpertscanner/issues/3

## What to build

The PDF Generation Overlay is used by both the Save PDF Flow (Edit Scan) and the Share PDF Flow (Scan Detail). Per the project's architecture rule, any widget imported by more than one feature must live in the shared core widgets folder. Move the overlay there and extend it to accept a reactive status string.

Changes:
- Move the overlay widget from the scanner feature's widgets folder to the core shared widgets folder. Update all import sites.
- Add an optional `ValueNotifier<String>? statusNotifier` parameter. When provided, the overlay's status text is driven by a `ValueListenableBuilder` that rebuilds only the text widget. When null, the overlay displays the existing static fallback `"Generating PDF…"`.
- All existing behaviour is preserved: `barrierDismissible: false`, `canPop: false`, `onCancel` callback, animated icon.

## Acceptance criteria

- [ ] The overlay widget lives in the core shared widgets folder and is no longer present in the scanner feature's widgets folder.
- [ ] All existing import sites are updated; the app compiles without errors.
- [ ] When a `ValueNotifier<String>` is passed, the overlay's status text updates reactively each time the notifier's value changes.
- [ ] When no `statusNotifier` is provided (null), the overlay shows `"Generating PDF…"` as before.
- [ ] The overlay remains non-dismissible (barrier tap and back button both do nothing).
- [ ] The Cancel button still calls `onCancel` and dismisses the overlay.

## Blocked by

None - can start immediately.
