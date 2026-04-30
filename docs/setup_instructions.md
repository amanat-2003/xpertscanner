# XpertScanner — Setup Instructions

Complete manual setup steps required before building and running the app.

---

## 1. Supabase Project Setup

### 1.1 Create a Supabase Project

1. Go to [https://supabase.com/dashboard](https://supabase.com/dashboard)
2. Create a new project. Note down:
   - **Project URL** (e.g. `https://xxxx.supabase.co`)
   - **Anon public key** (from Settings → API)

### 1.2 Create Database Tables

Run the following SQL in the **SQL Editor**:

```sql
-- ==============================
-- 1. users table
-- ==============================
CREATE TABLE public.users (
  id         UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  user_id    UUID UNIQUE NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  username   TEXT,
  email      TEXT NOT NULL,
  avatar_url TEXT,
  auth_provider TEXT NOT NULL,
  created_at TIMESTAMPTZ DEFAULT now(),
  updated_at TIMESTAMPTZ DEFAULT now()
);

-- RLS
ALTER TABLE public.users ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can read own row" ON public.users
  FOR SELECT USING (auth.uid() = user_id);

CREATE POLICY "Users can insert own row" ON public.users
  FOR INSERT WITH CHECK (auth.uid() = user_id);

CREATE POLICY "Users can update own row" ON public.users
  FOR UPDATE USING (auth.uid() = user_id);


-- ==============================
-- 2. app_features table
-- ==============================
CREATE TABLE public.app_features (
  id                       BIGSERIAL PRIMARY KEY,
  key                      TEXT UNIQUE NOT NULL,
  label                    TEXT NOT NULL,
  description              TEXT NOT NULL,
  is_free                  BOOLEAN DEFAULT true,
  is_yet_to_be_implemented BOOLEAN DEFAULT false,
  display_order            INT NOT NULL
);

-- RLS — public read-only
ALTER TABLE public.app_features ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Anyone can read features" ON public.app_features
  FOR SELECT USING (true);

-- Seed data
INSERT INTO public.app_features (key, label, description, is_free, is_yet_to_be_implemented, display_order) VALUES
  ('scan',            'Document Scanning',    'Scan documents with camera',       true,  false, 1),
  ('ocr',             'OCR Text Extraction',  'Extract text from scans',          true,  true,  2),
  ('pdf',             'Save as PDF',          'Export scans as PDF files',         true,  false, 3),
  ('organize',        'Folders & Organization','Organize scans in folders',        true,  false, 4),
  ('signature',       'Add Signatures',       'Sign documents digitally',         true,  true,  5),
  ('password',        'Password Protection',  'Protect PDFs with password',       true,  true,  6),
  ('watermark',       'Add Watermark',        'Stamp pages with watermark',       true,  true,  7),
  ('cloud_sync',      'Cloud Sync',           'Sync to Google Drive & iCloud',    false, true,  8),
  ('ai_summarize',    'AI Summarize',         'Get TL;DR of documents',           false, true,  9),
  ('ai_translate',    'AI Translate',          'Translate to 90+ languages',       false, true, 10),
  ('ai_ask_doc',      'Ask This Doc',         'Chat with your documents',         false, true, 11),
  ('ai_rewrite',      'AI Rewrite',           'Improve tone and clarity',         false, true, 12),
  ('unlimited_scans', 'Unlimited Scans',      'No scan limits',                   false, false,13);


-- ==============================
-- 3. folders table
-- ==============================
CREATE TABLE public.folders (
  id          UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  folder_name TEXT NOT NULL,
  user_id     UUID NOT NULL REFERENCES public.users(user_id) ON DELETE CASCADE,
  created_at  TIMESTAMPTZ DEFAULT now(),
  UNIQUE(user_id, folder_name)
);

ALTER TABLE public.folders ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can CRUD own folders" ON public.folders
  FOR ALL USING (auth.uid() = user_id);


-- ==============================
-- 4. scans table
-- ==============================
CREATE TABLE public.scans (
  id                   UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  scan_name            TEXT NOT NULL,
  scan_path            TEXT NOT NULL,
  user_id              UUID NOT NULL REFERENCES public.users(user_id) ON DELETE CASCADE,
  folder_name          TEXT,
  no_of_pages          INT NOT NULL DEFAULT 0,
  page_names_in_order  TEXT[] NOT NULL DEFAULT '{}'::TEXT[],
  pdf_filename         TEXT,
  created_at           TIMESTAMPTZ DEFAULT now(),
  updated_at           TIMESTAMPTZ DEFAULT now(),
  UNIQUE(user_id, scan_name)
);

ALTER TABLE public.scans ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can CRUD own scans" ON public.scans
  FOR ALL USING (auth.uid() = user_id);
```

---

## 2. Supabase Authentication Providers

### 2.1 Enable Email/Password

1. In Supabase Dashboard → Authentication → Providers
2. Enable **Email** provider (enabled by default)
3. Optionally disable "Confirm email" for development

### 2.2 Enable Google Sign-In

1. Go to [Google Cloud Console](https://console.cloud.google.com/)
2. Create a new project or select existing one
3. Go to **APIs & Services → Credentials**
4. Create **OAuth 2.0 Client ID**:
   - **Web application** — note the Client ID (this is `GOOGLE_WEB_CLIENT_ID`)
   - **Android** — use package name `com.anamiapps.xpertscanner` and your SHA-1 fingerprint
   - **iOS** — use bundle ID `com.anamiapps.xpertscanner`, note the iOS Client ID (`GOOGLE_IOS_CLIENT_ID`)
5. In **Supabase Dashboard → Authentication → Providers → Google**:
   - Enable Google
   - Paste the **Web Client ID** and **Client Secret**

#### Get SHA-1 for Android (debug):
```bash
cd android
./gradlew signingReport
```

#### iOS GoogleService-Info.plist:
- Download `GoogleService-Info.plist` from Firebase/Google Cloud Console
- Place it in `ios/Runner/`
- Add the `REVERSED_CLIENT_ID` as a URL scheme in `ios/Runner/Info.plist`:
```xml
<key>CFBundleURLTypes</key>
<array>
  <dict>
    <key>CFBundleURLSchemes</key>
    <array>
      <string>com.googleusercontent.apps.YOUR_IOS_CLIENT_ID</string>
    </array>
  </dict>
</array>
```

### 2.3 Enable Apple Sign-In

1. Go to [Apple Developer Portal](https://developer.apple.com/account/)
2. Go to **Certificates, Identifiers & Profiles → Identifiers**
3. Select your App ID (or create one with bundle ID `com.anamiapps.xpertscanner`)
4. Enable **Sign In with Apple** capability
5. Create a **Service ID** for web/Supabase:
   - Identifier: e.g. `com.anamiapps.xpertscanner.auth`
   - Enable "Sign In with Apple"
   - Configure domains: add your Supabase project URL (e.g. `xxxx.supabase.co`)
   - Return URL: `https://xxxx.supabase.co/auth/v1/callback`
6. Create a **Key** with Sign In with Apple enabled, download the `.p8` file
7. In **Supabase Dashboard → Authentication → Providers → Apple**:
   - Enable Apple
   - Enter your Service ID, Team ID, Key ID, and upload the `.p8` private key

#### Xcode Configuration:
1. Open `ios/Runner.xcworkspace` in Xcode
2. Select the Runner target → **Signing & Capabilities**
3. Click **+ Capability** → Add **Sign In with Apple**

---

## 3. Platform Configuration

### 3.1 Android — `android/app/src/main/AndroidManifest.xml`

Ensure these permissions are present:
```xml
<uses-permission android:name="android.permission.CAMERA" />
<uses-permission android:name="android.permission.INTERNET" />
<!-- For saving to gallery on Android <13 -->
<uses-permission android:name="android.permission.WRITE_EXTERNAL_STORAGE"
    android:maxSdkVersion="32" />
<uses-permission android:name="android.permission.READ_MEDIA_IMAGES" />
```

### 3.2 iOS — `ios/Runner/Info.plist`

Add these keys:
```xml
<key>NSCameraUsageDescription</key>
<string>XpertScanner needs camera access to scan documents.</string>
<key>NSPhotoLibraryAddUsageDescription</key>
<string>XpertScanner needs access to save scanned images to your gallery.</string>
```

### 3.3 iOS — Podfile

Ensure the minimum iOS deployment target is set (in `ios/Podfile`):
```ruby
platform :ios, '14.0'
```

---

## 4. Edge Function — `delete_user`

The Settings → "Delete account" action calls a Supabase Edge Function that runs with the service-role key. Without it, account deletion will fail.

### 4.1 Create the function

```bash
supabase functions new delete_user
```

### 4.2 Replace `supabase/functions/delete_user/index.ts` with:

```ts
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'

Deno.serve(async (req) => {
  const authHeader = req.headers.get('Authorization')
  if (!authHeader) return new Response('Unauthorized', { status: 401 })

  const admin = createClient(
    Deno.env.get('SUPABASE_URL')!,
    Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!,
  )
  const userClient = createClient(
    Deno.env.get('SUPABASE_URL')!,
    Deno.env.get('SUPABASE_ANON_KEY')!,
    { global: { headers: { Authorization: authHeader } } },
  )

  const { data: { user }, error } = await userClient.auth.getUser()
  if (error || !user) return new Response('Unauthorized', { status: 401 })

  // Cascade-delete app data (users / scans / folders rows are
  // ON DELETE CASCADE wired to auth.users, so deleting the auth user
  // is sufficient).
  const { error: delErr } = await admin.auth.admin.deleteUser(user.id)
  if (delErr) return new Response(delErr.message, { status: 500 })

  return new Response(JSON.stringify({ ok: true }), {
    headers: { 'content-type': 'application/json' },
  })
})
```

### 4.3 Deploy

```bash
supabase functions deploy delete_user --no-verify-jwt=false
```

---

## 5. Environment Configuration

Configuration values (Supabase URLs, Client IDs) are now placed directly in `lib/core/config/app_config.dart`. 

### Required variables to be set in `app_config.dart`:
- `supabaseUrl`: Your Supabase project URL
- `supabaseAnonKey`: Your Supabase anon/public key
- `googleWebClientId`: Google OAuth Web Client ID
- `googleIosClientId`: Google OAuth iOS Client ID

### Run command:
```bash
flutter run
```

### For VS Code — `.vscode/launch.json`:
```json
{
  "version": "0.2.0",
  "configurations": [
    {
      "name": "XpertScanner (Debug)",
      "type": "dart",
      "request": "launch",
      "program": "lib/main.dart"
    }
  ]
}
```

---

## 5. Install Dependencies

```bash
flutter pub get
```

---

## 6. iOS Pod Install

```bash
cd ios && pod install && cd ..
```

---

## 7. Verify Package Name

The package name should already be `com.anamiapps.xpertscanner`. Verify:
- **Android**: `android/app/build.gradle.kts` → `applicationId`
- **iOS**: Xcode → Runner target → Bundle Identifier

---

## 8. Pre-flight Checklist

- [ ] Supabase project created, URL + anon key noted
- [ ] All 4 SQL tables created and seeded
- [ ] RLS policies applied
- [ ] Email auth enabled in Supabase
- [ ] Google OAuth client IDs created (Web + Android + iOS)
- [ ] Google provider configured in Supabase dashboard
- [ ] Apple Sign In capability added in Xcode
- [ ] Apple Service ID + Key created and configured in Supabase
- [ ] Android permissions added to `AndroidManifest.xml`
- [ ] iOS `Info.plist` camera/photo permissions added
- [ ] iOS `Podfile` platform set to `14.0`+
- [ ] `--dart-define` values set in launch config
- [ ] `flutter pub get` succeeds
- [ ] `cd ios && pod install` succeeds
- [ ] App builds and runs on both Android emulator and iOS simulator
