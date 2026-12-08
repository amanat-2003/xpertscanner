# XpertScanner

A modern document scanner built with Flutter. **Live on Google Play** (Android): [XpertScanner](https://play.google.com/store/apps/details?id=com.anamiapps.xpertscanner). The iOS project is included but has not been published. Scan paper documents, organise them in folders, search their text, chat with them using AI, and export them as PDF or Office files.

## Features

- **Scan** documents with the camera, edit pages, reorder them by drag and drop, and add pages later
- **Library and Finder** to browse scans, with folders, thumbnails, and rename and move actions
- **OCR and search** using on-device text recognition (Google ML Kit)
- **AI assistant** to ask questions about a scan, get suggested questions, and listen to answers with text-to-speech. Free accounts get 10 AI requests per day
- **Export** to PDF with four quality presets (Min, Low, High, Max), optional password protection, share sheet, and save-to-device. Office export is also supported
- **Signatures** that you can save and place on documents
- **Google Drive backup** with background sync
- **Sign in** with Google, Apple, or email (Supabase Auth)
- Light and dark themes, glassmorphism UI, and haptic feedback

## Tech stack

| Area | Choice |
|---|---|
| Framework | Flutter / Dart (`^3.11.4`) |
| State management | [`provider`](https://pub.dev/packages/provider) |
| Routing | [`go_router`](https://pub.dev/packages/go_router) |
| Backend | [Supabase](https://supabase.com): Auth, Postgres with row level security, Edge Functions |
| AI | Gemini, with an optional OpenAI-compatible "free LLM" server tried first (see [AI setup](docs/ai_assistant_setup.md)) |
| OCR | Google ML Kit text recognition (on device) |
| Backup | Google Drive API |

## Project structure

The code is organised **feature-first**:

```
lib/
├── main.dart          # Entry point and initialisation only (dotenv, Supabase)
├── app.dart           # MaterialApp and auth-guard routing
├── router/            # go_router configuration
├── core/              # Shared code: config, constants, theme, widgets, utils
└── features/
    ├── ai_assistant/  ├── auth/        ├── backup/
    ├── finder/        ├── library/     ├── new_or_edit_scan/
    ├── onboarding/    ├── settings/    ├── shell/
    └── signature/
```

Each feature holds its own `models/`, `repository/`, `providers/`, and `views/`. Anything used by more than one feature lives in `lib/core/`. Supabase SQL and edge functions are kept in [`docs/supabase/`](docs/supabase), and a local package for the draggable grid is in [`packages/`](packages).

A few design rules worth knowing before you change anything:

- UI code never touches the database. Business logic and Supabase calls live in providers and repositories.
- Scans are stored on disk under **UUID folder names**, not user-visible names, so odd characters can't crash file operations. The display name is stored in Supabase.
- Heavy work such as PDF assembly runs in a background isolate started with `Isolate.spawn`, not `compute`, so the user can cancel it.

The full conventions are in [`.agents/AI_GUIDELINES.md`](.agents/AI_GUIDELINES.md), and the domain vocabulary (Scan, Page, PDF Quality, Edit Session and so on) is in [`.agents/CONTEXT.md`](.agents/CONTEXT.md). Architectural decisions are recorded in [`docs/adr/`](docs/adr).

## Getting started

### Prerequisites

- [Flutter SDK](https://docs.flutter.dev/get-started/install)
- A Supabase project
- Google OAuth client IDs (Web and iOS)
- Xcode and CocoaPods for iOS builds (optional, iOS is not published)

### 1. Install dependencies

```bash
flutter pub get
```

### 2. Create your `.env` file

The app reads its configuration from a `.env` file that is bundled as an asset. It is git-ignored, and the **build fails if it is missing**, so create it first:

```bash
cp .env.example .env     # on Windows PowerShell: Copy-Item .env.example .env
```

| Variable | Description |
|---|---|
| `SUPABASE_URL` | Your Supabase project URL |
| `SUPABASE_ANON_KEY` | Your Supabase anon (public) key |
| `GOOGLE_WEB_CLIENT_ID` | Google OAuth Web client ID |
| `GOOGLE_IOS_CLIENT_ID` | Google OAuth iOS client ID |
| `REVENUECAT_ANDROID_KEY` | RevenueCat public SDK key. Not used yet, a placeholder is fine |
| `REVENUECAT_TEST_KEY` | RevenueCat test key. Not used yet, a placeholder is fine |

> Everything in `.env` ends up inside the built app, so put only **public** client identifiers there. Never put a service-role key or any server secret in it.

### 3. Set up the backend

Follow [docs/setup_instructions.md](docs/setup_instructions.md) to create the Supabase tables and policies, enable the auth providers, and configure Android and iOS.

For the AI assistant, follow [docs/ai_assistant_setup.md](docs/ai_assistant_setup.md). The edge function reads these from **Supabase secrets**, not from `.env`:

| Secret | Required | Purpose |
|---|---|---|
| `GEMINI_API_KEY` | Yes | Gemini, used as the main or fallback model |
| `LITELLM_MASTER_KEY` | No | Key for an optional OpenAI-compatible LLM server |
| `FREE_LLM_SERVER_URL` | No | URL of that server. If either of these two is missing, the function falls back to Gemini |

### 4. Run

```bash
flutter run
```

### Android release signing

Release builds read `android/key.properties` (git-ignored), which points at your own keystore. Without it, use debug builds. The published app is `com.anamiapps.xpertscanner`, currently version `1.0.2`. The release keystore is kept in a separate private repository and is never part of this one.

## Status

The project is complete and released on Google Play. It is maintained on a best-effort basis. Payments and subscriptions were removed, so all features are free, with a daily AI request limit.

## Contributing

Issues and pull requests are welcome. A few expectations:

- Follow the conventions in [`.agents/AI_GUIDELINES.md`](.agents/AI_GUIDELINES.md): small, focused changes that match the surrounding style, and `flutter_lints` clean.
- Use the structured commit format described in [`.agents/skills/git-commit-helper/SKILL.md`](.agents/skills/git-commit-helper/SKILL.md).
- If you use an AI coding tool, the project context is loaded automatically from `CLAUDE.md`, `GEMINI.md`, `.cursor/rules/`, and `.github/copilot-instructions.md`. They all point at the same guidelines. Commits with an AI co-author trailer are rejected by the optional pre-push hook (`git config core.hooksPath .githooks`).

## License

Released under the [MIT License](LICENSE).
