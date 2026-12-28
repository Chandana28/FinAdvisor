# FinAdvisor

Android-first, local-only personal finance advisor prototype.

**Status: checkpoint published; feature development paused at the owner's request.**

Repository: [Chandana28/FinAdvisor](https://github.com/Chandana28/FinAdvisor) (public), branch `main`.

**Starting a new session? Read [HANDOFF.md](HANDOFF.md) first.** It contains the restart checklist, environment setup, verification evidence, remaining work, and review requirements.

Do not use real personal or financial data. The browser prototype and Flutter UI are demos, not secure financial applications. No license to reuse this project is specified.

## Review the UI

Open [the browser prototype](prototype/index.html) in a modern browser. No installation or server is required. Register with its prefilled fictional details, navigate the screens, add a demo expense, edit/delete the demo profile, and review sample imports.

For CSV import, select [the fictional sample](prototype/sample-expenses.csv). See the [prototype guide](prototype/README.md) for the supported format and limitations.

## Progress checklist

### Completed and checked

- [x] Requirements and phased delivery plan documented.
- [x] Product decisions recorded: Android first, Flutter, strict local-only/no portable backup, and local unverified profiles.
- [x] Browser dashboard, transactions, sample budgets, and profile screens created.
- [x] Fictional registration, profile editing/deletion, expense entry, and filtering exercised in the browser.
- [x] Import-review UI supports choosing rows and changing classifications before adding.
- [x] Local sample-format CSV parser supports quoted fields, row validation, exact amount parsing, and potential-duplicate warnings.
- [x] Browser checks exercised local CSV reading, repeated import, invalid-row blocking, cancellation, and a mobile-width layout.
- [x] Four Node.js CSV parser tests passed; browser JavaScript syntax checked.
- [x] The owner approved the browser prototype slices through the CSV proof of concept.

### Created, but not fully verified

- [x] Flutter 3.50.4 and JDK 21 downloaded into ignored, project-local tooling directories; version commands succeeded.
- [x] Flutter Android project scaffolded with overview, activity, plan, and profile demo screens.
- [x] Widget tests written for the overview warning and screen navigation.
- [x] Source Android manifests omit the network permission and disable application backup.
- [x] Flutter dependency restoration, clean analysis, and both widget tests passed on 28 December 2026 after retrying installation. The earlier Windows package-cache file-access errors no longer blocked this check. The app follows Flutter 3.50's generated `material_ui` dependency pattern.
- [ ] Android SDK installation and license acceptance. Command-line tools were downloaded, but extraction/move had file-access errors; platform/build packages and licenses remain pending.
- [ ] Android APK build, emulator/device launch, and merged-manifest verification.

### Not implemented

- [ ] Secure local persistence, encryption, key management, device authentication, and secure deletion.
- [ ] Mobile registration/profile management and actual financial workflows.
- [ ] Bank, card, or UPI statement adapters; PDF/receipt OCR.
- [ ] Reconciled financial calculations, real budgets, and explainable advice.
- [ ] Independent security assessment and release readiness.

The overall feasibility phase is **not complete**. The Flutter screens are a foundation only, not a feature-equivalent replacement for the browser prototype.

## Publication checkpoint

Published to the public repository [Chandana28/FinAdvisor](https://github.com/Chandana28/FinAdvisor), branch `main`, on 28 December 2026. GitHub account authorization was verified as `Chandana28`, and the checkpoint push succeeded. Earlier device-authorization attempts did not complete; signing in from the owner's terminal resolved that blocker. Local SDKs, caches, credentials, signing keys, and build outputs are not included.

## Validation

From the project root:

```powershell
node --test .\prototype\csv.test.js
node --check .\prototype\app.js
```

Flutter dependency restoration succeeded. Analysis and both widget tests passed again at the publication checkpoint; the four Node.js tests and JavaScript syntax check also passed. For reproducible local Flutter commands, see [HANDOFF.md](HANDOFF.md) and the [mobile guide](mobile/README.md). Local tools, caches, generated build outputs, machine-specific SDK paths, and signing keys must not be committed.

## Product documentation

See [Requirements.md](Requirements.md) for requirements, privacy boundaries, phase gates, and implementation status. Resume development only after the owner reviews this checkpoint and requests continuation.
