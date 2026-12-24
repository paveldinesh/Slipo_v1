# Slipo — Known Fixes Log

Running log of bugs identified and resolved. Check here before re-diagnosing any issue.  
Format: `[YYYY-MM-DD] Screen/component — what was wrong → what was fixed`

---

## Open / Pending

*(none logged yet)*

---

## Resolved

- [2026-12-17] `app_colors.dart`, `colors.dart`, & `.agents/AGENTS.md` — pointed `accent` to `neonCyan` (`#00D2B8`), `onAccent` to `obsidianBlack` (`#121318`), removed `dotYellow`/lime, and updated palette header comment.
- [2026-12-17] `bottom_nav_bar.dart`, `theme.dart`, `stats_screen.dart`, `receipt_details_screen.dart`, `receipt_preview_screen.dart`, & `expense_overview_screen.dart` — applied brand cyan accent to nav pill, `+` button, dark-surface primary buttons, chips, focus rings, stats bars/banner, and active warranty states.
- [2026-12-17] `assets/icons/android/app_icon_cyan.png` — skipped launcher icon update because `app_icon_cyan.png` is not present yet.
- [2026-12-17] `test/brand_cyan_theme_test.dart` — added theme token, >=4.5:1 obsidian-on-cyan contrast, lime/dotYellow grep, and fixed-slot cyan nav bar tests.
- [2026-12-16] `receipt_repository.dart` & `receipt_preview_screen.dart` — local-first save with background Firestore sync, reactive Save button with spinner, and `0.00` default total.
- [2026-12-16] `receipt_preview_screen.dart` & `receipt_details_screen.dart` — added pill category chip, 2-column `"Choose category"` sheet, and `assets/svg/ticket_frame.svg` ticket background.
- [2026-12-16] `stats_screen.dart` & `app_router.dart` — added gamified `StatsScreen` (month switcher, level/XP, streak, badges, biggest category, 7-day bar chart).
- [2026-12-16] `assets/icons/google_g.svg`, `auth_repository.dart`, `login_screen.dart`, & `scan_camera_screen.dart` — added Google G icon, `DEVELOPER_ERROR` (code 10) message, and 88% width camera guide with 16px padding.
- [2026-12-16] `total_parser.dart` & `scan_image_service.dart` — added 2-pass OCR (bottom-40% 1200px grayscale/contrast crop) plus `tax` and `roundOff` extraction.
- [2026-12-16] `receipt_details_screen.dart`, `receipt_preview_screen.dart`, & `assets/svg/` — added `SLP-` short IDs, `ticket_divider.svg`/`ticket_notch.svg`, and capped image decoding (`300px`/`1200px`).
- [2026-12-16] `bottom_nav_bar.dart`, `expense_overview_screen.dart`, `dashboard_controller.dart`, & `dashboard_screen.dart` — fixed-slot icons-only nav bar, `ListView.builder` lazy lists, and separate `homeTotalsProvider`.
- [2026-12-16] `pubspec.yaml`, `auth_repository.dart`, `login_screen.dart`, & `total_parser_test.dart` — added `google_sign_in` (`Continue with Google`), `DEVELOPER_ERROR` note, and full test coverage.
- [2026-12-15] `profile_screen.dart` & `splash_screen.dart` — restored non-scan UI screens from `origin/main`.
- [2026-12-15] `total_parser.dart` — updated strong/weak/excluded total labels (`Grand Total`..`Total a Pagar`, `Round Off`/`Total Tax` excluded).
- [2026-12-15] `receipt_preview_screen.dart` & `receipt_details_screen.dart` — fixed reactive Save enablement, added `existingReceipt` edit support, and updated Details bottom bar to `Edit` / `Retake`.
- [2026-12-15] `dashboard_controller.dart`, `dashboard_screen.dart`, & `bottom_nav_bar.dart` — added `computeHomeTotals` (month/year excluding warranties) and icons-only `MainShell` nav bar.
- [2026-12-15] `scan_reading_screen.dart`, `scan_camera_screen.dart`, & `total_parser_test.dart` — added sweeping scan line (15s timeout), corner-mark guide + capture flash, and widget/unit tests.
- [2026-12-15] `pubspec.yaml`, `main.dart`, & `scan_service.dart` — removed server `scanReceipt` path, `cloud_functions`, and `firebase_app_check`; switched to free on-device ML Kit OCR.
- [2026-12-15] `lib/features/scan/parsing/total_parser.dart` — added pure Dart `TotalParser` for bounding-box row rebuilding, bottom-most printed TOTAL, STORE, DATE, and CATEGORY.
- [2026-12-15] `receipt_preview_screen.dart` & `scan_reading_screen.dart` — rebuilt ticket review screen (hero TOTAL, store, date, category, manual entry, warranty prompt, `"needs review"` status).
- [2026-12-15] `expense_overview_screen.dart` & `app_router.dart` — added monthly `ExpenseOverviewScreen` sorted by category spend from saved totals only.
- [2026-12-15] `test/total_parser_test.dart` — added unit and widget tests for `TotalParser`, `computeMonthlyOverview`, and `ReceiptPreviewScreen`.
- [2026-12-15] `android/app/google-services.json` — verified Firebase Android config exists with `com.slipo.app`.
- [2026-12-15] `android/app/build.gradle.kts` & `MainActivity.kt` — set `namespace` and `applicationId` to `com.slipo.app`, moved `MainActivity.kt` to `com/slipo/app/`, and removed `com/example/`.
- [2026-12-15] `android/settings.gradle.kts` & `android/app/build.gradle.kts` — added `com.google.gms.google-services` (`4.4.2`) plugin.
- [2026-12-15] `AndroidManifest.xml` & `android/app/build.gradle.kts` — set `android:label="Slipo"` and added release keystore TODO comment.
- [2026-12-15] `.github/workflows/build-apk.yml` — added `aapt dump badging` verification for `com.slipo.app`.
- [2026-12-15] `genKit/src/flows/scanReceipt.flow.ts` — added two-step row-count prompt (`items_printed_count` == `items.length`), `temperature: 0`, and strict JSON parse with fence stripping.
- [2026-12-15] `genKit/src/flows/scanReceipt.flow.ts` & `scan_models.dart` — separated fixed `system` prompt from bill image data and enforced schema whitelisting, typo mapping (`amout`/`marchant`/`catagory`), and length limits.
- [2026-12-15] `scan_result_screen.dart` & `scan_service.dart` — verified plain-text display escaping (no HTML/markdown/WebView) and added SHA-256 `ScanImageCache` to avoid duplicate Gemini calls.
- [2026-12-15] `test/scan_flow_test.dart` — added tests for row-count mismatch, typo keys, unknown-key dropping, prompt injection text, `<b>x</b>` plain-text rendering, parse-failure manual entry, and SHA-256 cache hit.
- [2026-12-15] `feature/scan-rebuild` (Commit 2) — rebuilt 5-step scan flow (`/scan`, `/scan/review`, `/scan/reading`, `/scan/result`), `scanReceipt` Gemini 2.5 Flash-Lite callable (100/day + App Check), offline pending drafts, warranty/multi-page support, and parser-free unit/widget tests.
- [2026-12-15] `feature/scan-rebuild` (Commit 1) — removed legacy OCR/parser/scan files, unused ML Kit packages, and scan debug/draft/cache code with `"Scan coming soon"` placeholder routes.
- [2026-12-11] `app_constants.dart`, `cloud_functions_service.dart`, & `receipt_controller.dart` — added `kGeminiOnly = true` to send every scan directly to Gemini with ML Kit offline/failure fallback, SHA-256 cache, and 100/day testing limit.
- [2026-12-11] `genKit/src/flows/verifiedReceipt.flow.ts`, `receipt.schema.ts`, & `genkit.config.ts` — aligned `googleai/gemini-2.5-flash-lite` (`maxOutputTokens: 800`, thinking off) and updated schema/prompt to extract printed fields with `null` for missing values.
- [2026-12-11] `receipt_preview_screen.dart` — added `"Tax (CGST+SGST)"` as its own full-width field under items without computing from items.
- [2026-12-11] `receipt_preview_screen.dart` & `line_item_model.dart` — replaced parse chips with a single `"Read by Gemini"` + duration status line, aligned fields, row-level item warnings, `"Total not in photo, scan the bottom of the bill"`, and fixed `"Save receipt"` button.
- [2026-12-11] `receipt_preview_screen.dart` — made the uncropped top thumbnail tappable to open a full-resolution `InteractiveViewer` bill viewer with close button.
- [2026-12-11] `scan_receipt_screen.dart` — removed overlapping preview controls, placed Gallery/Capture/Done in one equal-spaced bottom row, and moved status/blur/glare hints above the bottom row.
- [2026-12-11] `test/scan_and_parser_test.dart` — added tests for `kGeminiOnly`, null total prompt, tax field, `InteractiveViewer` thumbnail tap, and the 817.00 real bill.

- [2026-12-11] `scan_receipt_screen.dart` & `ocr_service.dart` — unified 1600px long-side grayscale contrast JPEG-85 preprocessing for ML Kit and Gemini, plus glare detection and specific retake hints.
- [2026-12-11] `cloud_functions_service.dart` & `receipt_controller.dart` — implemented ML Kit-first cascade that skips Gemini when total and items are verified, with SHA-256 cache and no computed totals.
- [2026-12-11] `genKit/src/flows/verifiedReceipt.flow.ts` & `cloud_functions_service.dart` — restricted Gemini output to 6 receipt fields with `maxOutputTokens: 600`, thinking disabled, 20s timeout, and 1600px/500KB image rejection.
- [2026-12-11] `genKit/src/functions/parseReceiptWithGemini.ts`, `main.dart`, & `pubspec.yaml` — added 30/day per-user Gemini limit, Firebase App Check enforcement, and `GEMINI_API_KEY` secret binding.
- [2026-12-11] `receipt_preview_screen.dart` & `line_item_model.dart` — added `"Read on device"`/`"Read by Gemini"` and `"Check"` labels per total/item, and allowed saving missing totals as `"needs review"`.
- [2026-12-11] `test/scan_and_parser_test.dart` — added unit tests for cascade gating, real 817.00 bill items, glare hint, and 31st-call daily limit message.
- [2026-12-11] `app_constants.dart`, `scan_receipt_screen.dart`, `receipt_preview_screen.dart`, `cloud_functions_service.dart` — removed temporary `kScanDebugOverlay` (`TODO-remove-before-merge`).

- [2026-12-10] `test/scan_and_parser_test.dart` — added unit test for `amount_in_words` mismatch flagging `total`.
- [2026-12-10] `cloud_functions_service.dart` & `receipt_preview_screen.dart` — set 20s Gemini timeout, `"Read by Gemini"` / `"Read on this device"` banner, and `amountInWordsToNumber` check.
- [2026-12-10] `genKit/src/` — aligned default model to `googleai/gemini-2.5-flash-lite` and extended `receipt.schema.ts` with `bill_type`, `tax_total`, `round_off`, `amount_in_words`, `warranty_months`, and `confidence`.

- [2026-12-10] `cloud_functions_service.dart` & `scan_and_parser_test.dart` — added `looksLikeWarrantyCard` (warranty signal + no bill signal) and `extractWarrantyMonths` with unit tests.
- [2026-12-10] `receipt_controller.dart` & `pubspec.yaml` — added `PendingDraftStore` for offline drafts and `kParserVersion` in SHA-256 `ReceiptImageCache` (skipping `null` totals).
- [2026-12-10] `settings_screen.dart` & `receipt_controller.dart` — added opt-in `"Use Gemini to double-check"` toggle (off by default).
- [2026-12-10] `scan_receipt_screen.dart` — enabled multi-page `DocumentScanner` (`pageLimit: 5`) with per-page merge.
- [2026-12-10] `cloud_functions_service.dart` — added OCR `O->0`/`S->5` digit repair, flagged missing-amount rows (`needsCheck`), and `decisionLog`.
- [2026-12-10] `cloud_functions_service.dart` — search rebuilt rows and next-line amounts for `Net Amount`/`Payable`/`Total`.

- [2026-12-10] `cloud_functions_service.dart`, `receipt_preview_screen.dart`, `scan_and_parser_test.dart` — never compute total from items; show `"Scan bottom of bill"` CTA when total is missing and `"Some items may be missing..."` on mismatch.

- [2026-12-10] `test/scan_and_parser_test.dart` — added unit tests for `validateVerifiedResult` (817.00 pass vs 278.50 fail) and `ReceiptImageCache` SHA-256 lookup.
- [2026-12-10] `receipt_preview_screen.dart` — show `"Offline: please check values"` when parsed locally without Gemini.
- [2026-12-10] `receipt_controller.dart` — added SHA-256 `ReceiptImageCache` so rescans of the same image return instantly.
- [2026-12-10] `cloud_functions_service.dart` — added deterministic `validateVerifiedResult` and 10s timeout on Cloud Function calls.
- [2026-12-10] `genKit/src/flows/verifiedReceipt.flow.ts` — added `verifiedReceiptFlow` using `googleai/gemini-2.5-flash-lite` with strict JSON schema.
- [2026-12-10] `scan_receipt_screen.dart` & `pubspec.yaml` — added `google_mlkit_document_scanner` as primary Android capture with 1600px JPEG resize and camera fallback.

- [2026-12-10] `receipt_preview_screen.dart` & `scan_and_parser_test.dart` — added `"Item removed"` SnackBar with `UNDO` action, 40dp delete button with 8dp spacing, and restore-order test.

- [2026-12-10] `test/scan_and_parser_test.dart` — added widget tests for `PageReviewScreen` (`Retake` vs `Use this page`).
- [2026-12-10] `page_review_screen.dart` & `scan_receipt_screen.dart` — added full-screen `PageReviewScreen` (`Use this page`, `Retake`, `Add another page`) for both gallery and camera captures.
- [2026-12-10] `scan_receipt_screen.dart` — re-initialize camera before `takePicture` if uninitialized and show `Retry` `SnackBar` without raw exception.
- [2026-12-10] `scan_receipt_screen.dart` — added `WidgetsBindingObserver` camera lifecycle handling and re-initialization after gallery pick.

- [2026-12-10] `cloud_functions_service.dart` — included `totalSource`, `dateSource`, `invoiceSource`, and `totalRejectedReason` in `debugRaw`.
- [2026-12-10] `cloud_functions_service.dart` & `receipt_preview_screen.dart` — added `totalsMismatch` check (`items + tax + roundOff` vs `total`) with inline warning.
- [2026-12-10] `cloud_functions_service.dart` & `receipt_preview_screen.dart` — parse Indian `DD/MM/YYYY` dates, reject future/`>10yr` old dates, and show `"Date looks wrong, please check"`.
- [2026-12-10] `cloud_functions_service.dart` — extract `BillNo`/`InvoiceNo` from OCR and override unverified AI `invoiceNumber`.
- [2026-12-10] `cloud_functions_service.dart` — sum `CGST`/`SGST`/`IGST`/`VAT`/`GST` lines into `tax` and extract `roundOff`.
- [2026-12-10] `cloud_functions_service.dart` — prioritize `Net Amount`/`Grand Total`/`Total` over AI total and reject unverified AI totals.

- [2026-12-10] `cloud_functions_service.dart` — included full raw `ocrText` in `debugRaw` (`TODO-remove-before-merge`).
- [2026-12-10] `receipt_preview_screen.dart` — show `"Parsed with Gemini AI"` only when `source == 'gemini'`, otherwise `"Parsed on this device"`.
- [2026-12-10] `scan_receipt_screen.dart` — merge `line_items` across multi-page captures and preserve non-zero `totalAmount`.
- [2026-12-10] `receipt_controller.dart`, `cloud_functions_service.dart`, `receipt.schema.ts` — send 1024px base64 JPEG with OCR text to Gemini and make `purchaseDate` nullable.
- [2026-12-10] `cloud_functions_service.dart` & `receipt_controller.dart` — added `rebuildRowsFromBoxes` fallback using ML Kit bounding boxes when OCR splits table cells.
- [2026-12-10] `cloud_functions_service.dart` & `scan_and_parser_test.dart` — tightened wrapped-name joining to immediate uppercase `<=3`-word lines.
- [2026-12-10] `cloud_functions_service.dart` & `scan_and_parser_test.dart` — allowed optional leading serial numbers in `_rowPattern` with 4-row unit test.
- [2026-12-09] `test/warranty_entry_test.dart` — added unit and widget tests for warranty-only entries, 12/36m expiry, OCR keyword detection, and empty-state CTA.
- [2026-12-09] `receipt_preview_screen.dart` — added Bill / Warranty card segmented switch and auto-suggest banner on warranty/guarantee OCR keywords.
- [2026-12-09] `add_warranty_screen.dart` & `app_router.dart` — added manual `AddWarrantyScreen` at `/warranty/add` with sticky Save button and `WARRANTY_CARD` marker.
- [2026-12-09] `warranty_screen.dart` — added `+ Add warranty` header CTA and `Add your first warranty` empty-state action button.

- [2026-12-09] `test/scan_and_parser_test.dart` — added unit tests for `parseLineItems` (4-row table, header skip, wrapped name) and `TOTAL 778.50` with `computed: false`.
- [2026-12-09] `receipt_preview_screen.dart` — clear date field and show `"Date not found, please check"` when `purchaseDate` is missing.
- [2026-12-09] `cloud_functions_service.dart` & `receipt_preview_screen.dart` — resolve total from OCR keywords or `line_items` sum with `computed` flag instead of `0.00`.
- [2026-12-09] `cloud_functions_service.dart` — added `parseLineItems` with wrapped-name joining and fallback when AI returns empty `line_items`.
- [2026-12-09] `cloud_functions_service.dart` & `receipt_preview_screen.dart` — added `debugRaw` parse output and collapsible viewer behind `kScanDebugOverlay`.

- [2026-12-09] `test/scan_and_parser_test.dart` — added unit tests for picker guard, null total parser, and `OcrService.isImageReadable` (dark, sharp, blurred).
- [2026-12-09] `ocr_service.dart` & `scan_receipt_screen.dart` — measure Laplacian variance at ~800px wide with named thresholds (`kMinLuminance`, `kMinLaplacianVariance`) and temporary `kScanDebugOverlay`.
- [2026-12-09] `ocr_service.dart` — offloaded `isImageReadable` decode/grayscale/blur check to background isolate via `compute()`.
- [2026-12-09] `.github/workflows/build-apk.yml` — added `flutter analyze --fatal-infos` and `flutter test` before APK build, plus `fix/**` branch trigger.

- [2026-12-09] `lib/` — updated app name references across `app_constants.dart`, `dashboard_screen.dart`, and `profile_screen.dart`.
- [2026-12-09] `receipt_preview_screen.dart` — removed duplicate `Add Item` button and moved `Save Receipt` to a sticky `SafeArea` bottom bar.
- [2026-12-09] `cloud_functions_service.dart` & `receipt_preview_screen.dart` — return `null` when total is unreadable (with inline helper text) and surface Cloud Function errors with a Retry banner.
- [2026-12-09] `ocr_service.dart` & `scan_receipt_screen.dart` — added blur/brightness check (`isImageReadable`) before OCR and a document-edge guide overlay.
- [2026-12-09] `scan_receipt_screen.dart` — replaced floating Review tray with thumbnail strip, `Done (n)` top-bar button, and full-screen pinch-zoom/delete/retake viewer.
- [2026-12-09] `scan_receipt_screen.dart` — added `_isPicking` guard and disabled Gallery/shutter buttons while picking/processing to prevent `already_active` crash.
- [2026-12-09] `bottom_nav_bar.dart` — seated `+` in bar with matching shadow, 24px icons, 48dp tap targets, calm active pill with label, and `SafeArea` bottom padding.

- [2026-07-23] `lib/` codebase — resolved 20 analyzer lints (deprecated `activeColor`/`withOpacity`, `sort_child_properties_last`, string interps, const constructors) → 0 issues remaining in `dart analyze`.
- [2026-07-23] `test/` — created initial unit tests in `test/local_receipt_parser_test.dart` for local receipt parsing logic and models.

---

## Rules for This File

- One line per fix; link the screen/widget if helpful.
- If the same bug reappears, add a note rather than a new entry.
- When a fix introduces a new **design rule**, also append it to `docs/design-principles.md`.
- Do not remove resolved entries — they serve as a record against regression.
- Full bill image (BoxFit.contain on dark neutral bg, 1200px display cap, pinch-to-zoom viewer)
- Item count ("N items" under store name on details page, hidden if unavailable, never 0 when total > 0)
- Invoice number ("Invoice") and Receipt ID ("Receipt ID: SLP-...") shown on details page
- QR code (qr_flutter 4.1.0, share_plus 10.1.4) encoding ID, total, store, date, category with Share PNG
- Details page ticket layout with merchant, status pill, large total, item count, invoice, Receipt ID, QR, 3-button bar
- Theme text hierarchy (display, title, subtitle, body, label, caption)
- Theme spacing scale (4, 8, 12, 16, 24, 32)
- Theme button styles (52px height, 44px icon target)
- Navigation bar: icons only, >=24px horizontal padding and 24px between icons, fixed-size pill
- Ticket frame SVG (assets/svg/ticket_frame.svg)
- Home screen: category & date-range filter with removable chips, remove receipt with confirmation and undo snackbar
- Stats & Overview: weekly bar chart (last 7 days) + category chart + gamification
- Camera & grayscale: 88% guide frame with 16px padding, grayscale + contrast boost, low-confidence "Check total" flag
- Review screen: 0.00 allowed as "needs review", local-first save + background Firestore sync
- Google sign-in: Continue with Google (assets/icons/google_g.svg), DEVELOPER_ERROR code 10 message + SHA-1 comment
- Removed document scanner UI from Add flow; one camera on Scan screen
- Replaced QR code with Code 128 barcode (barcode_widget 2.0.4) on Receipt details ticket
- Restored Delete button in Receipt details 3-button bottom bar (Edit, Retake, Delete)
- Stats screen: hero dark Total spent card with ascending bars matching reference layout
- Receipt details: Blur backdrop photo style, Date/Time side-by-side, Total Amount label
- Scan camera: auto-capture after 1s steady frame with Capturing... pill and widget test
