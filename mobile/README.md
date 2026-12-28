# FinAdvisor Flutter demo

This Android-first Flutter project currently contains only a fictional, in-memory UI demo. Do not enter real personal or financial data. Profile management, authentication, encryption, imports, and real financial calculations are not implemented.

The project was scaffolded with Flutter 3.50.4. The workspace-local SDK is in `..\.tools\flutter`. To run checks from this directory, configure the local Flutter SDK and package cache for your shell, then run `flutter pub get`, `flutter analyze`, and `flutter test`. Android builds also need an Android SDK, accepted SDK licenses, and a device or emulator. Flutter 3.50's generated template uses the standalone `material_ui` package; this app follows that pattern.

The app's Android manifests do not request the network permission and the main application manifest disables Android backup. The Flutter debug/profile templates' network permissions were removed; this can limit debugging and hot reload. These settings are not a security certification, and the final merged manifest and platform behavior must be verified before release.

The existing browser prototype remains available in `..\prototype` for interactive review.

At the 28 December 2026 publication checkpoint, dependency restoration succeeded, `flutter analyze --no-pub` reported no issues, and `flutter test --no-pub` passed both widget tests. No Android APK has been built or run on a device/emulator. See [the handoff](../HANDOFF.md) for the exact workspace-local environment and pending Android setup.
