# Android build & Gradle troubleshooting

Commands for fixing common Android build failures when running or debugging XpertScanner.

---

## Corrupted Gradle cache (`metadata.bin`)

If debug launch fails with something like:

```text
Error resolving plugin [id: 'dev.flutter.flutter-plugin-loader', version: '1.0.0']
Could not read workspace metadata from .../.gradle/caches/8.14/kotlin-dsl/accessors/.../metadata.bin
```

The Kotlin DSL accessor cache is corrupted or incomplete. Run from the project root:

### Full fix (recommended)

```bash
cd /path/to/xpertscanner

flutter clean
rm -rf android/.gradle android/build build
rm -rf ~/.gradle/caches/8.14/kotlin-dsl ~/.gradle/caches/8.14/scripts
cd android && ./gradlew --stop && cd ..
flutter pub get
```

Then launch again from Cursor (**Run → Start Debugging**) or:

```bash
flutter run -d <device-id>
```

List devices:

```bash
flutter devices
```

The first build after a clean may take a long time while Gradle downloads SDK components (NDK, build-tools, platforms). Later builds are much faster.

### Lighter retry

If the error persists only for kotlin-dsl accessors:

```bash
rm -rf ~/.gradle/caches/8.14/kotlin-dsl
cd android && ./gradlew --stop && cd ..
```

### Nuclear option

If problems continue across Gradle tasks:

```bash
rm -rf ~/.gradle/caches/8.14
cd android && ./gradlew --stop && cd ..
```

---

## Run and debug the app (not tests)

Use `.vscode/launch.json` configurations such as **XpertScanner (Debug)** or **XpertScanner (Android)**.

- **F5** / **Run → Start Debugging** launches `lib/main.dart` with breakpoints.
- **Debug Test** on files under `test/` only runs widget/unit tests — that is not the running app.

Terminal alternative:

```bash
flutter run -d 2201116SI   # replace with your device id from `flutter devices`
```
