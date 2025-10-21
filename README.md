# Color Analyzer (Flutter) - Starter

This zip contains the single `lib/main.dart` file and a sample `pubspec.yaml`.  
This is a *starter bundle* — to build an APK you should:

## Option A — Build locally (recommended)
1. Install Flutter and Android SDK: https://flutter.dev
2. Create a new project:
   ```bash
   flutter create color_analyzer
   ```
3. Replace `lib/main.dart` in the created project with the `lib/main.dart` from this bundle.
4. Replace `pubspec.yaml` or merge the `csv` dependency (`csv: ^5.0.0`) into your project's `pubspec.yaml`.
5. Run:
   ```bash
   cd color_analyzer
   flutter pub get
   flutter build apk --release
   ```
6. The APK will be at `build/app/outputs/flutter-apk/app-release.apk`.

## Option B — Use GitHub Actions (CI)
1. Create a GitHub repo, push this project, and enable Actions. A sample workflow is included in `.github/workflows/build.yml`.
2. Actions will build the APK and attach it as an artifact.

## Notes
- I cannot compile the APK in this environment, so this bundle helps you build on your machine or via CI.
- If you want, I can also provide instructions to set up Codemagic or a GitHub repo and a workflow file to auto-build the APK.
