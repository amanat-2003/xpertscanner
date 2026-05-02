# UI Revamp — Setup Instructions

Steps you must complete before the redesigned app compiles and runs correctly.
Items are ordered by priority: the first two sections are blockers; the rest are platform-specific polish.

---

## 1. Run `flutter pub get`

Six new packages were added to `pubspec.yaml` during the redesign:

| Package | Version | Used for |
|---|---|---|
| `google_fonts` | ^6.2.1 | Space Grotesk typography |
| `lottie` | ^3.3.1 | Animated empty states and onboarding background |
| `flutter_animate` | ^4.5.2 | Staggered card entrances, pulsing PDF icon |
| `shimmer` | ^3.0.0 | Skeleton loading cards |
| `custom_refresh_indicator` | ^4.0.0 | Custom pull-to-refresh in Library and Finder tabs |
| `shared_preferences` | ^2.3.3 | Persisting the dark/light mode preference |

Run from the project root:

```bash
flutter pub get
```

If you target iOS, also run:

```bash
cd ios && pod install && cd ..
```

---

## 2. Add Lottie Animation Files

The `assets/lottie/` folder is declared in `pubspec.yaml` and exists on disk, but is currently empty. Three JSON files are required.

### Files needed

| Filename | Where it is used | Search term on LottieFiles |
|---|---|---|
| `onboarding_bg.json` | Onboarding page background loop | `document scan wave loop` |
| `empty_library.json` | Library tab empty state | `no documents empty state` |
| `empty_finder.json` | Finder tab empty state | `empty folder files` |

### How to download

1. Go to [lottiefiles.com](https://lottiefiles.com) and search each term above.
2. Filter results by **Free** license.
3. Open the animation, click **Download → Lottie JSON**.
4. Rename the file to the exact filename in the table above.
5. Place all three files in:
   ```
   assets/lottie/
   ```

> **If you skip this step:** All three `Lottie.asset()` calls have `errorBuilder` fallbacks, so the app will not crash — it will display a static icon instead of the animation. However, Flutter's asset bundler requires at least one file in a declared asset directory, so a completely empty `assets/lottie/` folder **will cause a build error**. You must add at least one `.json` file (or a placeholder) before running `flutter build` or `flutter run`.

### Quick workaround while you find the right animations

Place any valid Lottie JSON in the folder temporarily:

```bash
echo '{"v":"5.5.7","fr":30,"ip":0,"op":60,"w":100,"h":100,"nm":"placeholder","ddd":0,"assets":[],"layers":[]}' \
  > assets/lottie/onboarding_bg.json

cp assets/lottie/onboarding_bg.json assets/lottie/empty_library.json
cp assets/lottie/onboarding_bg.json assets/lottie/empty_finder.json
```

This produces a transparent 100×100 animation (invisible) — the `errorBuilder` fallback icons will appear, and the app will build and run fine.

---

## 3. Android — Edge-to-Edge

`main.dart` now calls `SystemUiMode.edgeToEdge` so the app renders behind the status bar and navigation bar. For this to work correctly on Android, the activity must use a transparent system bar theme.

### 3.1 `android/app/src/main/res/values/styles.xml`

Open the file and ensure the launch theme (or the normal theme) does **not** set opaque system bars:

```xml
<style name="NormalTheme" parent="@android:style/Theme.Light.NoTitleBar">
    <item name="android:windowBackground">@android:color/white</item>
    <!-- Remove or do NOT add these lines: -->
    <!-- <item name="android:statusBarColor">...</item> -->
    <!-- <item name="android:navigationBarColor">...</item> -->
</style>
```

Flutter 3.22+ handles this automatically when targeting Android 15 (API 35). If your Flutter SDK is older, add:

```xml
<item name="android:windowTranslucentStatus">true</item>
<item name="android:windowTranslucentNavigation">true</item>
```

### 3.2 `android/app/build.gradle.kts` — minimum SDK

The `GlassContainer` widget uses `BackdropFilter` (blur). On Android, blur compositing requires API 31+. Everything still renders on lower API levels — the blur is simply skipped (the widget detects `MediaQuery.disableAnimations` and falls back to a solid semi-transparent color). No code change needed, but note the visual difference on Android < 31.

---

## 4. iOS — Nothing new needed

All new packages (`lottie`, `flutter_animate`, `shimmer`, `custom_refresh_indicator`, `shared_preferences`, `google_fonts`) are pure-Dart or have pre-existing iOS support. No new `Info.plist` keys, entitlements, or Xcode capabilities are required beyond what is already documented in `docs/setup_instructions.md`.

---

## 5. Google Fonts — Network Access

`google_fonts` fetches font files on first launch and caches them. This means:

- **Development / CI**: Works as long as the device has internet. Fonts are cached after the first run.
- **Release / offline use**: Fonts fall back to the system default if they cannot be downloaded and have not yet been cached.

To bundle Space Grotesk as a local asset (no network dependency), download the font from Google Fonts, add the `.ttf` files to `assets/fonts/`, declare them in `pubspec.yaml`, and replace `GoogleFonts.spaceGroteskTextTheme(...)` in `lib/core/theme/app_theme.dart` with a standard `TextTheme` pointing to your local font family.

---

## 6. Theme Provider — Dark Mode Default

`ThemeProvider` (`lib/core/providers/theme_provider.dart`) defaults to dark mode on first launch. The preference is persisted via `shared_preferences` under the key `isDarkMode`.

- On **first install**: app opens in dark mode.
- After the user toggles the theme: their choice is remembered across restarts.
- To change the default for new installs: edit `bool _isDark = true;` in `ThemeProvider`.

---

## 7. Pre-flight Checklist

- [ ] `flutter pub get` succeeds (no version conflicts)
- [ ] All 3 Lottie JSON files present in `assets/lottie/` (or placeholders added)
- [ ] `cd ios && pod install` succeeds (iOS only)
- [ ] Android `styles.xml` does not block edge-to-edge (check transparent system bars)
- [ ] App hot-restarts in dark mode with Space Grotesk font visible
- [ ] Onboarding page loads (Lottie background loops, or fallback is silent)
- [ ] Library tab shows shimmer skeleton on first load, then scan cards
- [ ] Finder tab shows shimmer grid on first load, then folders/scans
- [ ] Tapping any button produces a haptic + scale bounce
- [ ] FAB hides when scrolling down, reappears when scrolling up
