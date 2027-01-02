# Personal finance advisor: product requirements and delivery plan

**Status:** Draft for discussion

**Date:** 2 January 2027

**Product:** TrueNorthSpend

### Decisions recorded for the initial prototype

- **Target:** Android first; use an interactive browser prototype for early UI review before building the mobile app.
- **Implementation:** Flutter, with Android as the first target. Set up development tools inside the project rather than changing system-wide settings.
- **Privacy and recovery:** Strict local-only; no export or portable backup. Device loss, app removal, or reset can permanently erase data. Any change requires a new product decision.
- **Prototype boundary:** Use fictional data only. The browser prototype is not a secure financial app and must not accept real personal or financial information.

### Current MVP scope decisions (2 January 2027)

- Android only, retaining minimum API 24 for now. The final supported device matrix and physical pilot phone are not yet agreed.
- India/INR is the initial market and currency. MVP account scope is cash and UPI.
- The PDF importer now has limited Google Pay and ICICI-style statement adapters requested for user testing. Broad provider coverage and provider-specific CSV import remain unapproved.
- Local registration continues to require both email and phone. They remain unverified and are not login credentials or recovery mechanisms.
- Strict local-only/no-export remains current. The owner authorized evaluating user-initiated encrypted backup only as a separate possible privacy exception; this does not approve backup/export implementation.
- “Need” and “necessity” are synonyms; use Need, Want, and Unclassified. MVP guidance is limited to transparent, explainable rule-based observations, not individualized recommendations.
- Profile display names are optional, local-only, and must remain fictional in this demo. A first-run guide explains all five tabs; it can be reopened from Help.
- Updating an APK must preserve existing local data. Users can explicitly delete local data, including transactions, after an irreversible-action warning; do not clear test data automatically on upgrade.

### Implementation progress

- **Phase 0 discovery: complete.** Android-first, strict no-export, local unverified registration, and browser-first UI review decisions are recorded. The current MVP scope decisions are recorded above; the final Android device matrix, pilot phone, and named UPI statement formats remain open.
- **Phase 1 prototype and feasibility: complete.** A browser-only demo covers onboarding, a local-profile flow, dashboard, sample transactions, budgets, and import review. A local CSV proof of concept reads a documented fictional expense format, validates rows, flags exact potential duplicates, and allows corrections before adding. Demo data remains in memory and resets on refresh.
- **Flutter foundation checked:** An Android Flutter project now contains overview, activity, plan, and profile demo screens. Dependency restoration, clean analysis, widget tests, APK build, merged-permission inspection, and emulator navigation all passed on 28 December 2026.
- **Phase 2 MVP build: incomplete.** Fictional profile, transaction, import, dashboard, budget, and deletion demo foundations exist. Transactions retain Cash/UPI account attribution and transfer direction; import review defaults to UPI, Expense, and Unclassified while allowing corrections, including editing a recognized amount before saving. A user can link two transfer rows only when their date and exact paise amount match, directions are opposite, and accounts differ; transfers remain excluded from income/expense totals. Older transaction records without attribution remain Unassigned. Provider-specific UPI formats and broader reconciliation remain incomplete. Per the 1 January 2027 product decision, refunds remain unlinked and excluded from spending and budgets for MVP; refund-to-expense matching is out of scope.
- **Phase 3 hardening and pilot: approved.** Scope includes security baseline and threat model, permissions/network/backup/release verification, migration and secure-state failure tests, accessibility/usability/performance/low-storage validation, and a fictional local-only pilot on the API 35 emulator plus one agreed physical Android device.
- **Phase 3 hardening:** Storage-read/write failures now block access with retry, controller changes are serialized, interrupted deletion can resume, and lifecycle locking covers dialogs in widget simulations. Local deletion warns that transactions cannot be recovered, requires explicit confirmation, verifies that the transaction store is removed, and does not add a separate device-authentication gate; the optional app lock remains separate. Android `MainActivity` sets `FLAG_SECURE`; on the API 36 emulator, screenshots were blank, the recent-apps card exposed no app content, and the UI hierarchy remained accessible. Flutter analysis reports no issues and all 72 widget tests pass. Debug APK build code 4022 was built and inspected; its manifest declares POST_NOTIFICATIONS but no INTERNET or ACCESS_NETWORK_STATE permission. User testing of APK 4011 reported dictation, date-entry, and PDF-reading issues; APK 4022 awaits device retest. Physical-device authentication, notification-permission behavior, backup/restore, process interruption, low storage, accessibility/usability impact, and secure deletion remain unverified.
- **Input format foundation:** Android has on-device speech dictation (Android 12+ only, with no cloud fallback), locally recorded voice notes, bundled on-device receipt OCR for images and PDFs, reviewable CSV imports, and constrained PDF statement imports. Dictation suggests editable descriptions, common spoken/numeric INR amounts, and explicit/relative dates; manual transaction dates open a picker defaulted to today. Generic mapped CSV is demo-only; no provider-specific CSV format is selected. PDF import supports one-line dated rows, Google Pay transaction blocks (`Paid to` and UPI Lite top-ups), and the ICICI-style dated table with withdrawal/deposit columns. Every included imported amount can be edited in the review screen to correct OCR or parsing errors before saving. Incoming credits are excluded with a review warning; unclear table rows are skipped with a warning. Arbitrary PDF layouts are not guaranteed. Retained audio/receipt files are encrypted with an Android Keystore AES-GCM key; receipt retention is opt-in. Budgets are configured separately, not imported as income or transaction rows. Refunds remain unlinked and excluded from spending; physical-device validation of the native input flows remains outstanding.
- **Experience direction recorded:** Home has a prominent Analyze & update dashboard action, compares expenses in budgeted categories with their monthly limits, labels/color-codes within, approaching (90% or more), and over-budget status, and provides local rule-based observations. Its priority chart always labels Need (necessity), Want, and Unclassified, even when a value is zero; Need and necessity remain one category. Category tiles use distinct subtle colors. Compare and add/archive/restore category controls are implemented. Local profile names can personalize Home; a first-run guided walkthrough and per-tab tooltips cover Home, Activity, Compare, Plan, and Profile. The monthly savings target remains configurable in Plan but is separate from Home's budget calculation. Local budget notifications are optional, generic, and off by default; broader wellbeing guidance and accessible animations remain design targets.
- **Latest Android check:** The current x86_64 debug APK rendered the dashboard and unset-goal prompt on the API 36 `medium_phone` emulator using software graphics. The AVD has no goal configured; milestone/color behavior is covered by widget tests. This confirms visual launch only; physical-device behavior and security remain unverified.
- **Phase 3 emulator baseline:** The hardening APK installed and launched on API 35; Overview, Activity, Plan, and Profile controls were visible, persisted totals loaded, and the crash buffer remained empty.
- **Android build completed:** API 35/36 platforms, build tools 35/36, platform tools, and NDK 28.2.13676358 are installed under `.tools`. A debug APK was built successfully and inspected for package identity, SDK levels, native ABIs, and declared permissions.
- **Android emulator launch completed:** A medium-phone API 35 emulator booted successfully, the debug APK installed and launched, and Home, Activity, Plan, and Profile rendered during manual emulator navigation. No crash was recorded. Phase 2 implementation also uses secure-state storage and app-lock controls; independent hardening remains Phase 3.
- **MVP Phase 2 started:** A secure local-profile foundation has been added with `flutter_secure_storage`, fictional reserved-contact validation, profile create/edit/delete UI, and `local_auth` hooks. Android verification and the encrypted financial database remain pending.
- **Profile emulator verification:** The fictional profile saved and reloaded after app force-stop, edit/delete controls appeared, and delete cancellation preserved the profile. Full device authentication and secure-deletion tests remain pending.
- **Manual transaction foundation:** Phase 2 now includes an in-memory reviewable expense entry flow with exact INR minor-unit conversion, category/priority selection, validation, and 100-character description limits. Encrypted persistence and editing remain pending.
- **Manual transaction emulator verification:** The Activity dialog opened and a fictional `125.50` INR entry displayed as `₹125.50`; category and priority remained separate. Persistence and editing remain pending.
- **Secure transaction persistence foundation:** Manual entries now serialize exact paise and classification into app-owned secure storage, reload after process restart, and provide edit/delete confirmation. Full database migration, transactions, undo, and account reconciliation remain pending.
- **Secure transaction emulator verification:** Android secure preferences contained the transaction key; force-stop and relaunch reloaded the persisted `₹125.50` entry in Activity.
- **CSV import foundation:** The MVP now includes constrained local CSV selection, exact header and row validation, exact paise conversion, malformed UTF-8 handling, and review-before-add UI. Duplicate matching and supported-bank-format adapters remain pending.
- **Not yet implemented:** A complete encrypted financial database, app-lock timeout policy, migration strategy, secure-deletion security assessment, additional bank/UPI adapters, universal statement-PDF parsing beyond the tested one-line, Google Pay, and ICICI-style layouts, reconciled persistent calculations, and financial advice. Receipt OCR is a narrow demo proof of concept and is not production validated. Profile and manual-transaction foundations are implemented only with fictional demo data.
- **Verification so far:** Browser checks cover demo registration, profile editing and deletion, input validation, expense entry, filtering, and mobile-width layouts. Import review was checked for duplicate exclusion, empty selection, classification corrections, adding rows, updated demo totals, cancellation, local sample CSV reading, repeat-import warnings, and invalid-row blocking. Node.js tests cover the CSV parser and its exact minor-unit conversion; JavaScript syntax was checked.
- **Environment:** Project-local Flutter 3.50.4 and JDK 21, Android SDK API 35/36, build tools, platform tools, emulator tooling, and NDK 28.2.13676358 are available under `.tools`. Project-local analysis, widget tests, parser tests, APK builds, and emulator launch checks pass.
- **Review status:** The initial dashboard, local-profile workflow, sample import review, CSV proof of concept, secure-profile foundation, exact-money manual-entry foundation, persisted transactions, and constrained CSV foundation have implementation and verification evidence. Phase 2 acceptance and security gates remain open.
- **Review cadence:** Continue authorized work independently, update documentation, and commit and push coherent checkpoints.
- **Historical halt checkpoint:** The owner previously requested a halt after the browser/Flutter prototype and publication. That halt is superseded by this restart; work has progressed through Android feasibility and into the MVP build.
- **Publication status:** Published to the public repository [Chandana28/FinAdvisor](https://github.com/Chandana28/FinAdvisor), branch `main`, on 28 December 2026. Account identity and successful push were verified after the owner completed CLI authorization from their terminal. Flutter analysis and both widget tests, four CSV parser tests, and browser JavaScript syntax checks passed again at this checkpoint.
- **Restart instructions:** Read [HANDOFF.md](HANDOFF.md) and the root README before continuing. They record tooling setup, verified behavior, known limitations, and pending Android/security work.

## 1. Product vision

Help individuals understand their spending, identify practical ways to improve it, and track progress without sending their financial information to a server. The app should work offline and make it easy to review and correct imported data.

The initial product is a **personal budgeting and spending-coaching tool**, not a bank, investment platform, tax adviser, or substitute for a licensed financial adviser. It must not move money or recommend specific investments.

### Experience direction

The desired outcome is for people to leave thinking, **“I understand my money better, and I know what to do next.”** Design for trust, clarity, and a sense of progress rather than pressure to spend less or return every day.

- Use a crisp fintech visual language with a **Black `#000000` background, Navy `#142D4E` surfaces, Blue `#2563EB` accents, and White `#FFFFFF` text**, rounded cards, and restrained styling. Keep text and controls readable with sufficient contrast; do not rely on color alone.
- Make the greeting feel personal but not presumptive. A gentle line such as “A little clarity for your money today” may accompany the greeting. Use a display name only when the user has chosen to provide one.
- Keep financial information accurate and emotionally calm. Show negative balances and unfavorable results honestly, using neutral/supportive presentation and clear context rather than alarming colors, blame, or shame.
- Include a **Your financial wellbeing** area focused on understanding and useful next steps, not an unexplained score or judgment. Any progress claim must be calculated from actual, sufficiently complete user data and show its period, basis, and relevant limitations. Omit it when the data cannot support it; never render sample percentages, progress, savings, or goals as the user's facts.
- Home's budget progress is based only on current-month expense records whose categories have a set monthly budget; clearly disclose that unbudgeted categories are excluded from the remaining-budget figure. The user-set monthly savings target remains in Plan and is separate from Home's budget calculation. Any future savings-progress estimate must be based on recorded income and expense entries, not described as an account balance or independently verified savings.
- Keep the experience gently alive with brief sunrise-style artwork and subtle transitions. Respect reduced-motion settings, avoid delaying or blocking tasks, and make any celebration for a verified user goal small, optional, and non-repeating.
- Avoid guilt-inducing language, streaks, pressure loops, aggressive warnings, and excessive notifications. Notifications remain disabled by default and optional.

## 2. Goals and success measures

### Goals

1. Capture spending with less manual effort.
2. Provide an accurate, understandable view of income, spending, and cash movement.
3. Offer useful suggestions that the user can inspect, dismiss, or apply.
4. Keep processing and retained financial data on the device.
5. Make corrections, deletion, and data recovery understandable.

### Proposed launch measures

These are initial targets, not verified claims. Establish baselines on representative, consented test data and agree on acceptance criteria before implementation.

| Measure | Initial target and measurement |
|---|---|
| Offline operation | All in-scope features work in airplane mode after installation and any explicitly disclosed initial setup; the app makes no network requests in normal use. |
| Import accuracy | At least 95% transaction-row recall and 99% amount accuracy on the agreed supported-statement test set. Report precision and results by format as well; do not generalize to unsupported documents. |
| Classification | At least 85% correct top-level categories on a labeled, representative test set; uncertain items must be reviewable. |
| User control | 100% of imports present a review before saving, and every transaction can be edited or deleted. |
| Security | Zero critical or high-severity issues outstanding at release; remediation and independent review cover the agreed threat model. |
| Usability | In moderated tests, at least 8 of 10 participants can import a supported statement, correct an item, and find monthly spending without assistance. |
| Performance | Agree target devices and sample sizes in Phase 0; measure import time, startup, storage, and battery rather than setting arbitrary universal limits. |

Do not collect analytics to measure these targets: use opt-in local testing, laboratory measurements, or manually supplied feedback outside the app.

## 3. Users and assumptions

- **Primary user:** An individual who wants to understand and improve personal spending.
- **Initial market assumption:** India, because UPI was mentioned. Support INR, Indian date formats, and common Indian payment descriptions; other currencies and locales should be designed for but not assumed to be in the first release.
- **Initial devices:** Android first, with supported OS versions and devices to be selected before development. A second platform has separate implementation and testing costs.
- **Connectivity:** The app does not connect to banks, UPI providers, financial institutions, advertising services, or AI services. The user manually chooses files and enters transactions.
- **User profile:** Registration creates one local profile per app installation using an email address and phone number. Neither is verified or usable for remote sign-in or recovery; access is protected by the device's supported authentication mechanisms.
- **Financial information:** Some statements contain balances, account identifiers, and personal details. Minimize what is retained; masking on screen alone is not data minimization.
- **Product decisions remain open:** In particular, supported Android versions, import formats, and whether a locally bundled language model is worthwhile need explicit approval.

## 4. Scope and priorities

### MVP

- Local app lock and encrypted local storage.
- Local user registration, profile updates, and account deletion.
- Manual income, expense, and transfer entry.
- Import transaction data from a small, explicitly named set of CSV statement formats; map columns and review transactions before saving.
- Transaction categories, user-defined tags, corrections, and simple local categorization rules.
- Duplicate warnings and transfer identification with user confirmation.
- Monthly dashboard, filters, budgets, and simple, explainable spending insights.
- Offline operation; no telemetry, online accounts, remote inference, or advertising.
- User-controlled deletion and an explicit, tested recovery/backup decision.

### Later, subject to validation

- On-device extraction from supported text PDFs, followed by scanned PDFs and receipt images using on-device OCR.
- Expanded bank, card, and UPI formats; recurring-payment detection and longer-term trends.
- A portable backup only if the strict no-export decision is explicitly revisited and approved.
- Optional on-device natural-language explanations or Q&A, only if a bundled model meets device, quality, and privacy requirements.
- Additional platforms, currencies, accessibility improvements beyond the baseline, and enhanced budgeting.

### Out of scope unless explicitly approved

Bank account aggregation, automatic bank syncing, payment initiation, cloud accounts or sync, cloud backup, social sharing, advertisements, data sales, financial-product referrals, investment execution, and individualized investment, tax, or legal advice.

## 5. Privacy boundary and security

### 5.1 Meaning of local-only

Financial data, profile details including email address and phone number, derived insights, prompts, model inputs and outputs, diagnostics, and identifiers must not be sent from the app to any remote service. The app must not contain analytics, remote crash reporting, ad SDKs, cloud OCR, cloud LLMs, remote feature flags, or remote logging. Prefer no network permission or entitlement; verify that dependencies do not introduce network access. If a platform requires a network capability for a justified reason, document it, obtain product approval, and independently verify that no app data is transmitted.

The app also must not silently export data to other apps, operating-system services, shared storage, or device backups. Disable or exclude app data from OS/cloud backups where platform controls permit, and verify actual platform behavior. A file chosen from a cloud-backed document provider may already reside remotely or be downloaded by that provider outside the app's control: explain this before import and offer local sources. The app cannot guarantee what the OS, keyboard, accessibility services, screenshots, device owner, or a compromised device does outside its sandbox.

**Trade-off:** Strict no-export and no-backup operation means data can be permanently lost if the device is lost, reset, damaged, or the app is uninstalled. If recovery is required, the privacy rule needs an explicit, separately approved exception for a user-initiated encrypted export to a chosen destination. No automatic external copy. Provide a clear warning that the chosen destination may sync elsewhere and that a lost backup password may make recovery impossible. Do not claim both absolute no-data-leaves-device and portable recovery.

App-store downloads, installation, OS updates, and any user-initiated external feedback occur outside the app's financial-data processing boundary; explain this distinction. Ship offline processing components with the app or through a separately approved, privacy-reviewed distribution method rather than silently downloading models at runtime.

### 5.2 Security requirements

- Threat-model lost or stolen devices, unauthorized local access, malicious documents, sensitive data leakage, and compromised devices. State residual risks; no app can guarantee complete security.
- Encrypt sensitive persistent data and temporary files using established, maintained platform or library implementations; do not invent cryptography. Protect encryption keys using Android Keystore or Apple Keychain/Secure Enclave as appropriate and platform-supported device protection.
- Offer app lock using the device's supported authentication mechanisms, including biometrics where available. Define timeout, background locking, failed-attempt behavior, device-credential fallback, and accessibility requirements for each platform. Never store biometric data in the app.
- Minimize retained originals and metadata. Default to extracting necessary fields without retaining the original document; if original retention is offered, make it explicit and encrypted. Remove temporary plaintext and app-owned caches when no longer needed, including on failure or cancellation.
- Keep imported files in private app storage when copying is needed. Treat PDFs, images, and CSVs as untrusted: validate type and size, bound resource consumption, and handle malformed or password-protected files without crashing. Request only permissions necessary for the chosen import mechanism.
- Avoid sensitive values in logs, notifications, crash reports, clipboard, recent-app previews, and screenshots where platform controls allow; document limitations. Financial notifications should hide amounts and merchant names by default.
- Provide clear delete-all and per-record deletion. Delete app-owned database records, retained originals, and associated caches. Explain that secure physical erasure cannot be guaranteed on flash storage or for copies outside app control.
- Keep dependencies current, review licenses and SDK behavior, pin and verify release artifacts as appropriate, and have a vulnerability-response process. Perform security review and platform-specific verification before release.

## 6. Functional requirements

### 6.1 Onboarding and settings

- Explain the local-only design, device-loss consequences, supported formats, and limits of advice before the user imports data.
- Let the user choose currency, preferred date format, budgeting period, and optional notification settings. Default appropriately for the selected locale.
- Provide an accessible way to configure app lock, manage categories, export or restore only if approved, and delete data.
- Guide the user through local registration with an email address and phone number before using the financial features. No online account or identity verification is involved.

### 6.1.1 Local user management

- **Register:** Collect an email address and phone number to create one profile in the current app installation. Validate that entries are reasonably well-formed locally, show actionable errors, and allow correction before saving. Explain why these details are requested and that they remain on the device.
- **Verification and identity:** Do not send confirmation emails or SMS messages, request OTPs, or claim to verify ownership or identity. Format validation does not establish that a contact detail belongs to the user or is reachable.
- **Access:** Use the app lock described in Section 5.2. The email and phone number are profile details, not login credentials or proof of ownership. There is no email/phone-based password reset, cross-device sign-in, or remote account recovery.
- **View and update:** Allow the authenticated user to view and edit either contact detail in settings. Validate changes locally and save them without affecting financial records. The app must not display an updated detail as verified.
- **Delete account:** Require an explicit, irreversible confirmation that describes the data to be deleted; do not require a separate device-authentication step after confirmation. Deleting the profile also deletes its app-owned financial accounts, transactions, imports, budgets, rules, insights, retained documents, and associated caches. Return to registration after completion; a new registration does not recover the old data. The optional app lock still gates access when enabled.
- **Deletion limits and failures:** Explain that separately exported copies, if backup is approved, and files outside the app's control are not deleted. Handle interrupted or failed deletion explicitly and allow the user to retry; do not report success until app-owned data removal completes. Physical erasure limitations in Section 5.2 still apply.
- **Scope:** The MVP supports one local profile per installation. Multiple profiles, shared-device isolation, and online identity services require a separate product and security decision.

### 6.2 Data entry and import

- **Document-to-expense flow:** A local bank-statement PDF can produce multiple separately reviewable transaction rows; a receipt, invoice, or bill suggests one expense using its detected total so item lines are not double-counted. Users review suggestions before saving and can edit saved entries later. Extraction is constrained and user-confirmed, not authoritative.
- **Manual entry:** Create and edit transactions with date, exact INR amount, direction/type, Cash/UPI account, category, optional merchant, notes, tags, and expense attributes. Select the transaction date with a calendar picker; default new entries to today's local date.
- **Audio input:** On Android 12 and later, use the platform's on-device speech recognizer only; do not fall back to a potentially network-backed recognizer. Present supported dictated descriptions, INR amounts (English number words or digits), and explicit/relative dates as editable suggestions; if the audio omits a date, retain the form's today default. Preserve normal word spacing and leave uncertain fields editable. If on-device recognition is unavailable, explain this and keep manual entry available. Voice notes are capped at 60 seconds and 8 MB, encrypted with an Android Keystore key after recording, attached to a transaction, and removable/playable by the user. The recording uses a temporary app-private cache file before encryption; startup/background cleanup does not establish forensic secure erasure.
- **Receipt upload:** The Android demo accepts JPG, JPEG, PNG, WebP images up to 10 MB and PDFs up to 50 MB/50 pages. Bundled Latin-script ML Kit OCR runs locally, and image processing is pixel-bounded. Show extracted text and suggested description, amount, and ISO date for user review; extraction is not authoritative. An encrypted local copy can be retained only by explicit opt-in and defaults to off. The OS picker may expose cloud-backed providers, which are outside the app's local-only guarantee.
- **CSV/PDF import:** Use the OS file picker; support a documented list of tested formats and a manual column-mapping flow for suitable CSVs. The Flutter demo maps date, description, and positive INR amount, with an optional type column; review defaults account to UPI, type to Expense, and priority to Unclassified. Every included row's INR amount is editable in review, validated, and applied before saving, so users can correct OCR or parsing mistakes. No provider-specific CSV format is selected; generic mapping is demo-only. Only Expense, Transfer, and Refund are accepted; Income/Salary rows are rejected rather than converted to budgets. Budgets are created or edited separately in the app. Imports remain reviewable and undoable, with each row's amount shown in review. Transfer rows require direction and may be linked after import only after matching date, exact amount, opposite directions, and different Cash/UPI accounts are confirmed. Refund rows remain separate, unlinked, and excluded from spending for MVP. Show source, interpreted account and currency, dates, number of rows, and parsing errors. Never silently discard rows.
- **PDF statement import:** The Flutter demo OCR-scans local PDFs on-device, up to 50 pages and 50 MB, and accepts up to 25,000 transaction rows. Supported layouts are one-line rows beginning with ISO `YYYY-MM-DD` or Indian `DD/MM/YYYY`-style dates, Google Pay statement blocks with English month-name dates, and ICICI-style table rows beginning with a serial number and dotted date. ICICI debit/credit direction is inferred from OCR-preserved withdrawal/deposit column positions; rows whose direction is unclear are skipped with a visible warning. Incoming credits in both bank and Google Pay statements are excluded with a visible warning; UPI Lite top-ups and recognized recurring-deposit movements are marked as transfers. Recognized outgoing rows with invalid dates, descriptions, or amounts reject the whole PDF. Review shows each amount and defaults account to UPI, type to Expense, and priority to Unclassified; users can change these values, and transfers still require an incoming/outgoing direction. PDF imports remain duplicate-checked, undoable, and locally sourced. These adapters do not promise support for arbitrary PDF layouts.
- **CSV import limits:** The Flutter demo accepts local CSV files up to 10 MB and 25,000 transaction rows, with exact INR paise parsing and review-before-add. The browser proof-of-concept retains a separate 100 KB/1,000-row cap.
- **Review:** Present a preview, potential duplicates, invalid rows, parser warnings, and low-confidence classifications. Users can correct type/category/priority/account assignment, exclude rows, or cancel without saving. Confirm the final import count and explain rows not imported.
- **Broader formats:** Other text-PDF/table extraction, scanned statement layouts, and bank-format adapters remain future work. For receipts, process images and PDFs locally, present suggested fields and uncertainty, and require confirmation. Do not promise universal statement support.
- **Receipt handling:** A receipt can contain merchant, date, total, tax, and item lines. Support only fields actually extracted; identify the total to avoid counting both line items and total as separate spending. A receipt can be linked to an existing transaction rather than creating a second expense.
- **Protected documents:** Prompt for a password locally when the chosen library supports the document. Do not retain it; otherwise explain that the user must provide an accessible supported file.
- Clearly distinguish initial account balance, income, expense, refund, transfer, and card payment. Do not treat card bill payments or internal transfers as new spending if the underlying purchase is already counted. Allow unresolved cases and manual correction.
- Detect possible duplicates using available fields such as amount, date, account, and description; let the user decide. Similar values are not proof of duplication. Preserve provenance so imports can be inspected and undone without deleting unrelated manually edited records.
- Never ask the user to upload online banking credentials, UPI PINs, card PINs, OTPs, or passwords other than a local document or backup password when needed.

### 6.3 Transaction model and classification

Keep these concepts separate:

1. **Transaction type:** Expense, income, transfer, refund, card payment, or adjustment.
2. **Spending category:** Groceries, housing, utilities, transport, dining, health, education, entertainment, and other customizable categories.
3. **Priority:** Need, want, or unclassified. “Necessity” is potentially synonymous with “need”; do not impose two conflicting meanings without user agreement.
4. **Frequency or context:** One-time, recurring, or unknown; optional user-defined tags.

A transaction can have a category, priority, and frequency at the same time. Allow users to create, rename, merge, or archive categories without losing history. Let users correct classifications in bulk and define transparent merchant/description rules. Rules run on device; show when a rule was applied and allow overrides. Uncertain classification stays visibly unclassified rather than being presented as fact.

Retain the original signed amount and currency, transaction date, source/import reference, and any normalized merchant separately from the original description where needed for verification. Store money in integer minor units or another exact decimal representation, never floating point. Do not combine different currencies into a total without a clearly specified, locally supplied exchange-rate policy.

### 6.4 Overview, budgets, and insights

- On Home, focus on current-month gross expenses and budget remaining calculated as category budgets minus spending in those budgeted categories; do not use income in this summary. Clearly state the period, expense exclusions, and that categories without budgets are excluded from the remaining amount. Other views may show income when useful.
- Show pending or uncertain entries separately where supported. For MVP, refunds remain unlinked and are excluded from spending and budget calculations; transfers are excluded from spending and income.
- Provide a **Your financial wellbeing** section that helps the user understand coverage, review progress, and choose a practical next step. Explain each measure in plain language; do not imply that a score is a diagnosis of financial health.
- Display positive progress only when it is reproducible from the user's actual data and settings. State the time period, numerator/denominator or goal basis, and meaningful gaps in coverage. If there is not enough reliable data, omit the claim or clearly explain what is missing. Do not show illustrative example values as personal progress.
- Let the user set, edit, or remove a monthly savings target in INR from Plan. Store the target exactly in paise and never infer a goal or savings capacity.
- If savings-goal progress is shown in a future Plan experience, calculate it only from valid, dated income and expense records; exclude transfers and refunds, require a recorded income entry, and disclose that incomplete entries may not match actual finances. Do not use this calculation for Home's budget remaining.
- Color-code budget status as within, approaching (at least 90% of budget), or over budget, while also showing explicit text and exact values. Do not rely on color alone; keep the presentation calm and nonjudgmental.
- Do not infer projected outcomes or savings capacity from incomplete data; make no guarantees.
- Use supportive, nonjudgmental wording for all outcomes, including negative balances or budget overruns. Preserve exact values and explain what they represent; color must not be the only indication of status.
- Provide searchable and filterable transaction history by period, category, account, merchant, type, priority, and review status.
- Allow users to set optional overall and category budgets and compare each category's current-month spending with its limit. The MVP excludes refunds from budget calculations and omits carryover; changing refund treatment requires a separate product decision.
- Generate local, rule-based suggestions such as unusually high discretionary spending or a category exceeding a user-set budget. Show the period, calculation, relevant data, and assumptions; distinguish observations from recommendations. Allow dismissal, adjustment, and opting out.
- Do not infer affordability, savings capacity, debt suitability, or risk tolerance from incomplete data. Never make guarantees or suggest that financial outcomes are assured.
- Show in-app warnings whenever a category exceeds its monthly budget. Optional local device notifications are disabled by default, requested only after opt-in, and use generic text without category names or amounts.

### 6.5 Optional future on-device AI

- A model is not required for the MVP. Start with deterministic categorization and explainable rules.
- Before adding AI, evaluate a small on-device model on representative devices for accuracy, hallucinations, size, performance, battery use, offline packaging, licensing, and privacy.
- Keep prompts, context, inference, embeddings, and outputs local. Limit input to necessary data and do not train on user data without explicit consent.
- Label generated text as potentially inaccurate, provide supporting transaction references where practical, allow correction, and prevent it from presenting unsupported facts or regulated personalized advice as authoritative.

### 6.6 Data control and lifecycle

- Users can edit or delete individual transactions, remove an import with a clear preview of consequences, and delete all app-owned data.
- Define how corrections, rules, and linked receipts are handled when an import is undone; request confirmation before irreversible actions.
- If portable encrypted backup is approved, require explicit creation and restoration, password handling, version compatibility, integrity checking, and a tested recovery process. Never silently upload backups; be clear that a destination outside the app is an exception to the strict boundary.

## 7. Data model: conceptual

| Entity | Core fields / purpose |
|---|---|
| User profile | Local identifier, email address, phone number, and local preferences. Contact details are unverified and stored under the same protections as financial data. |
| Financial account | Local identifier, user-supplied label, type, currency, optional masked reference. Never require online banking credentials. |
| Transaction | Local identifier, date, exact amount and currency, type, Cash/UPI account attribution, transfer direction and optional confirmed link group, original description, normalized merchant, category, priority, frequency, review status, optional note, source reference. Older records without an account remain Unassigned rather than being inferred. |
| Category / tag / rule | User-controlled organization and deterministic classification rules. |
| Import | Source type, local timestamp, parser version, row counts, review status, and references needed for audit and undo; avoid storing unnecessary original content. |
| Receipt link | Optional relationship to a transaction, extracted fields, and a retained original only if explicitly enabled. |
| Budget | Period, amount, scope/category, currency, and user settings. |
| Savings goal | User-set monthly paise target; displayed progress is a reproducible estimate from that month's recorded income and expense entries. |
| Insight | Type, period, inputs or reproducible calculation, status, and user dismissal. |

Represent account transfers and credit-card payments as linked records where both sides are available. Imports may be incomplete or overlap: keep unresolved matches visible rather than making irreversible assumptions.

## 8. Non-functional requirements

- **Offline and privacy:** Meet Section 5 with no network-dependent core feature. Verify through permission inspection, dependency review, and monitored testing.
- **Correctness:** Reconcile imported row counts and financial totals; explicitly handle date ambiguity, credits/debits, MVP refund exclusion, duplicates, partial periods, and rounding.
- **Reliability:** Changes and imports must be atomic or recoverable after interruption. Preserve confirmed data across app upgrades; test migrations and low-storage conditions.
- **Performance:** Agree device classes, dataset sizes, timing thresholds, storage and battery budgets before release. Large or unsupported files must fail with actionable messages instead of exhausting resources.
- **Accessibility:** Support platform accessibility features, screen readers, scalable text, sufficient contrast, and non-color-only cues; test key workflows.
- **Motion and emotional usability:** Respect the platform's reduced-motion preference, keep transitions short and non-blocking, and ensure decorative animation is not announced as data. Evaluate whether people feel calmer and more informed, not pressured or judged.
- **Transparency:** Clearly show what is supported, assumptions behind insights, data location, and sources of uncertainty.
- **Compatibility:** Define OS support, local encryption/key behavior, and testing matrix per platform; verify offline availability of every chosen library and model.
- **Maintainability:** Separate import adapters, normalization, classification, calculations, storage, and UI so formats can be updated and tested independently.
- **Legal and regulatory:** Obtain qualified legal advice for target markets, disclosures, retention obligations, consumer protection, and whether actual features constitute regulated financial advice. India's applicable privacy and financial-advice rules should be assessed, not assumed inapplicable because processing is local.

## 9. Representative user journeys

1. **First use:** Read the privacy and loss warning, register a local profile with email and phone, configure device authentication, set locale, and create a financial account label.
2. **Import:** Select a supported local CSV, map columns if needed, review errors and duplicates, correct categories, and confirm the import.
3. **Understand spending:** Open a monthly dashboard, filter to dining, inspect transactions, and correct a mistaken classification.
4. **Improve a habit:** Set a dining budget; review a local insight with supporting calculations and dismiss it or update the budget.
5. **Add a receipt later:** Extract receipt fields locally, review them, and link the receipt to an existing transaction to prevent double counting.
6. **Device change:** If portable backups are approved, explicitly export an encrypted backup and restore it on a supported device. Otherwise, onboarding and settings clearly warn that data cannot be transferred.
7. **Manage profile:** Update an email address or phone number locally, or reauthenticate and confirm account deletion after reviewing its permanent effects.

## 10. Phased delivery plan

Timelines below are planning ranges, not commitments. They assume a small dedicated team, one initial platform, timely decisions, and access to representative test data. Phases can overlap where dependencies allow; discovery may change scope or estimates.

| Phase | Status | Indicative duration | Deliverables and exit criteria |
|---|---|---:|---|
| [x] **0. Discovery and decisions** | Complete | 2–3 weeks | Initial product, privacy, Android, Flutter, browser-review, and local-profile decisions recorded. Final device and source-format decisions remain open. Exit: feasible scope and remaining decisions identified. |
| [x] **1. Prototype and feasibility** | Complete | 2–4 weeks | Browser and Flutter UI foundations, CSV proof of concept, exact money handling, automated checks, APK build, emulator launch, and manual navigation verification delivered. Exit: technical and privacy feasibility demonstrated. |
| [~] **2. MVP build** | Incomplete | 6–10 weeks | Demo foundations and recovery tests exist; complete provider-specific import support, transfer linking, remaining monthly calculations, device validation, and other MVP acceptance criteria. Refunds stay unlinked and excluded under the confirmed MVP policy. |
| [~] **3. Hardening and pilot** | In progress | 3–5 weeks | Threat-model review, security baseline, permission/network verification, migration and secure-state testing, accessibility and performance testing, recovery-policy validation, and opt-in fictional pilot on the API 35 emulator plus an agreed physical device. Exit: release criteria below met. |
| [ ] **4. Controlled launch and learning** | Not started | 2–4 weeks, then ongoing | Publish to selected platform, provide support and a security-update process, collect voluntary feedback outside the app, and monitor issues without app telemetry. Exit: stable support and evidence for next investment. |
| [ ] **5. Expansion** | Not started | Separately estimated | Broaden statement-PDF parsing beyond the tested one-line, Google Pay, and ICICI-style layouts, expand receipt linking, support more formats/platforms, and consider approved encrypted backup and/or local AI only after feasibility and privacy review. Each feature has its own acceptance and security gate. |

**Indicative MVP through pilot:** roughly 13–22 weeks if phases are sequential; launch and later expansion are additional. Re-estimate during discovery to account for local user management, staffing, platform constraints, security findings, and import complexity.

### Dependencies

- Phase 1 follows the product and privacy decisions in Phase 0; Phase 2 relies on the prototype proving selected formats and storage approach.
- The pilot and release depend on functional, security, privacy, and recovery-policy validation; PDF/OCR and AI do not block the CSV-based MVP.
- Backup implementation depends on an explicit exception to strict no-export. A second platform depends on separate feasibility and test coverage.

## 11. Release acceptance checklist

- [ ] Core workflows pass in airplane mode and monitored tests show no app-originated network requests; permissions and dependencies match the privacy boundary.
- [ ] Registration, profile updates, and authenticated account deletion work offline; invalid input, interrupted deletion, and re-registration are tested. Email and phone are never presented as verified or usable for recovery.
- [ ] Supported format list, sample datasets, row/amount accuracy, category accuracy, and known limitations are documented against the targets or explicitly accepted with a remediation plan.
- [ ] Tests cover imports, malformed and password-protected files, corrections, undo, duplicate review, UPI/transfer overlap, the MVP refund-exclusion policy, exact arithmetic, and interrupted imports.
- [ ] Calculations reconcile to reviewed source data, and unsupported or ambiguous rows remain visible for action.
- [ ] Encryption, key protection, app lock, OS backup exclusions, deletion, upgrade migration, and temporary-file handling are verified on the supported device matrix.
- [ ] Independent security review is complete and no critical or high-severity issues remain open; other risks are documented and accepted by the product owner.
- [ ] Accessibility, usability, performance, and low-storage tests meet agreed thresholds; privacy and device-loss notices are understandable.
- [ ] Advice boundaries, legal review, support process, dependency licenses, and incident-response ownership are documented.
- [ ] If backup is not approved, loss and uninstall consequences are disclosed. If approved, explicit export/restore and the privacy exception are tested and documented.

## 12. Risks and mitigations

| Risk | Mitigation |
|---|---|
| Poor OCR or inconsistent statement layouts | Start with named CSV formats, representative fixtures, editable previews, visible errors, and gradual format expansion. |
| Double-counted UPI, card payments, transfers, or receipt totals | Classify transaction types separately, flag possible matches, and require user confirmation for ambiguous links. |
| Incorrect or misleading advice | Use transparent rules and source data, surface missing information, allow corrections, and limit claims and regulated advice. |
| Lost device or corrupted data | Explain loss risk early; decide whether explicitly encrypted external backup is acceptable. Test any approved restore path. |
| Data leaks through SDKs, OS backups, or logs | Minimize dependencies and data, review permissions and SDK behavior, exclude backups where supported, and test actual behavior. |
| Device compromise or OS/provider behavior | State the boundary and residual risk; use platform protections without promising immunity. |
| On-device model too large, slow, or unreliable | Keep AI optional; benchmark early and retain rule-based functionality. |
| Regulatory or store requirements change | Obtain current professional review before launch and re-review material feature changes. |

## 13. Decisions needed before implementation

1. What Android device/OS matrix should be supported, and which physical phone will be used for the pilot? Minimum API 24 is retained provisionally.
2. Which additional languages and UPI statement formats should be supported for India/INR? The current narrow PDF adapters cover Google Pay and ICICI-style tables; generic mapped CSV remains demo-only.
3. Should future scope expand beyond the selected cash and UPI accounts to bank accounts, cards, shared accounts, loans, investments, or business expenses?
4. Are original receipts ever retained, or should only extracted data be kept? Is manual receipt linking enough initially?
5. What legal review and disclosures are required for the selected rule-based observations and target market? Individualized financial recommendations are outside MVP scope.
6. What budget, team size, delivery date, accessibility target, and quantitative performance thresholds should govern the plan?
7. What is the rationale for requiring both email and phone in a local-only profile, and should either become optional to reduce retained personal data? Are multiple local profiles needed later?
8. After the authorized feasibility evaluation, should user-initiated encrypted backup be approved as a distinct exception to strict local-only/no-export? No backup or export is approved or implemented now.
