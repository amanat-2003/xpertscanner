---
description: "Core AI instructions and coding standards for XpertScanner."
---

# XpertScanner Developer Instructions

Welcome to the XpertScanner Flutter project. When working on this codebase, AI assistants should adhere to the following setup and conventions.

## Core Guidelines

You **must** read and adhere strictly to the simplicity and surgical execution principles outlined in [AI_GUIDELINES.md](../AI_GUIDELINES.md). Treat its contents as your primary system constraints.

## Tech Stack & Architecture

- **Framework**: Flutter with Dart 3+ (`sdk: ^3.11.4`).
- **State Management & DI**: [provider](pubspec.yaml). All business logic and DB operations must be isolated in Provider/Repository layers.
- **Routing**: `go_router`.
- **Backend & Auth**: Supabase (`supabase_flutter`), Google/Apple Sign-In.
- **PDF & Scanning**: `flutter_doc_scanner`, `pdf` package.
- **Structure**: Feature-first (`lib/features/`), Core foundation (`lib/core/`). `main.dart` is exclusively for setup, while `app.dart` contains the `MaterialApp` and routing logic.

## Key Rules & Pitfalls

- **Do NOT use `compute` or `Isolate.run`** for heavy tasks like PDF generation. Explicitly use `Isolate.spawn` with a `ReceivePort` so you can call `isolate.kill()` if the user cancels.
- **Permissions**: Handle camera and storage permissions gracefully using `permission_handler`, including permanent denials.
- **File System**: Generate UUIDs for physical folder names to prevent invalid character crashes. Map this UUID to the user's custom name in Supabase.
- **Pure Build Methods**: Keep `build()` functions strictly pure (return UI only; zero API calls or state mutations).

## Build & Test Commands

- **Run app**: `flutter run`
- **Run tests**: `flutter test`
