.agents/AI_GUIDELINES.md

## Project status

XpertScanner (Flutter, `com.anamiapps.xpertscanner`, v1.0.2) is **complete and published on Google Play**. Work from here is bug fixes and maintenance only: keep changes small and do not add features unless asked.

- Android is the only published platform; iOS code exists but is unreleased.
- Payments/RevenueCat were removed. AI is limited to 10 requests per user per day, enforced in Supabase.
- The repo is public. Never commit `.env`, `android/key.properties`, keystores, or `xpertscanner-secrets/` (a separate private repo, git-ignored). Only public client IDs belong in `.env`.

