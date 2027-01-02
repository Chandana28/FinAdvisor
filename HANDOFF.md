# TrueNorthSpend: restart handoff

**Checkpoint date:** 2 January 2027

**Repository:** <https://github.com/Chandana28/FinAdvisor> (public)

**Branch:** `main`

**State:** Phase 3 hardening is in progress, while Phase 2 MVP acceptance remains incomplete. The app is for fictional data only and is not production-safe.

**Current installer (2 January 2027):** Debug APK build code 4022 is at `mobile\build\app\outputs\flutter-apk\app-debug.apk`, SHA-256 `3FA61C01FFD49DBDF2B2718586BFC4B093BC745F711B245510D0CE473CB4D389`. It includes editable PDF/CSV import amounts for correcting OCR/parsing errors, the prominent dashboard analysis action, Need (necessity)/Want/Unclassified chart labels, subtle category colors, local profile display name, automatic first-run tab guide, irreversible local data deletion confirmation, and the previous import, audio, budget, comparison, and category features. Its manifest declares POST_NOTIFICATIONS but no INTERNET or ACCESS_NETWORK_STATE permission. This build has not yet been retested on a device.

**Latest checkpoint:** Product branding is TrueNorthSpend; repository/Android package identifiers remain unchanged. The Flutter UI uses a black `#000000` background, navy `#142D4E` surfaces, blue `#2563EB` accents, and white `#FFFFFF` text. Storage-read and write failures block access with a retry, and controller writes are serialized. Interrupted deletion uses a persistent marker and supports resuming; local deletion warns that transactions cannot be recovered, checks that the transaction store is removed, and requires explicit confirmation without a separate device-authentication prompt. The optional app lock remains separate. Lifecycle locking covers dialogs in widget simulations. Transactions retain Cash/UPI attribution and transfer direction; confirmed transfer matching preserves link integrity across edits and undo. Refunds remain unlinked and excluded from spending and budgets for MVP. Import review displays each amount as editable INR, validates positive values, updates duplicate checks after correction, and defaults rows to UPI, Expense, and Unclassified; transfers still require a direction. Activity guidance is collapsible, transaction history starts with five rows, and document parsing/import shows progress. Home has a prominent Analyze & update dashboard action, budget comparison, a priority chart labeling Need (necessity), Want, and Unclassified, and local rule-based observations; category tiles use distinct subtle colors. Compare lists category budget status. Profiles support a local fictional display name and Home greeting; first-time users get a five-tab guide with help tooltips. Categories can be added, archived, and restored without deleting historical transactions. Optional local alerts are off by default and use generic text. User testing of APK 4011 reported incomplete dictation extraction/spacing, a text-only date field, and unreadable PDFs. Dictation parses supported numeric/spoken amounts and dates while retaining description spacing; if audio omits a date, the transaction form keeps today's default. PDF statement import recognizes one-line dated rows, Google Pay payment/UPI Lite blocks, and ICICI-style dated tables using OCR-preserved column positions; incoming credits and ambiguous rows are surfaced as review warnings rather than imported as expenses. On 2 January 2027, Flutter analysis reported no issues and all 72 widget tests passed. APK 4022 was built and inspected; its manifest declares POST_NOTIFICATIONS but no INTERNET or ACCESS_NETWORK_STATE permission. APK 4022 awaits device retest. Physical-device authentication, notification-permission behavior, backup/restore, process interruption, low storage, secure deletion, and accessibility/usability impact remain unverified. No independent security assessment has been completed.

**Import review note:** Every included PDF/CSV row's amount can be edited in the review step before saving. Positive INR values are validated, and an edited amount recalculates potential duplicates.

**Latest emulator check:** Debug APK build code 4004 with `FLAG_SECURE` installed and launched on the API 36 `medium_phone` x86_64 emulator with software graphics (`emulator-5554`). The Android window manager reported the activity's `SECURE` flag. `screencap` returned a blank app view, the Android recent-apps card exposed no app content, and a UI hierarchy dump confirmed the demo interface remained present to accessibility services. This verifies that earlier build on that emulator only; installer build 4012 has not been installed on an emulator or retested on a phone. User feedback on build 4011 is recorded above; physical-device behavior, backup/restore, device authentication, persistence, and overall app security are not certified.

## 1. Read first

1. [README.md](README.md): completed-step checklist and current status.
2. [Requirements.md](Requirements.md): product requirements, privacy constraints, phased plan, and open decisions.
3. This handoff: practical setup, verified evidence, limitations, and next-step candidates.
4. [Browser guide](prototype/README.md) and [Flutter guide](mobile/README.md) for implementation-specific review.

These files are the persistent handoff; retaining the old chat context or browser tabs is not necessary.

## 2. Decisions and working agreement

- Personal spending and budgeting coach for an individual. India/INR is the selected initial market and currency.
- Android only, implemented with Flutter; minimum API 24 is retained provisionally. The final device matrix and physical pilot phone remain undecided.
- MVP account scope is cash and UPI. PDF adapters cover Google Pay statement blocks and an ICICI-style bank table; generic mapped CSV is a demo flow, not a provider-specific CSV adapter.
- Make the UI reviewable early. A plain HTML/CSS/JavaScript browser prototype was approved before the Flutter foundation.
- Strict local-only financial processing remains current: no app telemetry, advertising, cloud OCR/LLM, online banking connection, remote inference, sync, export, or portable backup. The owner authorized feasibility evaluation of user-initiated encrypted backup only as a separate possible exception; backup/export is not approved or implemented.
- Local registration requires both email and phone to create one unverified profile per installation. There is no email/SMS verification, online sign-in, or contact-based recovery. The rationale for requiring both details remains open.
- Priorities such as need/want are separate from spending categories and one-time/recurring context. “Need” and “necessity” are treated as synonyms; use Need, Want, and Unclassified.
- MVP guidance is limited to transparent, explainable rule-based observations; individualized recommendations are out of scope.
- Desired product feel: **Black background, Navy `#142D4E` surfaces, Blue `#2563EB` accents, and White `#FFFFFF` text**, rounded cards, personable non-presumptive greetings, calm language, and data-backed budget status. Home now uses category-budget comparisons rather than income, with an expense-priority chart and local rule-based analysis. The monthly savings target remains configurable in Plan; broader guidance and greeting personalization remain future work. Never invent progress; respect reduced-motion settings; avoid shame, streaks, and pressure notifications.
- Use fictional data only in the current demos. Secure-storage and authentication hooks exist but are not security-verified.
- Proceed independently; update documentation and commit and push coherent checkpoints.
- Android build and emulator navigation have been verified; physical-device and security validation remain outstanding.
- Do not install tools system-wide without approval. Local tools and Android license acceptance were completed.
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
| `mobile/lib/input_methods.dart` | Dart platform-channel wrappers and user-reviewable audio/receipt field suggestions. |
| `mobile/android/app/src/main/kotlin/com/example/finadvisor/AudioInputHandler.kt` | Android on-device speech, encrypted local attachments, and bundled OCR bridge. |
| `mobile/android/app/src/main/kotlin/com/example/finadvisor/BudgetNotificationHandler.kt` | Opt-in generic local budget-notification bridge. |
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
- Alternatively, map three distinct columns for date, description, and positive INR amount in the Flutter demo. Mapped dates must still use `YYYY-MM-DD`; other columns are ignored, and this does not add bank-format, account, currency, or transfer reconciliation. Refund matching is out of scope under the confirmed MVP policy.
- Valid `YYYY-MM-DD` dates; positive INR expense amounts with up to two decimals, maximum 1000000.00 per row.
- Quoted descriptions, escaped quotes, BOM, and line endings covered by parser behavior/tests.
- Description length 1-100 characters; 100 KB file limit and at most 1,000 transactions.
- Parsing errors are visible; any invalid rows block adding until the file is corrected.
- CSV duplicates are suggested by matching date, case-normalized description, and exact amount against existing rows and earlier rows in the file. This is not bank-grade reconciliation.
- Users can override category/priority and exclude rows. Nothing is written to persistent storage.

### Automated checks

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

Result on 2 January 2027: `flutter analyze --no-pub` reported no issues and `flutter test --no-pub` passed all 72 tests. Prior browser checks passed all four CSV parser tests and `node --check`. Debug APK build code 4022 is at `mobile\\build\\app\\outputs\\flutter-apk\\app-debug.apk`; inspection confirmed package `com.example.finadvisor`, minimum API 24, target API 36, ABIs `arm64-v8a`, `armeabi-v7a`, `x86_64`, POST_NOTIFICATIONS permission, and no INTERNET or ACCESS_NETWORK_STATE permission. It awaits device retest. Automated tests use fake storage and authentication and do **not** establish device privacy/security or full workflow correctness. Receipt OCR quality, backup/restore, notification permission behavior, secure deletion, and accessibility/usability remain unverified on a physical phone.

Prior browser checks exercised profile flows, expenses, filters, sample import corrections, cancellation, local CSV reading, repeated-import warnings, invalid-row blocking, and mobile-width overflow/navigation. Browser checks were performed interactively; they are not a persisted automated browser suite.

## 6. Local development environment

Original workspace: `C:\Personal\AI Coder\Projects\FinAdvisor` on Windows. Do not assume a fresh checkout contains SDKs or preserves authentication.

Installed locally:

- Flutter **3.50.4**, bundled Dart **3.14.4**, in `.tools\flutter`.
- Temurin JDK **21.0.13.1+2**, in `.tools\jdk-21.0.13.1+2`.
- GitHub CLI **2.108.0**, in `.tools\gh\bin\gh.exe`.
- Android SDK, build tools, emulator tools, and accepted licenses are available under `.tools\android-sdk`.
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
- APK build and emulator navigation were completed. At the 1 January checkpoint, build 4011 had not been launched on a device; subsequent user feedback reported testing it and identified dictation, date-picker, and PDF import issues. APK 4022 contains further follow-up fixes and awaits retest; a full physical-device pilot remains unconfirmed.
- The Flutter demo is a separate, smaller implementation, not a wrapper around or a full port of the browser UI.
- Flutter CSV import now allows a reviewable mapping for date, description, and positive INR amount columns when headers differ. Review assigns Cash/UPI and transfer direction; mapping remains generic demo behavior, not a selected provider format. Confirmed transfer links require matching date and exact paise amount, opposite directions, and different Cash/UPI accounts. Refund linking, ambiguous dates, and provider-specific formats remain unsupported.
- Flutter 3.50's generated template uses `material_ui`; the final app follows that pattern. Imports from the deprecated `flutter/material.dart` were replaced, and the unused test import removed.
- Android manifests omit INTERNET permission in main/debug/profile and set `allowBackup=false`. These source settings are not proof of final merged permissions, transfer/backup behavior, or absence of data leakage. Removing debug network permission can affect Flutter debugging/hot reload.
- Android application ID/namespace is still `com.example.finadvisor`. SDK levels follow Flutter defaults. Release signing still uses the generated debug-signing placeholder. Do not distribute as a production app.
- Browser data resets on refresh. Deleting a demo profile clears in-memory profile/transaction state, but static illustrative dashboard totals, chart/category examples, and budgets remain design examples; refresh reloads initial samples.
- Browser CSV parsing handles a deliberately narrow fictional format, not bank/card/UPI statements. It does not reconcile transfers, card payments, refunds, income, or multiple currencies.
- Secure-storage persistence and device-authentication hooks exist, but key lifecycle, app-lock correctness, secure deletion, and release security are not verified. Receipt OCR and constrained statement-PDF adapters are narrow demos; universal statement-PDF parsing, a complete financial database, and actual financial advice do not exist.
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

## 9. Phase status: Phase 2 incomplete; Phase 3 in progress

1. [x] Project-local Android SDK, licenses, build tools, platform tools, and NDK installed; debug APK built and navigation observed on API 35 emulator.
2. [~] Phase 2 demo foundations now preserve import classifications, Cash/UPI attribution, and provenance; support confirmed import undo and user-confirmed transfer linking; show current-month gross expenses; and support a user-set monthly savings goal. Provider-specific UPI formats, full reconciliation, and other acceptance criteria remain incomplete. Refunds remain unlinked and excluded from spending for MVP by product decision.
3. [~] Phase 3 includes simulated read/write failure, overlapping write, deletion recovery, and lifecycle-lock tests; 37 Flutter tests and analysis pass.
4. [ ] Verify write failures, deletion interruption, lifecycle authentication, and OS snapshot protection on actual Android devices; improve any resulting findings.
5. [ ] Complete independent security assessment, migration, permissions/network/backup, accessibility, performance, low-storage, and release checks.
6. [ ] Complete fictional-data pilot on the approved emulator and an agreed physical Android device.

Product questions still open include the physical pilot phone and final Android device matrix, named UPI formats and languages, rationale/data minimization for requiring both contact details, receipt retention/linking, legal disclosures, delivery budget/team/performance targets, and whether encrypted backup should ever be approved after feasibility review. Requirements.md contains the full decision list.

## 10. Suggested restart prompt

> Read HANDOFF.md, README.md, and Requirements.md; confirm Git state and continue the unfinished MVP and Phase 3 hardening. Keep data fictional, update documentation, and commit and push coherent checkpoints. Do not mark release gates complete without evidence.
