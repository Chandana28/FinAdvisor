# FinAdvisor: restart handoff

**Checkpoint date:** 28 December 2026

**Repository:** <https://github.com/Chandana28/FinAdvisor> (public)

**Branch:** `main`

**State:** Browser prototype reviewed; Flutter foundation passes analysis and widget tests. Further implementation is now authorized, starting with Android feasibility and APK validation.

## 1. Read first

1. [README.md](README.md): completed-step checklist and current status.
2. [Requirements.md](Requirements.md): product requirements, privacy constraints, phased plan, and open decisions.
3. This handoff: practical setup, verified evidence, limitations, and next-step candidates.
4. [Browser guide](prototype/README.md) and [Flutter guide](mobile/README.md) for implementation-specific review.

These files are the persistent handoff; retaining the old chat context or browser tabs is not necessary.

## 2. Decisions and working agreement

- Personal spending and budgeting coach, initially for an individual. India/INR is an initial assumption based on UPI use, not a fully confirmed market decision.
- Android first, implemented with Flutter. A second mobile platform is not part of the current slice.
- Make the UI reviewable early. A plain HTML/CSS/JavaScript browser prototype was approved before the Flutter foundation.
- Strict local-only financial processing: no app telemetry, advertising, cloud OCR/LLM, online banking connection, remote inference, sync, export, or portable backup.
- Planned registration uses both email and phone to create one unverified local profile per installation. There is no email/SMS verification, online sign-in, or contact-based recovery. Planned profile updates and account deletion must work locally.
- Priorities such as need/want are separate from spending categories and one-time/recurring context. The precise distinction between need and necessity remains open.
- Use fictional data only in the current demos. Secure storage and app authentication have not been built.
- Ask for user review after each delivered slice and keep progress documentation current.
- Do not mark the entire feasibility phase complete: actual Android build/device validation and security/storage feasibility are outstanding.
- Do not install tools system-wide without approval. Local tool downloads were authorized; Android license acceptance is still pending.
- The owner approved a **public** GitHub repository under `Chandana28`.

## 3. Delivered work and review history

| Slice | Delivered | Evidence / review |
|---|---|---|
| Requirements | Requirements, phase plan, privacy boundary, acceptance checklist, and risks | Persisted in Requirements.md; later updated with local user management and platform decisions. |
| Browser overview | Responsive dashboard, sample transactions, fixed sample budgets, profile view, and demo expense dialog | Browser interaction checks; user approved. |
| Browser local-profile flows | Fictional registration, edit, and delete confirmation; in-memory reset behavior | Browser checks for registration, editing, deletion, validation, and 390px mobile navigation; user approved. |
| Import-review flow | Built-in sample rows, inclusion/exclusion, category/priority editing, and possible-duplicate warning | Browser checks for selection, correction, cancel, add, and totals; user approved. |
| Sample CSV feasibility | Local file reading, constrained CSV parsing, visible row errors, exact paise conversion, duplicate warnings | Four automated parser tests plus browser import checks; user approved. |
| Flutter foundation | Android scaffold; overview, activity, plan, and profile demo screens; two widget tests; source manifest restrictions | Dependency restoration succeeded; clean analysis and two passing widget tests. No APK/device review yet. |
| Publication | Public GitHub repository created; checkpoint pushed to main | CLI authenticated as Chandana28; push succeeded. |

Important local history before publication documentation:

- `6850c98`: initial committed browser prototype, Flutter foundation, and explicit blockers.
- `8812f90`: successful Flutter dependency restoration recorded; lockfile and progress updated.

Use `git log -5 --oneline` for subsequent publication/handoff commits rather than treating those two hashes as the current HEAD.

## 4. File map

| Location | Role |
|---|---|
| `prototype/index.html` | Standalone browser entry point; no server or installation needed. |
| `prototype/styles.css` | Responsive desktop/mobile styling. |
| `prototype/app.js` | In-memory UI state, demo profiles/expenses, import review, and local file-reading flow. |
| `prototype/csv.js` | Sample CSV parser; exposes a browser function and a CommonJS export for tests. |
| `prototype/csv.test.js` | Node.js parser tests. |
| `prototype/sample-expenses.csv` | Fictional sample input. |
| `mobile/lib/main.dart` | Flutter demo entry point and four simple screens. |
| `mobile/test/widget_test.dart` | Overview/privacy-warning and navigation tests. |
| `mobile/pubspec.yaml`, `mobile/pubspec.lock` | Flutter dependencies and resolved versions. |
| `mobile/android` | Generated Android scaffold plus source manifest restrictions. |
| `.tools` | Ignored project-local SDKs, tools, downloads, caches, and setup diagnostics. Not in GitHub. |

## 5. What can be verified now

### Browser prototype

Open `prototype\index.html` directly in a modern browser. Register with its prefilled fictional details. The profile forms deliberately accept only example.com email addresses and the fictional phone placeholders `0000000000` / `1111111111`; those restrictions are for the demo, not the planned production validation.

Try navigating screens, adding a fictional expense, filtering need/want items, editing the demo profile, and deleting it. Import the provided fictional CSV and review rows before adding.

Supported proof-of-concept input:

```csv
date,description,amount
2026-11-25,Green Market,1250.00
2026-11-24,City Transit,180.00
2026-11-23,"Cafe, Example",125.50
```

- Exact header `date,description,amount`.
- Valid `YYYY-MM-DD` dates; positive INR expense amounts with up to two decimals, maximum 1000000.00 per row.
- Quoted descriptions, escaped quotes, BOM, and line endings covered by parser behavior/tests.
- Description length 1-100 characters; 100 KB file limit and at most 1,000 transactions.
- Parsing errors are visible; any invalid rows block adding until the file is corrected.
- CSV duplicates are suggested by matching date, case-normalized description, and exact amount against existing rows and earlier rows in the file. This is not bank-grade reconciliation.
- Users can override category/priority and exclude rows. Nothing is written to persistent storage.

### Automated checks: last passed 28 December 2026

From the project root:

```powershell
node --test .\prototype\csv.test.js
node --check .\prototype\app.js
```

Result: four parser tests passed; JavaScript syntax check passed.

From `mobile`, with the environment below:

```powershell
flutter analyze --no-pub
flutter test --no-pub
```

Result: analysis reported no issues; both widget tests passed. These checks do **not** prove an Android APK builds, launches, or meets privacy/security requirements.

Prior browser checks exercised profile flows, expenses, filters, sample import corrections, cancellation, local CSV reading, repeated-import warnings, invalid-row blocking, and mobile-width overflow/navigation. Browser checks were performed interactively; they are not a persisted automated browser suite.

## 6. Local development environment

Original workspace: `C:\Personal\AI Coder\Projects\FinAdvisor` on Windows. Do not assume a fresh checkout contains SDKs or preserves authentication.

Installed locally:

- Flutter **3.50.4**, bundled Dart **3.14.4**, in `.tools\flutter`.
- Temurin JDK **21.0.13.1+2**, in `.tools\jdk-21.0.13.1+2`.
- GitHub CLI **2.108.0**, in `.tools\gh\bin\gh.exe`.
- Android command-line tools were downloaded under `.tools\android-sdk`, but the move/extraction encountered file locks. Installation is not certified complete.
- Flutter Pub cache used by the successful checks: `.tools\pub-cache`.
- Node.js and Git were already available.

Flutter and JDK archives were checked against their published SHA-256 metadata before extraction. SDK downloads were authorized to remain local to the project. Tool archives and caches are intentionally ignored by Git.

In a new PowerShell terminal at the original project root:

```powershell
$base = (Resolve-Path '.\.tools').Path
$env:FLUTTER_SUPPRESS_ANALYTICS = 'true'
$env:CI = 'true'
$env:PUB_CACHE = Join-Path $base 'pub-cache'
$env:GRADLE_USER_HOME = Join-Path $base 'gradle'
$env:ANDROID_SDK_ROOT = Join-Path $base 'android-sdk'
$env:ANDROID_HOME = $env:ANDROID_SDK_ROOT
$env:JAVA_HOME = Join-Path $base 'jdk-21.0.13.1+2'
$env:APPDATA = Join-Path $base 'appdata'
$env:LOCALAPPDATA = Join-Path $base 'localappdata'
$env:PATH = "$env:JAVA_HOME\bin;$base\flutter\bin;$env:PATH"
Set-Location '.\mobile'
flutter pub get
if ($LASTEXITCODE -eq 0) { flutter analyze --no-pub }
if ($LASTEXITCODE -eq 0) { flutter test --no-pub }
```

These environment changes apply only to that terminal/process and its children. The redirected AppData locations were used to isolate Flutter tool settings; use a **separate, normal terminal** for GitHub authentication so its keyring/configuration is found consistently.

On a fresh machine, install the matching Flutter/JDK tools from their official sources or explicitly approve a newer version and revalidate. Do not commit SDKs into the repository.

## 7. Known limitations and blockers

- The earlier Pub access-denied/rename issue resolved on retry; do not describe it as a current validation blocker. If it returns, report the actual failing command and inspect file-lock causes rather than disabling security software or deleting shared directories.
- Android SDK platform/build packages and licenses are pending. No APK build, emulator, or physical-device launch has been completed.
- The Flutter demo is a separate, smaller implementation, not a wrapper around or a full port of the browser UI.
- Flutter 3.50's generated template uses `material_ui`; the final app follows that pattern. Imports from the deprecated `flutter/material.dart` were replaced, and the unused test import removed.
- Android manifests omit INTERNET permission in main/debug/profile and set `allowBackup=false`. These source settings are not proof of final merged permissions, transfer/backup behavior, or absence of data leakage. Removing debug network permission can affect Flutter debugging/hot reload.
- Android application ID/namespace is still `com.example.finadvisor`. SDK levels follow Flutter defaults. Release signing still uses the generated debug-signing placeholder. Do not distribute as a production app.
- Browser data resets on refresh. Deleting a demo profile clears in-memory profile/transaction state, but static illustrative dashboard totals, chart/category examples, and budgets remain design examples; refresh reloads initial samples.
- Browser CSV parsing handles a deliberately narrow fictional format, not bank/card/UPI statements. It does not reconcile transfers, card payments, refunds, income, or multiple currencies.
- No local database, encrypted persistence, device authentication, cryptographic key lifecycle, secure deletion, OCR/PDF parser, actual financial advice, or release security assessment exists.
- There is no app account backend, verified identity, cloud backup, remote login, or recovery mechanism.
- Public source availability does not imply a reuse license; none has been selected.

## 8. GitHub and publication

- The verified account is `Chandana28`; origin is `https://github.com/Chandana28/FinAdvisor.git`.
- The owner completed GitHub CLI web/device authorization in their own terminal. Earlier background authorization attempts never completed and were stopped.
- GitHub CLI authentication is stored outside tracked project files. Never copy keyring/config contents or tokens into documentation or commits.
- The initial push encountered local credential-helper quoting/cached-authentication problems. A process-only HTTP authorization header using the already-authorized CLI token completed the push without saving the token in the repository or Git configuration.
- Authentication can expire or be revoked. Check account identity before future writes; do not assume past sign-in is still valid. Never ask for passwords/tokens in chat.
- Local commit author configuration was set for the owner's personal identity, not the existing corporate Git identity. Commits include the requested Copilot co-author trailer.
- Verify current remote parity with `git status --short --branch`, `git log -1 --oneline`, and `git ls-remote origin refs/heads/main` when credentials are available. Compare the remote branch hash to `git rev-parse HEAD`.

## 9. Phase status: Phase 2 complete; Phase 3 started

1. Verify/complete the project-local Android command-line tools and SDK; obtain the owner's license acceptance. Identify a physical device or emulator and supported Android versions.
2. [x] Project-local Android SDK, licenses, build tools, platform tools, and NDK completed.
3. [x] Debug APK built successfully and inspected; package ID remains `com.example.finadvisor`, min SDK 24, target/compile SDK 36, and only the app-local dynamic-receiver permission was declared.
4. [x] A medium-phone API 35 emulator booted, installed the debug APK, launched `MainActivity`, and displayed the four demo screens with no crash recorded.
5. [x] Local secure-profile storage, fictional-contact validation, register/edit/delete UI, and device-authentication hooks are complete.
6. [x] App-lock policy, secure-state persistence, migration schema marker, CSV review/import, and account-deletion confirmation are complete at MVP scope.
7. [x] Manual transactions support exact paise, date, type, category, priority, edit, delete, and persistence.
8. [x] Deterministic classification, duplicate warnings, search/filter, dashboard totals, category breakdown, budgets, and budget insights are complete.
9. [x] Phase 2 is complete: analysis passes, 12 tests pass, APK builds, and emulator navigation has been verified without crash-buffer output.
10. Phase 3 begins with independent security review, permission/network verification, accessibility, performance, low-storage, migration, recovery, and pilot gates.
11. [~] Phase 3 hardening scope approved: API 35 emulator plus one agreed physical Android device, fictional local-only pilot data, security baseline, migration/failure testing, accessibility, performance, and release verification.
12. [~] Phase 3 baseline passed: direct dependencies current, 13 tests pass, malformed CSV/JSON handling hardened, lifecycle relock added, APK built, and API 35 emulator navigation verified with no crash-buffer entry.

Product questions still open include supported institutions/formats, Android version/device matrix, required contact fields and data minimization, precise category/priority semantics, treatment of original receipts, legal advice boundaries, and delivery budget/team. Requirements.md contains the full decision list.

## 10. Suggested restart prompt

> Read HANDOFF.md, README.md, and the implementation-progress section of Requirements.md. Confirm the repository and current Git state, summarize the remaining Android feasibility work, and propose the next small reviewable slice. Feature development is paused; wait for my approval before starting a new slice. Keep data local and fictional until security foundations are implemented and verified.
