# TrueNorthSpend

Android-first, local-only personal finance advisor prototype.

**Status: Phase 3 hardening in progress; Phase 2 MVP acceptance remains open.**

Repository: [Chandana28/FinAdvisor](https://github.com/Chandana28/FinAdvisor) (public), branch `main`.

**Starting a new session? Read [HANDOFF.md](HANDOFF.md) first.** It contains the restart checklist, environment setup, verification evidence, remaining work, and review requirements.

Do not use real personal or financial data. The browser prototype and Flutter UI are demos, not secure financial applications. No license to reuse this project is specified.

The app branding is now **TrueNorthSpend**. The public GitHub repository and internal Android application ID have not been renamed.

## Experience direction

TrueNorthSpend should help people feel, “I understand my money better, and I know what to do next.” The Flutter UI uses a **Black `#000000` background, Navy `#142D4E` surfaces, Blue `#2563EB` accents, and White `#FFFFFF` text**, with calm and accurate financial language and a **Your financial wellbeing** section with progress only when real user data supports it. Gentle motion should respect reduced-motion preferences; no guilt, daily streaks, or pressure notifications. These are product requirements, not all implemented demo features; see [Requirements.md](Requirements.md).

## Review the UI

Open [the browser prototype](prototype/index.html) in a modern browser. No installation or server is required. Register with its prefilled fictional details, navigate the screens, add a demo expense, edit/delete the demo profile, and review sample imports.

For CSV import, select [the fictional sample](prototype/sample-expenses.csv). See the [prototype guide](prototype/README.md) for the supported format and limitations.

The Android demo also offers device-local voice dictation that extracts descriptions and INR amounts spoken as English number words or digits. An explicit spoken date overrides the form's default; if no date is spoken, the transaction keeps today's date. Dictated fields remain editable. Speech recognition requires Android 12+ with an available on-device recognizer; document OCR uses a bundled Latin-script model. The app also includes encrypted voice notes, on-device receipt, invoice, and statement PDF OCR, reviewable CSV imports, a prominent Home action to analyze and refresh dashboard observations, category comparison, and distinct subtle colors for category tiles. The expense-priority chart always labels Need (necessity), Want, and Unclassified, including zero-value labels. Local profiles can include a fictional display name; a first-run guided walkthrough and per-tab tooltips explain Home, Activity, Compare, Plan, and Profile. Profile deletion warns that local data and transactions cannot be recovered, and the explicit confirmation starts deletion without an additional device-authentication step. Import review displays and allows correction of each row's amount; account/type/priority default to UPI/Expense/Unclassified. Generic local over-budget notifications are optional and off by default; no network permission is declared. Arbitrary PDF layouts are not guaranteed. Flutter CSV imports are bounded to 10 MB and 25,000 rows. The browser prototype retains its smaller 100 KB/1,000-row demo limit. User testing of APK 4011 reported incomplete dictation fields, a text-only date field, and unreadable PDFs; APK 4022 includes follow-up statement-format support, the redesigned launcher logo, larger import limits, audio-form validation, import-review updates, and the budget-analysis features, and awaits device retest. Updating the APK preserves current on-device data; use Profile > Delete all local data to begin again, noting that deletion cannot be undone. Transfers are not auto-matched, and refunds intentionally remain unlinked and excluded from spending for MVP.

On PDF/CSV import, each included row's amount can be edited in the review step before saving. Check OCR-read amounts and correct them there; invalid or non-positive values block import.

## Delivery progress

| Phase | Status | Completion gate |
|---|---|---|
| [x] 0. Discovery and decisions | Complete | Initial product, privacy, Android, Flutter, and profile decisions recorded. |
| [x] 1. Prototype and feasibility | Complete | Browser and Flutter UI foundations, APK build, emulator launch, and Android feasibility verified. |
| [~] 2. MVP build | Incomplete | Cash/UPI attribution and user-confirmed transfer linking are implemented; limited Google Pay/ICICI-style PDF adapters now exist, while broader format coverage, reconciliation, and acceptance requirements remain open. Refunds remain unlinked and excluded from spending for MVP. |
| [~] 3. Hardening and pilot | In progress | Security, privacy, accessibility, performance, recovery, and pilot gates pass. |
| [ ] 4. Controlled launch | Not started | Published app, support process, incident handling, and voluntary feedback process active. |
| [ ] 5. Expansion | Not started | Broader statement-PDF parsing, OCR/formats, platforms, backup, and local AI each require separate acceptance gates. |

Use `[x]` for complete, `[~]` for active work, and `[ ]` for not started.

## Confirmed MVP scope (1 January 2027)

- Android only, with minimum API 24 retained for now; the physical pilot device and final support matrix remain to be agreed.
- India and INR; the MVP account scope is cash and UPI.
- The PDF importer has limited Google Pay and ICICI-style statement adapters; broader provider coverage remains unapproved. Generic mapped CSV is a demo flow, not a provider-specific adapter.
- Local registration continues to require both email and phone; neither is verified or used for recovery.
- Strict local-only/no-export remains the current policy. Feasibility evaluation of user-initiated encrypted backup is authorized only as a separate exception; no backup/export is approved or implemented.
- Use Need, Want, and Unclassified, treating “need” and “necessity” as synonyms. MVP guidance is limited to transparent, explainable rule-based observations, not individualized financial recommendations.

### Phase 0: Discovery and decisions

- [x] Android-first platform direction recorded.
- [x] Strict local-only, no-cloud, no-advertising, no-export boundary recorded.
- [x] Flutter implementation and browser-first UI review selected.
- [x] Initial local profile and privacy constraints documented.
- [ ] Final Android OS/device matrix and statement-format decisions.
- [ ] Product and legal advice boundaries confirmed.

### Phase 1: Prototype and feasibility

- [x] Requirements and phased delivery plan documented.
- [x] Browser dashboard, profile, transactions, budgets, and import-review screens created.
- [x] Fictional local profile create/edit/delete flows reviewed.
- [x] CSV parser proof of concept, exact minor-unit conversion, duplicate review, and parser tests completed.
- [x] Browser JavaScript syntax and parser test suite passed.
- [x] Flutter foundation scaffolded with overview, activity, plan, and profile screens.
- [x] Flutter dependencies restored; analysis and both widget tests passed on 28 December 2026.
- [x] Project-local Android SDK platform/build packages, NDK, and licenses completed.
- [x] Debug APK built successfully on 28 December 2026.
- [x] Built APK package, SDK levels, application ID, and permissions inspected.
- [x] Medium-phone API 35 emulator created and booted.
- [x] Debug APK installed and launched successfully on `emulator-5554`.
- [x] Home, Activity, Plan, and Profile demo screens reviewed on the emulator; no crash was recorded.
- [x] Secure local profile storage and device-authentication UI foundation added.
- [x] Updated debug APK built with `USE_BIOMETRIC` and `USE_FINGERPRINT` permissions.
- [x] Emulator verified profile register/save, process-restart persistence, and delete-cancel safety.
- [x] Emulator verified the manual expense dialog and exact paise display for a `125.50` entry.
- [x] Manual entries persist in secure storage in app-owned JSON and support tap-to-edit and confirmed delete.
- [x] Emulator verified process-restart reload of an exact-paise transaction persisted through Android secure storage.
- [x] Flutter CSV import supports local files up to 10 MB and 25,000 rows with exact paise parsing and review-before-add; the browser prototype retains its separate 100 KB/1,000-row limit.
- [ ] Secure storage migration, app-lock behavior, backup exclusion, and account-deletion security verified.

### Phase 2: MVP build

- [~] Secure local persistence and key management: demo integration exists; failure and key-lifecycle verification remain open.
- [~] Device authentication and local profile management: demo flows exist; authentication and deletion need testing.
- [~] Manual transaction entry and editing: demo flows exist; failure and concurrency handling remain open.
- [x] Exact paise conversion and fiction-only manual expense review implemented in the demo.
- [~] CSV review/import: reviewed classifications and Cash/UPI account assignments persist, repeated rows are flagged, and imports have provenance plus confirmed undo; provider-specific formats remain open. Refund rows stay unlinked and excluded from spending for MVP.
- [~] Deterministic classification and duplicate warnings exist. Transfer rows can be linked only after user confirmation when date, exact amount, direction, and Cash/UPI accounts match; linked transfers are excluded from income/expense totals.
- [~] Home compares category-budgeted expenses with their limits, shows a priority pie chart and local rule-based observations, and highlights over-budget areas. A comparison tab and user-managed categories are available; transfers and unlinked refunds remain excluded from spending. Full reconciliation remains open.
- [~] Account deletion supports interruption recovery in simulated storage tests; device and secure-erasure verification remain open.

### Phase 3: Hardening and pilot

- [ ] Independent security assessment and threat-model review.
- [ ] Permission, dependency, network, backup, and release-signing verification.
- [~] Read/write failures, overlapping controller writes, interrupted deletion, and lifecycle locking have automated fake-storage/widget tests; device, migration, and OS snapshot verification remain open.
- [ ] Accessibility, usability, performance, and low-storage testing.
- [ ] API 35 emulator plus agreed physical-device validation.
- [ ] Fictional local-only representative pilot and release checklist.

### Phase 4: Controlled launch

- [ ] Release criteria and support process complete.
- [ ] Store publication and incident-response process active.
- [ ] Voluntary feedback collected outside the app.

### Phase 5: Expansion

- [x] Receipt OCR proof of concept uses a bundled on-device model; physical-device quality/security checks remain open.
- [ ] Statement PDF parsing, broader OCR, and receipt-linking expansion require separate feasibility and acceptance gates.
- [ ] Additional statement formats and platforms.
- [ ] Portable backup or local AI only after explicit privacy/security gates.

The Flutter app is a fictional-data demo, not a completed MVP or production-safe application.

## Publication checkpoint

Published to the public repository [Chandana28/FinAdvisor](https://github.com/Chandana28/FinAdvisor), branch `main`, on 28 December 2026. GitHub account authorization was verified as `Chandana28`, and the checkpoint push succeeded. Earlier device-authorization attempts did not complete; signing in from the owner's terminal resolved that blocker. Local SDKs, caches, credentials, signing keys, and build outputs are not included.

## Validation

From the project root:

```powershell
node --test .\prototype\csv.test.js
node --check .\prototype\app.js
```

As of 2 January 2027, `flutter analyze --no-pub` reports no issues and `flutter test --no-pub` passes all 72 tests; the browser CSV suite passes 4 tests and `node --check` passes. The refreshed universal debug installer is build code 4022 for `arm64-v8a`, `armeabi-v7a`, and `x86_64`; it is debug-signed, about 193 MiB, and intended only for fictional-data testing. Its inspected manifest declares `POST_NOTIFICATIONS` but no `INTERNET` or `ACCESS_NETWORK_STATE` permission. APK 4022 awaits device retest; APK 4011 was user-tested with issues recorded above. Prior API 36 emulator `FLAG_SECURE` observations apply to build code 4004, not this installer. See [HANDOFF.md](HANDOFF.md) and the [mobile guide](mobile/README.md) for installation steps and validation limits.

## Product documentation

See [Requirements.md](Requirements.md) for requirements, privacy boundaries, phase gates, and implementation status.
