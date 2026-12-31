# FinAdvisor Flutter demo

This Android-first Flutter project contains a fictional MVP demo for profile, manual transaction, secure-storage, and CSV import flows. Do not enter real personal or financial data. The encrypted financial database, app-lock policy, migration strategy, independent security assessment, real statement adapters, and production financial calculations are not implemented.

The current app theme uses forest green `#174B3A`, warm ivory `#FBF8EF`, fresh green `#247B55`, and sunshine gold `#F2BD4B`. The intended direction is **Sunshine + Warm Ivory + Gentle Sage** with rounded cards and friendly, restrained illustrations; the current palette is an iteration, not the final design.

The dashboard includes a user-set monthly savings target and shows a current progress estimate and milestone title when current-month income is recorded. Estimates use only this app's dated income/expense entries, exclude transfers/refunds, and are not an account balance; incomplete records may make them inaccurate. The color shifts from sage toward sunshine as progress rises, while text supplies the milestone. Broader wellbeing guidance, greeting personalization, and sunrise/goal animations remain unimplemented; avoid shame, daily streaks, and pressure notifications, and respect reduced-motion preferences.

The project was scaffolded with Flutter 3.50.4. The workspace-local SDK is in `..\.tools\flutter`. To run checks from this directory, configure the local Flutter SDK and package cache for your shell, then run `flutter pub get`, `flutter analyze`, and `flutter test`. Android builds also need an Android SDK, accepted SDK licenses, and a device or emulator. Flutter 3.50's generated template uses the standalone `material_ui` package; this app follows that pattern.

The app's Android manifests do not request the network permission and the main application manifest disables Android backup. The Flutter debug/profile templates' network permissions were removed; this can limit debugging and hot reload. These settings are not a security certification, and the final merged manifest and platform behavior must be verified before release.

The Android `MainActivity` sets `FLAG_SECURE` before Flutter starts to block screenshots and suppress the app's recent-task preview. This also prevents intentional screenshots or screen recording of the app. It is a defense-in-depth platform control, not a guarantee against a compromised device, and must be verified on each supported Android version and device; accessibility and usability impact still need review.

On 31 December 2026, the updated APK was installed on the API 36 software-rendered emulator. Android reported the activity's `SECURE` window flag; a direct screenshot was blank and the recent-apps card exposed no app content. A UI hierarchy dump still found the demo UI, but this is not a physical-device or accessibility assessment. APK inspection reported `allowBackup=false` and no INTERNET permission; actual backup/restore behavior remains unverified.

The existing browser prototype remains available in `..\prototype` for interactive review.

At the 28 December 2026 publication checkpoint, dependency restoration succeeded, `flutter analyze --no-pub` reported no issues, and the widget tests passed. A debug APK was later built and installed on a medium-phone API 35 emulator. See [the handoff](../HANDOFF.md) for the exact workspace-local environment and remaining MVP gates.

On 28 December 2026 the Android feasibility phase progressed further: API 35/36 platforms, build tools 35/36, platform tools, and NDK 28.2.13676358 were installed locally under `..\.tools`. The debug APK built successfully at `build/app/outputs/flutter-apk/app-debug.apk`. APK inspection showed package `com.example.finadvisor`, min SDK 24, target/compile SDK 36, and only the app-local dynamic-receiver permission. This does not verify a device launch or the app's final security and storage behavior.

The medium-phone API 35 emulator booted successfully, installed the debug APK, launched `MainActivity`, and rendered the Home, Activity, Plan, and Profile demo screens. Process and activity checks showed a resumed app process with no crash-buffer entry. Profile and transaction flows are now persistent demo foundations; backup exclusion, app-lock policy, and deletion security remain incomplete.

Phase 2 now adds a local-profile foundation: profile contact data is intended for Android Keystore-backed secure storage through `flutter_secure_storage`, only reserved `example.com` addresses and fictional placeholder phones are accepted, and `local_auth` provides a device-authentication test plus deletion confirmation. The profile is still demo-only and no encrypted financial database exists yet.

The Phase 2 debug APK rebuilt successfully. Merged permission inspection reports `USE_BIOMETRIC`, `USE_FINGERPRINT`, and the app-local dynamic-receiver permission. The financial database, app-lock timeout policy, migration strategy, and secure deletion tests remain pending.

Emulator verification confirmed the registration dialog, saving `alex@example.com` / `0000000000`, profile reload after force-stop and relaunch, edit/delete controls, and cancellation of delete confirmation. This is proof of the profile UI and secure-storage integration, not a completed authentication or deletion-security assessment.

The Activity screen offers a fictional manual expense dialog. It persists entries through secure storage, separates category and priority, and converts decimal INR values into exact integer paise. Valid amounts range from 0.01 to 1000000.00 INR with at most two decimals.

Emulator verification opened the dialog, validated the Description/Amount/Category/Priority fields, and displayed a saved `125.50` INR entry as exact paise-backed `₹125.50` in Activity.

The same Activity foundation now persists the transaction list through `flutter_secure_storage`, reloads it after process restart, supports tap-to-edit, and requires delete confirmation before removal. This remains fictional demo data and is not a migration-complete financial database.

Emulator verification confirmed Android secure preferences contained `finadvisor_demo_transactions`; after force-stop and relaunch, Activity reloaded a persisted `₹125.50` entry with category/priority classification.

CSV import uses the local `.csv` file picker, 100 KB and 1000-row limits, exact paise conversion, invalid-row reporting, duplicate review, and review-before-add UI. It accepts the documented `date,description,amount` header or lets the user map three distinct columns for date, description, and positive INR amount. Mapped dates must remain ISO `YYYY-MM-DD`; other fields are ignored. The picker may expose cloud-backed providers, so the UI warns users to choose only local fictional files. Account/currency interpretation and bank-format, transfer, and refund reconciliation remain future work.

Phase 2 is incomplete. Import review selections persist, repeated rows are flagged, and dashboard/budget gross expenses are limited to the current month; transfers, refunds, and invalid/undated rows are excluded. CSV rows now retain import provenance and the Activity screen offers confirmed undo for the latest import without removing manual transactions or unrelated edits. Import mapping, refund reconciliation, and full acceptance remain open.

Phase 3 is approved and in progress. Planned validation covers the security baseline and threat model, permissions/network/backup/release behavior, migration and secure-state failures, exact arithmetic, accessibility/usability/performance/low-storage tests, and a fictional local-only pilot on the API 35 emulator plus one agreed physical Android device.

On 29 December 2026, storage-read/write failures were changed to block access with retry, transaction changes were serialized, deletion recovery was added, and lifecycle locking was tested with simulated authentication. CSV reading is bounded and malformed quoting is rejected. CSV imports now support reviewable three-column mapping for suitable CSVs, retain import identifiers, and provide confirmed undo in the Activity screen. Monthly savings goals persist locally and drive the dashboard's data-based progress color and current milestone title. Analysis and 37 tests passed before the mapping change. Tests use fake storage and authentication: actual Android process interruption, app-switch snapshots, lock behavior, low storage, and secure deletion remain unverified.

An earlier debug APK installed and launched on a read-only API 36 emulator. Navigation and a fictional transaction were displayed; the subsequent restart/persistence check was interrupted and remains unverified for that build.

The hardening APK was installed on the API 35 medium-phone emulator. Overview totals, Activity import/add controls, Plan budgets, Profile app-lock/delete controls, and persisted transaction data were visible; no crash-buffer entry was recorded.
