# XpertScanner: Project Knowledge Source

A single reference for describing XpertScanner accurately: on a resume, in an interview, or when onboarding someone. Everything here is taken from the codebase and git history. Where a number appears, it can be re-checked with the command in [Verifying the numbers](#verifying-the-numbers).

---

## 1. Summary

**XpertScanner** is a cross-platform document scanner built with Flutter and Supabase. Users scan paper documents with the camera, organise them in folders, search inside them with on-device OCR, chat with them using an AI assistant, and export them as PDF or Office files. Scans can be backed up to the user's own Google Drive.

| | |
|---|---|
| Package | `com.anamiapps.xpertscanner` |
| Version | 1.0.2 (build 8) |
| Status | **Published on Google Play** (Android). iOS code exists but is unreleased |
| Role | Sole developer: design, implementation, backend, release |
| Timeline | First commit 2026-04-28; about 220 commits |
| Size | About 20,000 lines of Dart in `lib/`, 10 feature modules |
| License | MIT, public repo |

**One-line pitch:** A production Android document scanner with on-device OCR, an AI assistant with server-enforced daily quotas, and Google Drive backup, built on Flutter and Supabase.

---

## 2. Resume material

### Project line

> **XpertScanner**, document scanner app (Flutter, Dart, Supabase, Gemini, Google ML Kit). Solo-built and published on Google Play.

### Bullet options (pick 3 to 5; all are supported by the code)

- Built and shipped a Flutter document-scanning app to Google Play as the sole developer, covering scanning, page editing, folders, PDF and Office export, and Google Drive backup.
- Designed a feature-first architecture (10 modules, each with models, repositories, providers and views) using Provider and go_router, keeping UI code free of database calls.
- Implemented an AI document assistant with streaming responses through a Supabase Edge Function (Deno/TypeScript), with a two-tier model strategy: a self-hosted OpenAI-compatible server first, Gemini as automatic fallback.
- Enforced a 10-requests-per-user-per-day AI limit on the server using atomic Postgres RPCs (`SECURITY DEFINER`, UTC lazy reset, refund when nothing was streamed) and revoked client write access to the counters, so users cannot reset their own quota.
- Added full-text search across scans: on-device OCR (ML Kit) feeds a batched queue into Postgres, searched through a trigram-indexed (`pg_trgm`) RPC that ignores whitespace differences in OCR output.
- Built a background Google Drive sync (foreground service, deduplicating task queue, throttled notifications, zip-in-isolate) with retry and exponential backoff.
- Kept the UI responsive on large libraries: moved all file I/O to async, cached directory listings, parallelised thumbnail sync, capped decode sizes to reduce GPU memory, and ran PDF assembly in a cancellable isolate.
- Secured the backend with Postgres row-level security, JWT verification in edge functions, secrets in Supabase (not the app), and a private repo for keystores and keys. Used R8 minification and ABI splits for release builds.
- Added a video onboarding flow and a gamified tutorial checklist, text-to-speech with sentence chunking and voice selection, and light/dark themes.

### Short skills line

Flutter, Dart, Provider, go_router, Supabase (Auth, Postgres, RLS, RPC, Edge Functions), Deno/TypeScript, PostgreSQL (triggers, `pg_trgm`), Google ML Kit, Gemini API, Google Drive API, OAuth (Google, Apple), isolates and background services, Android release engineering (R8, signing, Play Console).

---

## 3. Features

| Feature | What it does |
|---|---|
| **Scan** | Camera capture through `flutter_doc_scanner` (up to 100 pages per scan). Edit pages, reorder by drag and drop (local package `xpert_reorderable_grid_view`), add pages later |
| **Library and Finder** | Library lists scans with thumbnails and pagination (15 per page). Finder groups scans into folders. Rename, move, delete, combine scans |
| **OCR** | On-device text recognition with Google ML Kit, run by a background queue |
| **Search** | Backend-driven search over OCR text with filters (folder, page count, date range) |
| **AI assistant** | Ask questions about a scan, get 3 suggested questions, stream answers, listen with text-to-speech. 10 requests per user per day |
| **PDF export** | Four quality presets, optional password protection, share sheet, save to device |
| **Office export** | DOCX export through `docx_creator` |
| **Signatures** | Save a signature and place it on a document (hidden behind a "coming soon" badge in the release) |
| **Drive backup** | Per-scan zip and thumbnail upload to a folder in the user's Google Drive, in a background service |
| **Auth** | Google, Apple and email sign-in through Supabase Auth |
| **Onboarding** | Intro videos and an "app bar quest badge" tutorial checklist |
| **Polish** | Light and dark themes, glassmorphism, haptics, Lottie and shimmer, pull-to-refresh |

---

## 4. Architecture

### 4.1 Layout

```
lib/
├── main.dart        entry point only: dotenv, Supabase init, background service
├── app.dart         MaterialApp + auth-guard routing
├── router/          go_router config (redirect guard, transitions)
├── core/            config, constants, theme, error handling, utils, shared widgets
└── features/        ai_assistant, auth, backup, finder, library,
                     new_or_edit_scan, onboarding, settings, shell, signature
```

Each feature has `models/`, `repository/` (or `repositories/`), `providers/`, `views/`. Anything shared by two or more features is in `core/`.

### 4.2 Rules the code follows

1. **UI never touches the database.** Views call providers; providers call repositories; repositories call Supabase or the file system.
2. **Scans are stored under UUID folder names**, not user-visible names (`file_system/<scanId>/`). Odd characters in a name cannot break file operations. The display name lives in Supabase.
3. **Heavy work runs in isolates.** PDF assembly uses `Isolate.spawn` through `CancellableIsolate` (not `compute`) so the user can cancel and the isolate is killed immediately.
4. **No synchronous file I/O on the UI thread.** All of it was migrated to async APIs.
5. **Config comes from environment.** `.env` holds only public client IDs. Server secrets stay in Supabase secrets.
6. **Central logging** through `AppLogger`, stripped in release builds.

### 4.3 State and navigation

- **Provider** (`ChangeNotifier`) for state: auth, library, finder, scanner, OCR, search, backup and sync state, AI chat, quota, TTS, theme, onboarding, tutorial, navigation, signatures.
- **go_router** with a redirect guard bound to `AuthProvider` through `refreshListenable`. Unauthenticated users go to onboarding; authenticated users on an auth route go to the library. A transparent scan-loading route acts as the Hero source for the scan button.

### 4.4 Data model (Supabase Postgres)

| Table | Purpose |
|---|---|
| `users` | Profile, auth provider, Drive-connected flag, daily AI counters |
| `scans` | Name, folder, page count, ordered page names, PDF quality, password, Drive backup IDs, timestamps. Unique name per user per folder (and per user at root) |
| `folders` | Per-user folders, unique name per user |
| `scan_pages` | Per-page OCR text plus a whitespace-stripped copy for search |
| `signatures` | One per user |
| `app_config` | Remote boolean flags, public read, no client writes |

Foreign keys cascade on user delete; scans go to `folder_id = null` when a folder is deleted. Row-level security is enabled.

---

## 5. Deep dives

### 5.1 AI assistant and quota enforcement

**Flow.** The app calls the `ai-assistant-v2` Edge Function with a bearer token. The function verifies the JWT with the service-role client, then handles one of two modes:

- `suggest`: returns 3 suggested questions as a JSON array. Defaults are returned if both models fail.
- `chat`: consumes quota, then streams the answer as server-sent events.

**Two-tier model strategy.** The function tries an optional OpenAI-compatible "free LLM" server first (LiteLLM-style, `free-models`). If its URL or key is unset, or it fails, it falls back to Gemini (`gemini-flash-latest`, `streamGenerateContent?alt=sse`). The free server URL is hidden behind an environment variable.

**Quota design.** Limit: 10 chat requests per user per UTC day.

- `consume_ai_request(user, limit)` is one atomic `UPDATE ... RETURNING`. It resets the count lazily when the stored date is not today, otherwise increments only while under the limit. It returns the new count or `-1` when the limit is reached. No read-then-write race.
- `refund_ai_request(user)` gives one request back (today's count only, never below 0) if the stream ended without sending anything, so a model failure does not cost the user a request.
- `UPDATE` on `users` is revoked from `anon` and `authenticated`, with a column-level grant for only the profile fields. Otherwise the "update own row" policy would let a user reset their own counter.
- Both RPCs are `SECURITY DEFINER` with a fixed `search_path`, and `EXECUTE` is granted only to `service_role`.
- The limit constant exists in the edge function and in `AppConstants.aiDailyRequestLimit`; the comments say to keep them in sync.

**Client side.** `AiChatProvider` handles history and streaming, `AiQuotaProvider` the quota chip and locked banner, `AiTtsProvider` speech. Markdown is stripped and text is split into sentence chunks before speaking so long answers play smoothly. Voice selection and a localized voice preview are supported.

**History.** An earlier payment-era design (RevenueCat, free/pro/boost counters) was removed completely; the schema migration drops those columns.

### 5.2 OCR and search

- `OcrQueueService` (singleton) pulls scans where `last_ocr_at` is null, newest content first, and processes them one at a time. It skips scans whose files are not downloaded yet, stops when the session ends, and deletes old `scan_pages` rows before re-inserting (so a scan is never half old, half new).
- Network inserts are batched and the loop yields to the UI between pages.
- Manual OCR preserves `scan_content_updated_at`, so it does not trigger a Drive re-sync or reorder the list.
- In Postgres, a trigger keeps `ocr_text_stripped` (all whitespace removed) up to date. A GIN `pg_trgm` index makes substring matching fast. `search_user_scans(...)` takes the query plus folder, page-count and date filters and returns scan rows. Stripping whitespace makes matches robust to OCR spacing and line-break noise.

### 5.3 PDF export

- **Four quality presets:** Min (JPEG 35, 800 px), Low (55, 1000 px), High (75, 1400 px), Max (original bytes).
- **Two phases:** compression on the main thread with per-image progress, then assembly in a cancellable isolate.
- Existing PDFs at the chosen quality are reused rather than regenerated.
- Optional password protection (`ares_defence_labs_lock_smith_pdf`).
- Save to device uses the OS save picker (`ACTION_CREATE_DOCUMENT` / `UIDocumentPickerViewController`), which needs no storage permission (see [ADR 0001](adr/0001-pdf-export-uses-system-save-picker.md)). Share uses a sanitised filename derived from the scan name.
- A non-dismissible overlay shows progress and a Cancel button.

### 5.4 Google Drive backup

- A foreground service (`flutter_background_service`) runs a `SyncQueueManager` with upload and download tasks.
- **Deduplication:** a task for a scan that is already queued or running is rejected, and the UI is told.
- **Notification throttling:** progress updates are rate-limited to avoid flooding.
- **Zip service:** scan images are zipped in a background isolate; empty zips are guarded against so they cannot overwrite a good backup.
- `DriveSyncHelper` finds or creates a package-named folder and a `thumbnails` subfolder, and wraps every Drive call in `RetryUtils.withRetry` (3 attempts, exponential backoff capped at 3 s).
- A separate thumbnail sync queue populates the library quickly, run in parallel.
- Connection is only marked successful after the Drive scope was actually verified as granted.

### 5.5 Performance work (from commit history)

- Eliminated main-thread filesystem I/O with static directory and in-memory scan caching.
- Converted all synchronous file I/O to async, and cleanup to streaming.
- Cached O(N) list grouping results.
- Capped image decode dimensions to reduce GPU memory and fixed a grid-view OOM.
- Parallelised the thumbnail sync queue.
- Throttled Drive sync IPC.
- Compressed onboarding videos to shrink the APK.

### 5.6 Security and privacy

- Row-level security on tables, client write access to quota counters revoked.
- JWT verified inside the edge function before any mode runs.
- Gemini and LLM-server keys exist only as Supabase secrets.
- `.env` contains only public client IDs; keystore, `key.properties` and `xpertscanner-secrets/` are git-ignored, and secrets are kept in a separate private repo.
- `delete-user` edge function for account deletion (service role, server side).
- Repo made public after a rewrite of the README and an MIT license.

### 5.7 Android release engineering

- R8 minification and resource shrinking, automatic ABI splits, resolved NDK ABI filter conflict.
- Fixed a release-only black screen caused by resource shrinking removing the notification icon.
- Fixed R8 missing-class errors.
- Gradle rules to locate the signing key; branded launcher and notification icons.
- Marked `screen.portrait` as an optional hardware feature so the app is available to more devices on Play.
- Fixed a release-only sign-in failure by surfacing the raw auth error during diagnosis.
- Fixed Android save-to-gallery permission denial.
- See [android-gradle-troubleshooting.md](android-gradle-troubleshooting.md) for build fixes.

---

## 6. Tech stack

| Area | Choice |
|---|---|
| Language / framework | Dart `^3.11.4`, Flutter |
| State / routing | `provider`, `go_router` |
| Backend | Supabase: Auth, Postgres (RLS, RPC, triggers), Edge Functions (Deno, TypeScript) |
| AI | Gemini (`gemini-flash-latest`) with optional OpenAI-compatible server first |
| OCR | `google_mlkit_text_recognition` (on device) |
| Scanning | `flutter_doc_scanner`, `image_picker`, `file_picker` |
| PDF / Office | `pdf`, `printing`, `flutter_image_compress`, `docx_creator`, `open_xml`, `ares_defence_labs_lock_smith_pdf` |
| Images | `image` (pure Dart, isolate-safe), `cached_network_image`, `gal` |
| Backup | `googleapis`, `googleapis_auth`, `google_sign_in`, `flutter_background_service`, `flutter_local_notifications`, `archive` |
| Auth | `supabase_flutter`, `google_sign_in`, `sign_in_with_apple` |
| UI | `google_fonts`, `lottie`, `flutter_animate`, `shimmer`, `video_player`, `lucide_icons`, `just_the_tooltip`, `flutter_markdown` |
| Speech | `flutter_tts` |
| Local storage | File system under `file_system/<scanId>/`, `shared_preferences` |
| Config | `flutter_dotenv` |
| Resilience | `retry` |

---

## 7. Notable engineering decisions

| Decision | Reason |
|---|---|
| UUID folder names on disk | User-visible names can contain characters that break file operations |
| `Isolate.spawn` over `compute` for PDF | `compute` cannot be cancelled; users must be able to cancel long exports |
| System save picker for PDF | No runtime permission, same UX on both platforms, familiar to users |
| Server-side quota with atomic RPC | Client counters can be tampered with; a single `UPDATE ... RETURNING` avoids races |
| Refund on empty stream | A failed model call should not consume a user's daily request |
| Free LLM first, Gemini fallback | Lower cost when the free server is up, reliability when it is not |
| Strip whitespace for search | OCR spacing and line breaks vary; stripped substring match is more forgiving |
| Removed payments entirely | Product decision to make all features free with a daily AI cap |
| Atomic OCR rewrite per scan | Avoids mixing old and new page text after a scan changes |
| Feature-first structure | Each feature is self-contained and easy to reason about |

---

## 8. Challenges and how they were solved (interview stories)

1. **Users could reset their own AI quota.** The "update own row" policy allowed it. Fixed by revoking table-level `UPDATE`, granting only profile columns, and moving counting into a `service_role`-only RPC.
2. **A failed AI call cost a request.** Added `refund_ai_request`, called from every failure path until the first chunk streams.
3. **Release build showed a black screen.** R8 resource shrinking removed the notification icon the background service needed. Fixed by keeping the resource.
4. **Large libraries stuttered.** Fixed by removing synchronous I/O, caching directory contents and grouping, and capping decode sizes.
5. **Drive sync flooded the UI and notifications.** Added task deduplication, throttled IPC and notification updates, and guarded against empty zips overwriting backups.
6. **OCR searches missed text.** OCR output has irregular whitespace; a stripped column with a trigram index fixed matching.
7. **Release-only sign-in failure.** Surfaced the raw error in a snackbar to diagnose it on a release build.

---

## 9. Backend assets in this repo

| Path | Contents |
|---|---|
| `docs/supabase/tables/tables.sql` | Core tables, constraints, indexes, `app_config` |
| `docs/supabase/tables/ai_quota_daily_limit.sql` | Quota columns, grants, `consume_ai_request`, `refund_ai_request` |
| `docs/supabase/search_migration/search_migration.sql` | OCR strip trigger, `pg_trgm` index, `search_user_scans` RPC |
| `docs/supabase/functions/ai-assistant-v2/` | Current AI edge function (auth, quota, fallback, SSE streaming) |
| `docs/supabase/functions/ai-assistant/` | Earlier AI edge function |
| `docs/supabase/functions/delete-user/` | Account deletion |

Related docs: [setup_instructions.md](setup_instructions.md), [ai_assistant_setup.md](ai_assistant_setup.md), [adr/](adr), [agents/](agents).

---

## 10. Honest scope notes

Useful so claims on a resume stay defensible:

- **Solo project.** It is accurate to say you designed and built it end to end.
- **Android only is published.** iOS code exists but was not released or tested through the App Store.
- **No payments.** RevenueCat was added and then removed; do not claim monetisation.
- **AI is not self-trained.** It calls hosted models (Gemini, plus an optional external OpenAI-compatible server). The engineering is in integration, streaming, fallback and quota control.
- **Document signing is incomplete** and hidden behind a "coming soon" badge.
- **Automated tests are minimal.** The repo has no `test/` folder, only the default iOS runner test. Do not claim test coverage.
- **No usage or download figures are recorded in the repo.** Add them from the Play Console only if you have them.

---

## Verifying the numbers

```bash
git log --oneline | wc -l                              # commit count
git log --reverse --format='%ad' --date=short | head -1   # first commit date
find lib -name "*.dart" | xargs wc -l | tail -1        # Dart lines
ls lib/features                                        # feature modules
grep '^version' pubspec.yaml                           # app version
```
