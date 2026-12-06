# AGENTS — Working agreement for AI assistants (OpenCode)

Read this file, plus `memory/project.md`, `docs/ArchitectureRules.md`, and
`docs/CodingStandards.md` at the start of every session.

## The loop (never skip)

1. Read project memory → architecture rules → the feature spec.
2. Create an implementation plan (this file) → get approval before implementing.
3. Implement one small task at a time.
4. Run analyzers and tests; fix failures.
5. Produce a completion report; update documentation; suggest the next task.

## Never do

- Invent architecture or rename unrelated files.
- Modify completed modules without a task.
- Leave TODOs in production code.
- Skip tests or documentation.
- Ignore warnings.
- Mix UI and business logic.
- Commit code without verification.
- Ship or commit client builds without strictly incrementing build-number/versionCode (so installed devices can update in-place without uninstalling).

## Definition of Done

See `docs/ArchitectureRules.md`. Nothing is done until spec, implementation, tests,
documentation, migration, permissions, audit, API, offline, and sync are complete.

## Implementation Plan — Advisory Stock in POS & Offline Checkout
- [x] Task 1: Update `OfflineSaleRecorder.record` to not block sales when stock is low/zero (advisory stock).
- [x] Task 2: Update `_ProductCard`, `_addToCart`, and `_quickQuantity` in `pos_page.dart` to make stock advisory (allow tap, show advisory badge instead of red error/disabled tap).
- [x] Task 3: Update `test/features/sales/offline_checkout_test.dart` to verify non-blocking advisory stock.
- [x] Task 4: Increment version code in `pubspec.yaml` (1.0.0+56).
- [x] Task 5: Run flutter analyze and flutter test; verify clean passes.
- [x] Task 6: Commit and push changes, then trigger `build-clients.yml` to produce the new APK for the user.

## Implementation Plan — Remove VAT & Tax Everywhere in the App
- [x] Task 1: Remove Tax/VAT summary row from `sale_detail_page.dart` and `receipt_printer_service.dart`.
- [x] Task 2: Replace "Tax No" / "Namba ya Kodi" labels with "TIN" in `receipt_renderer.dart` and update receipt tests.
- [x] Task 3: Remove "VAT Registered" / "Mwasilishaji VAT" switch and display from `customer_form_page.dart` & `customer_detail_page.dart`.
- [x] Task 4: Remove "Tax %" / "Kodi %" input from invoice creation (`create_invoice_page.dart`).
- [x] Task 5: Remove dedicated "Tax" / "Kodi" section in `settings_page.dart` and merge TIN into Organization Information.
- [x] Task 6: Clean up TRA / Tax marketing copy in `module_upgrade_sheet.dart`, documentation, and ARB localization files.
- [x] Task 7: Increment version code in `pubspec.yaml` (1.0.0+59).
- [x] Task 8: Commit, push changes, and trigger `build-clients.yml` (Run 40120044671) to generate the updated APK.

## Implementation Plan — True Local-First Offline Operating System
- [x] Task 1.1: Backend - Update `Customer.Create` and `CreateCustomerCommand` to accept optional `Guid? id = null` with idempotency replay.
- [x] Task 1.2: Backend - Update `Expense.Create` and `CreateExpenseCommand` to accept optional `Guid? id = null` with idempotency replay.
- [x] Task 1.3: Backend - Update `CashSession.Open` and `OpenCashSessionCommand` to accept optional `Guid? id = null` with idempotency replay.
- [x] Task 1.4: Backend - Update `Product.Create`, `Supplier.Create`, and `PurchaseOrder.Create` to accept optional `Guid? id = null` with idempotency replay.
- [x] Task 2.1: Frontend - Add dedicated Drift SQLite tables for `LocalCustomers`, `LocalExpenses`, and `LocalCashSessions` in `tables.dart`.
- [x] Task 3.1: Frontend - Refactor `CustomerRepository` & `CustomersController` to be local-first (read from SQLite, write to SQLite + queue, zero failure screens).
- [x] Task 3.2: Frontend - Refactor `ExpenseRepository` & `ExpensesController` to be local-first (read from SQLite, write to SQLite + queue, zero failure screens).
- [x] Task 3.3: Frontend - Refactor `MoneyAccountRepository` & `CashSessionController` to be local-first (read from SQLite, write to SQLite + queue, zero failure screens).
- [x] Task 3.4: Frontend - Refactor `ProductRepository`, `CatalogController`, and `ProductsController` to be local-first (offline catalog fallbacks, deterministic IDs, zero failure screens).
- [x] Task 3.5: Frontend - Refactor `SupplierRepository`, `PurchaseRepository`, `PurchasesController`, `InvoiceRepository`, `InvoicesController`, `ReportsController`, `SalesHistoryController`, and `SettingsController` to eliminate failure screens and operate offline-first.
- [x] Task 4.1: Frontend - Update `SyncEngine` to pass deterministic client IDs and handle idempotent delivery smoothly across sales, customers, expenses, products, suppliers, cash sessions, inventory, and purchases.
- [x] Task 5.1: Bump version code in `pubspec.yaml` (1.0.0+60).

## Implementation Plan — Grafana Loki Real-Time Backend Monitoring
- [x] Task 1: Create Loki deployment configuration (`deploy/monitoring/loki/loki-config.yaml`) and provision Loki datasource in Grafana (`deploy/monitoring/grafana/provisioning/datasources/loki.yaml`).
- [ ] Task 2: Launch `loki` container on port 3100 with `--restart always` and connect it with Grafana.
- [ ] Task 3: Create real-time backend errors & warnings Grafana dashboard (`deploy/monitoring/grafana/dashboards/backend-realtime-logs.json`).
- [ ] Task 4: Add Serilog Loki sink to `BusinessOS.API` with environment configuration and non-blocking fallback.
- [ ] Task 5: Verify end-to-end ingestion and live streaming in Grafana.
## Implementation Plan — Production APK Build v1.0.0+63
- [x] Task 1: Stash invoice WIP safely and bump version to `1.0.0+63` in `pubspec.yaml` and `app_update_service.dart`.
- [x] Task 2: Commit and push changes on branch `feature/mobile-pos-foundation`.
- [x] Task 3: Trigger GitHub Actions workflow `build-clients.yml` with `deploy_target: production` (Run 40874518788).
- [x] Task 4: Monitor remote workflow execution until production APK is published to `https://github.com/JosephSalvador/Business_Management_App/releases/tag/latest`.
## Implementation Plan — Password Policy UI & Submission Guardrails
- [x] Task 1: Add password policy ARB localization strings for length, uppercase, lowercase, numbers, and special characters (`app_en.arb`, `app_sw.arb`).
- [x] Task 2: Enhance `password_field.dart` with `PasswordRequirements`, client-side validator `validatePasswordPolicy`, live `PasswordRequirementsView` checklist, and `errorText` support.
- [x] Task 3: Update `register_page.dart` and `reset_password_page.dart` to bind `validatePasswordPolicy`, show `PasswordRequirementsView`, pass `errorText`, and prevent submission until all requirements are met.
- [x] Task 4: Update unit and widget tests (`password_strength_test.dart` and `auth_forms_widget_test.dart`) to verify local rejection of non-compliant passwords.
- [x] Task 5: Bump version code to `1.0.0+64` in `pubspec.yaml` and `app_update_service.dart`.
## Implementation Plan — Registration Timeout & Phantom Conflict Auto-Recovery
- [x] Task 1: Update `ApiClient._canFailover` to respect `skip_retry: true` and prevent blind retries of mutating requests (`POST`/`PUT`/`DELETE`) on `receiveTimeout` & 504.
- [x] Task 2: Enhance `auth_controller.dart` to attempt seamless auto-login on `ConflictException` during registration (if credentials match the freshly created user, proceed into the app; otherwise surface conflict).
- [x] Task 3: Configure primary `API_URL` to point directly to Azure Container App in `.github/workflows/build-clients.yml` to eliminate Cloudflare 503 drops.
- [x] Task 4: Fix `deploy/cloudflare-failover-worker.js` proxy forward logic (remove forbidden Host header override and ensure safe abort controller).
- [x] Task 5: Bump version code to `1.0.0+65` in `pubspec.yaml` and `app_update_service.dart`.
- [x] Task 6: Commit, push to `feature/mobile-pos-foundation`, and trigger GitHub Actions `build-clients.yml` to publish updated production APK (Run 41041507461).
## Implementation Plan — Multi-Step Registration & Instant Availability Verification (Microsoft-Style)
- [x] Task 1: Backend - Add `/api/v1/auth/check-availability` endpoint for fast pre-validation of email and phone.
- [x] Task 2: Frontend - Add `checkAvailability` in `AuthRepository` and wire pre-check into `AuthController`.
- [x] Task 3: Frontend - Transform `register_page.dart` into a smooth 2-step wizard (Step 1: Identity & Contact with live availability check; Step 2: Password, Policy Checklist & Terms).
- [x] Task 4: Frontend - Add step indicator progress UI, smooth step transition animations, and back-step navigation in `register_page.dart`.
- [x] Task 5: Frontend - Add localization strings in `app_en.arb` and `app_sw.arb` for step indicators, headers, and navigation buttons.
- [x] Task 6: Frontend & Backend Tests - Update unit and widget tests (`auth_controller_journey_test.dart`, `auth_forms_widget_test.dart`).
- [x] Task 7: Bump version code to `1.0.0+66` in `pubspec.yaml` and `app_update_service.dart`.
- [x] Task 8: Commit, push to `feature/mobile-pos-foundation`, and trigger GitHub Actions `build-clients.yml` to publish updated production APK (Run 41196720293).

## Implementation Plan — UI Polish, Recent Activity Business Overhaul & Cloud Deployment
- [x] Task 1: Backend - Exclude query handlers from audit logging in `AuditBehavior.cs` and filter non-business commands in `ListRecentActivityAsync`.
- [x] Task 2: Frontend - Redesign `_ActivityFeed` in `dashboard_page.dart`: map actions to clean human-readable business phrases, distinct semantic icons/colors, and locale-aware relative timestamps.
- [x] Task 3: Frontend - Add supplier refresh and quick "+ Ongeza Msambazaji" action in `purchase_form_page.dart`.
- [x] Task 4: Frontend - Fix light mode visibility across all expense screens (`expenses_page.dart`, `expense_form_page.dart`, `record_account_expense_page.dart`, `cash_session_page.dart`).
- [x] Task 5: Bump version code to `1.0.0+67` in `pubspec.yaml` and `app_update_service.dart`.
- [x] Task 6: Deploy updated backend to Azure Container Apps production (`deploy-azure.yml`) so `/check-availability` is active in production.
- [x] Task 7: Build and publish production APK v1.0.0+67 via GitHub Actions (`build-clients.yml`).

## Implementation Plan — Permanent Android Signing Keystore & In-Place Updates
- [x] Task 1: Generate permanent 2048-bit RSA release keystore (`android/app/upload-keystore.jks`) valid for 10,000 days (until 2054).
- [x] Task 2: Configure `android/key.properties` and update `android/app/build.gradle.kts` to load release signing config with `key.properties` and fallback to `upload-keystore.jks`.
- [x] Task 3: Store base64-encoded keystore and credentials securely in GitHub Secrets (`ANDROID_KEYSTORE_BASE64`, `STAGING_ANDROID_KEYSTORE_BASE64`, etc.).
- [x] Task 4: Update `.github/workflows/build-clients.yml` to automatically decode keystore and write `android/key.properties` before APK build.
- [x] Task 5: Bump version code to `1.0.0+68` in `pubspec.yaml` and `app_update_service.dart`.
- [x] Task 6: Commit, push to `feature/mobile-pos-foundation`, and trigger production build workflow on GitHub Actions.

## Implementation Plan — Registration Deadlock Fix, Auto-Login Guardrails & Azure Production Deployment
- [x] Task 1: Backend - Move `response.IsFailure` check before `SaveChangesAsync` in `TransactionBehavior.cs` to eliminate saving dirty entities or deadlocks on failed commands.
- [x] Task 2: Backend - Wrap `FailedLoginCount` and audit logging in non-fatal try-catch in `LoginCommand.cs` to prevent turning invalid credentials into 30s 500 timeouts.
- [x] Task 3: CI/CD - Fix `deploy-azure.yml` to use unique image tag `${{ env.image_name }}:${{ github.sha }}` ensuring Azure Container Apps deploys a new revision on every run.
- [x] Task 4: Frontend - Add 4-second timeout to auto-login in `auth_controller.dart` on `ConflictException`, rethrowing conflict immediately on failure.
- [x] Task 5: Frontend - In `register_page.dart`, reject existing email/phone immediately in Step 1, route to Step 0 on conflict, and provide direct one-tap "Ingia kwenye Akaunti" action.
- [x] Task 6: Bump version code to `1.0.0+69` in `pubspec.yaml` and `app_update_service.dart`.
- [x] Task 7: Commit, push to `feature/mobile-pos-foundation`, deploy backend to Azure production, and trigger client build on GitHub Actions.

## Implementation Plan — Enterprise-Grade High-Speed Invoicing & Delivery Note Management
- [x] Task 1: Database & Persistence Layer — EF Core models (`CustomerInvoice`, `CustomerInvoiceLine`, `DeliveryNote`, `DeliveryNoteItem`) with strict `TenantId`, composite indexes `(TenantId, CreatedAt)`, `(TenantId, Number)` unique, and global query filters `HasQueryFilter(e => FilterTenantId == null || e.TenantId == FilterTenantId)`.
- [x] Task 2: Sequence Concurrency Service — Thread-safe `IInvoiceNumberSequenceService` and `InvoiceNumberSequenceService` acquiring tenant advisory lock with `SELECT FOR UPDATE` to guarantee contiguous, gap-free, collision-free numbers.
- [x] Task 3: Transactional Outbox Integration — MediatR command handlers (`CreateCustomerInvoiceCommand`, `CreateDeliveryNoteCommand`) executing inside explicit database transaction, atomically persisting entities and domain events into `OutboxMessages`.
- [x] Task 4: Endpoints & Application CQRS — Minimal APIs for `/api/v1/invoices` and `/api/v1/delivery-notes` (`List`, `Get`, `Create`, `Dispatch`, `Deliver`, `Cancel`) with `.AsNoTracking()` projections and permission security.
- [x] Task 5: Database Migration & Snapshot — Migration `20261031180000_AddDeliveryNotesAndDocumentIndexes` and updated `BusinessDbContextModelSnapshot`.
- [x] Task 6: Comprehensive Tests — Unit and integration tests covering aggregate lifecycle, status transitions, sequential document numbering, outbox persistence, and strict multi-tenant query filter isolation.

## Implementation Plan — Template Marketplace and Fluid.Core Liquid Rendering Engine
- [x] Task 1: Domain & Persistence Layer — `DocumentTemplate` (system-level marketplace aggregate) and `TenantDocumentConfiguration` (tenant-scoped aggregate) with unique index on `(TenantId, DocumentType)`, global multi-tenant query filter on configurations, and no query filter on shared templates.
- [x] Task 2: High-Performance Fluid.Core Engine — `InvoiceTemplateRenderService` implementing `IDocumentTemplateRenderService` with `IMemoryCache` caching compiled AST structures under `tpl:{templateId}:{layoutHash}`, sub-50ms execution, and isolated `MemberAccessStrategy` whitelisting flat DTO properties.
- [x] Task 3: HTML Sanitization & Safety — `HtmlSanitizerService` shielding Liquid tokens (`{{ ... }}` and `{% ... %}`), removing `<script>`, `<iframe>`, `<object>`, inline event handlers, and malicious URIs prior to database storage.
- [x] Task 4: Validation Pipeline — `UpdateTenantDocumentConfigurationCommandValidator` enforcing valid hex color codes and sanitizing custom layout overrides.
- [x] Task 5: Seeding & Marketplace Catalog — Seeded 4 marketplace templates in `DatabaseSeeder.cs` (Modern Minimalist Invoice, Classic Corporate Invoice, Standard Logistics Delivery Note, Thermal POS Slip).
- [x] Task 6: Minimal API Endpoints — `DocumentTemplateEndpoints.cs` mapping `GET /document-templates`, `GET /tenant-document-configurations`, `PUT /tenant-document-configurations/{documentType}`, `GET /invoices/{id}/html`, `GET /delivery-notes/{id}/html`, and `POST /document-templates/preview`.
- [x] Task 7: Database Migration & Model Snapshot — Migration `20261031190000_AddDocumentTemplatesAndTenantConfigurations.cs` and synced `BusinessDbContextModelSnapshot.cs`.
- [x] Task 8: Comprehensive Unit Tests — `HtmlSanitizerServiceTests`, `TemplateRenderServiceTests` (validating sub-50ms render), and `TemplateValidatorsTests`.

## Implementation Plan — Template Marketplace & Live Print Preview Frontend
- [x] Task 1: Domain & Data Layer — `DocumentType`, `DocumentTemplateSummary`, `DocumentTemplateDetail`, `TenantDocumentConfiguration`, `DocumentTemplateRepository`, and `documentTemplateRepositoryProvider`.
- [x] Task 2: State Management & Debouncing — `DocumentTemplateController` handling template switching, hex color presets/inputs, 300ms preview debounce, and PUT configuration updates.
- [x] Task 3: Isolated Preview & Cashier Print Frame — `preview_frame` architecture with `DocumentPreviewFrameWeb` injecting HTML into an isolated `<iframe>` with `@media print` visibility rules, and `DocumentPreviewFrameStub` for cross-platform fallback.
- [x] Task 4: Template Marketplace Canvas & Pickers — `TemplateMarketplaceGrid` with visual layout cards, 80mm POS slip badges, and `ColorHexPicker` with swatches and live hex chips.
- [x] Task 5: Document Settings Workspace — `DocumentTemplatesPage` with desktop/tablet split-screen layout, mobile segmented view, 80mm thermal container constraints, and `PrintDocumentButton`.
- [x] Task 6: Navigation Integration — Added `/settings/document-templates` route in `router.dart`, shortcuts in `settings_page.dart` and `invoices_page.dart`, and HTML template print button in `invoice_detail_page.dart`.

## Implementation Plan — Globally Standardized Adaptive Responsive Template & Preview Workspace
- [x] Task 1: Breakpoint Responsiveness Architecture — Built `ResponsiveLayoutBuilder` with enterprise breakpoints (<768px phone, 768-1023px tablet, >=1024px desktop) and clean category resolvers.
- [x] Task 2: Global POS Enterprise Configuration Widgets — Built `DocumentSelectorToggle` (invoicing & logistics iconography), `PrintProfileSelector` (A4 standard vs 80mm continuous roll), `CommercialPalettePicker` (high-contrast accessible commercial palettes), and `CustomOverrideField` (expansible multiline monospace code editor with server sanitization badge).
- [x] Task 3: Uniform Action Floating Command Bar — Built `UniformCommandBar` sticky transactional footer ribbon featuring 'Print Now' direct hardware spooling, 'Save Configuration' persistence, active profile chip, and international typography.
- [x] Task 4: Responsive Workspace Integration — Upgraded `DocumentTemplatesPage` and `InvoicePreviewScreen` with phone single pane top TabBar, tablet stacked grid with persistent collapsible parameters sheet, and desktop 35%/65% split dual-pane canvas.
- [x] Task 5: Unit Tests & Verification — Extended `document_template_test.dart` to verify breakpoint resolution (<768px, 768-1023px, >=1024px), print profile mappings, and palette contrast configurations.

## Implementation Plan — Offline-First Data Persistence, On-Device PDF Compiler & Automatic Background Sync Queue
- [x] Task 1: Domain & Data Interception Layer — `DeliveryNote` domain models, `InvoiceRepository` & `DeliveryNoteRepository` local-first SQLite persistence with `isSynced` flag, deterministic client UUIDs, and sub-5ms local lookups via `OfflineCacheDao`.
- [x] Task 2: On-Device Native PDF Layout Compiler — `LocalPdfDocumentGenerator` leveraging `pdf` and `pw` native primitives for offline A4 Corporate Standard and 80mm Continuous Thermal Roll with zero WebViews.
- [x] Task 3: Automatic Background Connectivity Synchronizer — `SyncQueueProcessor` listening to `ConnectivityMonitor` network stream to autonomously drain pending invoices and delivery notes, plus integrated handlers in `SyncEngine._deliver` for unified FIFO outbox delivery.
- [x] Task 4: Real-Time UI Sync Status Indicators — Added cloud sync badges (gray clock for pending sync, emerald check for synced) across `UniformCommandBar`, `InvoicesPage` tile, and `InvoiceDetailPage` header banner.
- [x] Task 5: Fallback Preview Integration — Updated `InvoicePreviewScreen` to automatically compile and render local PDF bytes when offline or if server endpoint fails.
- [x] Task 6: Unit Tests & Verification — Created `offline_invoicing_test.dart` verifying domain model serialization, sync status tracking, and on-device PDF compilation.
- [x] Task 7: Version Code Bump — Incremented version code to `1.0.0+70` in `pubspec.yaml` and `app_update_service.dart`.

## Implementation Plan — CI Analyzer Resolution & Release APK Build v1.0.0+71
- [x] Task 1: Resolve Riverpod 3 Notifier migration in `DocumentTemplateController` and `documentTemplateControllerProvider`.
- [x] Task 2: Fix `AppColors.resolveBorder` and `neutralContainer` definitions.
- [x] Task 3: Fix `InvoiceDraftLine.productId`, `InvoiceLine.taxRate` / `productId`, and `CustomerInvoice` optional parameters and backward-compatible getters.
- [x] Task 4: Fix null checks across `customer_invoice_pdf_service.dart`, `local_pdf_document_generator.dart`, `invoice_a4_preview_card.dart`, `invoices_page.dart`, and `invoice_preview_screen.dart` (using `PdfView` & `PdfController`).
- [x] Task 5: Bump version code to `1.0.0+71` in `pubspec.yaml` and `app_update_service.dart`.
- [x] Task 6: Commit and push fixes on branch `feature/invoice-delivery`.
- [x] Task 7: Trigger remote GitHub Actions workflow `build-clients.yml` (Run 41404980922).

## Implementation Plan — Clean CI Zero Analyzer Warnings & Production APK Release v1.0.0+72
- [x] Task 1: Expose `apiClient` getter in `SaleRepository` to fix `SyncEngine` outbox delivery compilation.
- [x] Task 2: Add `getOrganization()` alias to `OrganizationRepository` and add `resolveSurfaceSecondary` helper to `AppColors`.
- [x] Task 3: Remove undefined `_pdfDocument` references in `invoice_preview_screen.dart` (managed by `PdfController`).
- [x] Task 4: Clean up unused imports and unused variables across `document_templates_page.dart`, `invoice_detail_page.dart`, `invoices_page.dart`, `customer_invoice_pdf_service.dart`, and `local_pdf_document_generator.dart`.
- [x] Task 5: Replace deprecated `activeColor` with `activeThumbColor` in `document_templates_page.dart`.
- [x] Task 6: Bump version code to `1.0.0+72` in `pubspec.yaml` and `app_update_service.dart`.
- [x] Task 7: Commit and push changes to branch `feature/invoice-delivery`.
- [x] Task 8: Trigger GitHub Actions `build-clients.yml` with `deploy_target: production` and monitor until the release APK is published (Run 41408849718).

## Implementation Plan — Registration Alert Dismissibility & Production APK Release v1.0.0+73
- [x] Task 1: Add `dismiss` localization strings to ARB and generated localizations (`app_en.arb`, `app_sw.arb`, `app_localizations.dart`, etc.).
- [x] Task 2: Build `_DismissibleAlertCard` widget with error styling, warning icon, optional login action link, and explicit close button ('X' icon and tooltip).
- [x] Task 3: Enhance `register_page.dart` with `_dismissError`, `_showErrorCard` (`showCloseIcon: true`, floating card behavior), and in-field `onChanged` error clearing.
- [x] Task 4: Add widget test in `auth_forms_widget_test.dart` verifying `_DismissibleAlertCard` dismissal.
- [x] Task 5: Bump client version to `1.0.0+73` in `pubspec.yaml` and `app_update_service.dart`.
- [x] Task 6: Commit and push changes to branch `feature/invoice-delivery`.
- [x] Task 7: Trigger GitHub Actions `build-clients.yml` with `deploy_target: production` (Run 41413569037).
- [x] Task 8: Monitor remote workflow execution until release APK is published to `releases/tag/latest`.

## Implementation Plan — Variable / Open Pricing & Frictionless Units for Products & Services
- [x] Task 1: Add localization strings for optional price and open price badge / dialog (`lib/l10n/app_en.arb`, `lib/l10n/app_sw.arb`, and generated l10n).
- [x] Task 2: Update `ProductFormPage` (`product_form_page.dart`): auto-default unit of measure and make selling price optional with informative helper text.
- [x] Task 3: Update `CartController` (`cart_controller.dart`) to support optional `unitPriceOverride` in `add()`.
- [x] Task 4: Update `pos_page.dart`: display `Weka Bei` badge for open-price items and trigger `_promptOpenPrice` dialog when tapped.
- [x] Task 5: Bump client version to `1.0.0+74` in `pubspec.yaml` and `app_update_service.dart`.
- [ ] Task 6: Commit and push changes to branch `feature/invoice-delivery`.
- [ ] Task 7: Trigger remote GitHub Actions workflow `build-clients.yml` with `deploy_target: production` and monitor until release APK is published.

## Implementation Plan — Offline Pricing & Seamless Sync Recovery (Build 76)
- [x] Task 1: Drift SQLite Catalog Immediate Persistence — `ProductRepository.create()` immediately caches `retailPrice` to `cached_products` upon creation (online and offline).
- [x] Task 2: Open Price POS Prompt & Local Sync — `_promptOpenPrice` persists entered price to `localSalesServiceProvider.catalog.updateRetailPrice` and refreshes POS catalog.
- [x] Task 3: Client Sale Payload Unit Price Guarantee — `buildSalePayload` in `local_sales_dao.dart` and `buildCreateSaleBody` in `sale.dart` always include `unitPrice` for every line.
- [x] Task 4: Backend Resilient Price Fallback — `CreateSaleCommandHandler.ResolvePriceAsync` falls back to `input.UnitPrice` or `product.CostPrice` when candidate price resolution returns empty, preventing validation failure.
- [x] Task 5: Zero-Resource Local Policy — Avoid local heavy builds (`dotnet build` / `flutter build`) on user PC; leverage GitHub Actions cloud runners for testing and compilation.
- [x] Task 6: Invoicing TemplateQueries Fix — Replaced `IOrganizationRepository` with `ITenantRepository` in `TemplateQueries.cs` and added `TenantOrganizationDto.From(Tenant)`.
- [ ] Task 7: Commit, push to `feature/invoice-delivery`, and trigger remote CI/CD workflows (`deploy-azure.yml` and `build-clients.yml`).

## Implementation Plan — SME Tier Architecture, Onboarding Awareness & Functionality Discovery
- [x] Task 1: Add _SubscriptionStatusPill to DashboardPage greeting header with ambient status, days left, and one-tap upgrade/renewal sheet.
- [x] Task 2: Redesign PickPackagePage into 3 friendly SME Persona Cards (Ankara & Huduma, Duka & POS, Mfumo Kamili) auto-configuring tier without jargon.
- [x] Task 3: Adapt BusinessSetupPage to route Invoice personas directly to invoice wizard and Retail personas to POS/Products.
- [x] Task 4: Make bottom navigation in HomePage adaptive (replace locked POS tab with Invoices for invoice-only users).
- [x] Task 5: Upgrade _LockedModulePlaceholder into an engaging value discovery card with 1-tap activation.
- [x] Task 6: Add Workspace Mode selector in SettingsPage so existing merchants can switch between Retail, Invoicing, or All-in-One.
- [x] Task 7: Verify zero disruption for existing users, bump version to 1.0.0+77, commit, push, and trigger GitHub Actions build (Run 41431357134 — APK published to releases/tag/latest).

## Implementation Plan — Dark & Light Mode Color Awareness in Invoice Screens
- [x] Task 1: Create Invoice Wizard (`create_invoice_page.dart`) — Make Stepper, balance banner, sender chip, and line index badges adaptively theme-aware in light and dark mode.
- [x] Task 2: Invoice Detail Page (`invoice_detail_page.dart`) — Fix A4 PDF top banner contrast, OutlinedButton text color, and sync status container in both modes.
- [x] Task 3: Invoices List Page (`invoices_page.dart`) — Transform `_InvoicesSummaryBar` and document title chip from hardcoded navy into theme-adaptive cards with proper text contrast.
- [x] Task 4: Uniform Command Bar (`uniform_command_bar.dart`) — Fix floating bar background, print button text, and profile chip to resolve contrast in dark mode.
- [x] Task 5: Document Templates & Preview Screens (`document_templates_page.dart`, `invoice_preview_screen.dart`) — Replace static surface and onSurface tokens with dynamic resolvers.
- [x] Task 6: Invoice Configuration Widgets (`commercial_palette_picker.dart`, `color_hex_picker.dart`, `custom_override_field.dart`, `document_selector_toggle.dart`, `print_profile_selector.dart`, `template_marketplace_grid.dart`) — Replace hardcoded slate and surface colors with theme-aware tokens.
- [x] Task 7: Bump version to 1.0.0+78, commit, push to `feature/invoice-delivery`, and trigger remote GitHub Actions build.

## Implementation Plan — Light Mode Invoice Visibility & Contrast Overhaul (Build 79)
- [x] Task 1: Global Light Theme Contrast (`app_theme.dart`) — Fix `chipTheme.labelStyle` missing foreground color, give `inputDecorationTheme.fillColor` subtle surface container contrast (`#F1F4F8`) so inputs inside white cards are clearly visible, and add card elevation/border contrast.
- [x] Task 2: Search Bar Visibility (`app_search_bar.dart`) — Add explicit `onSurface` text style, `surface` fill color, and visible `OutlineInputBorder` in Light Mode.
- [x] Task 3: Create Invoice Form (`create_invoice_page.dart`) — Wrap body in `WaveBackground`, set explicit card elevation/border, `ChoiceChip` selected/unselected text & border styles, `DropdownButtonFormField` `dropdownColor` & `style`, and explicit `AppColors.resolveTextPrimary(context)` across all `TextField`s, `_LineCard`, `_CatalogPickerSheet`, `_SenderInfoCard`, and `_ReviewCard`.
- [x] Task 4: Invoices List & Detail Screens (`invoices_page.dart`, `invoice_detail_page.dart`, `uniform_command_bar.dart`, `invoice_branding_sheet.dart`) — Fix `FilterChip` text visibility, `_InvoiceTile` card/title/amount/status contrast, and replace invisible `AppColors.outline` (`#D1D5DB`) pending-sync badges with `AppColors.resolveTextSecondary(context)`.
- [x] Task 5: Phone PDF Preview Tab Default (`invoice_preview_screen.dart`) — Default `_phoneTabController` to `initialIndex: 1` (PDF Canvas) so opening invoice preview on a phone immediately shows the rendered invoice PDF.
- [x] Task 6: Bump version to `1.0.0+79`, commit, push to `feature/invoice-delivery`, and trigger remote GitHub Actions `build-clients.yml`.

## Implementation Plan — Invoice Receiver Details Persistence, Walk-In Removal & Executive Preview Overhaul (Build 80)
- [x] Task 1: Remove "Walk-in customer" (`Mteja wa kawaida`) from `create_invoice_page.dart` and `TemplateQueries.cs`, make all Receiver ("Bill To") fields directly visible in Step 1, and require Receiver Name before continuing.
- [x] Task 2: Add `_mergePreservingLocalDetails` in `invoice_repository.dart` so local non-empty receiver and branding fields (`customerName`, `customerAttention`, `customerPhone`, `customerEmail`, `customerAddress`, `customerTin`, `referenceNumber`, `paymentTerms`, `paymentInstructions`, `notes`, `authorizedSignatoryName`, `authorizedSignatoryTitle`) are never overwritten by partial server responses.
- [x] Task 3: Render full live `InvoiceA4PreviewCard` in Step 4 (`_ReviewCard`) of `create_invoice_page.dart` with quick-edit buttons before saving.
- [x] Task 4: Fix squished top action banner on phone screens in `invoice_detail_page.dart` and enhance structured Receiver ("Bill To") display in `invoice_a4_preview_card.dart`.
- [x] Task 5: Upgrade `local_pdf_document_generator.dart` and `invoice_preview_screen.dart` to compile executive corporate A4 and 80mm thermal PDFs locally with logo, full receiver details, bank/mobile-money fallback, and signatory/stamp box inside a true A4 aspect-ratio frame.
- [x] Task 6: Bump version to `1.0.0+80` in `pubspec.yaml` and `app_update_service.dart`, commit, push, and trigger remote CI/CD (`deploy-azure.yml` and `build-clients.yml`).

## Implementation Plan — Custom Client Invoice Templates, Multi-Layout Engine & Brand Assets (Build 81)
- [x] Task 1: Extend `Organization` & `OrganizationRepository` with `website`, `signatureBase64`, `letterheadHeaderBase64`, `hideHeaderForPrePrinted`, and `prePrintedTopMarginMm`.
- [x] Task 2: Add `InvoiceLayoutStyle` enum (`modernRibbon`, `executiveCorporate`, `classicGrid`, `customLetterhead`), built-in offline templates, and local persistence in `DocumentTemplateRepository` & `DocumentTemplateController`.
- [x] Task 3: Upgrade `InvoiceA4PreviewCard` and `LocalPdfDocumentGenerator.generateInvoiceA4` (and `CustomerInvoicePdfService`) to render all 4 layout styles, including the exact `Modern Ribbon` sample match (4-cell highlight bar, borderless table, `"Issued by, signature:"` image, and bottom `Phone | Website | Email` bar), `Classic Wholesale Grid`, and `Custom Letterhead / Pre-Printed Paper`.
- [x] Task 4: Upgrade `InvoiceBrandingSheet`, `DocumentTemplatesPage` (60fps live `InvoiceA4PreviewCard`), and `InvoicePreviewScreen` with layout style selectors and upload controls for Logo, Digital Signature/Stamp, Letterhead Banner, Pre-Printed Paper margin, and Website.
## Implementation Plan — Multi-Payment Accounts & Split Payments Engine (Build 82)
- [x] Task 1: Backend Domain & Persistence — Update `Tenant.cs` (`PaymentAccountsJson`), `CustomerInvoice.cs` (`PaymentsJson`, multi-payment list, `RecordPayment`), `BusinessDbContext.cs`, migration `20261103130000_AddMultiplePaymentMethodsAndInvoicePayments.cs`, and snapshot.
- [x] Task 2: Backend Application CQRS & DTOs — Add `PaymentAccountDto`, `CustomerInvoicePaymentDto`, and `CustomerInvoicePaymentRequest`. Update `CreateCustomerInvoiceCommand`, `RecordInvoicePaymentCommand`, and `UpdateOrganizationCommand`.
- [x] Task 3: Frontend Organization & Settings — Add `PaymentAccountType`, `PaymentAccount`, and `paymentAccounts` list to `Organization` in `organization_repository.dart`. Update `InvoiceBrandingSheet` (`invoice_branding_sheet.dart`) with multi-account editor (Bank, Lipa Namba, Mobile Money).
- [x] Task 4: Frontend Invoice Domain & Repository — Update `CustomerInvoice` in `invoice.dart` to parse/serialize `payments` list. Update `InvoiceRepository` (`invoice_repository.dart`) to store and retrieve multiple payments locally and preserve them in `_mergePreservingLocalDetails`.
- [x] Task 5: Frontend Step 3 Multi-Payment Wizard & Record Payment — In `create_invoice_page.dart` (Step 3), support split deposits with multiple payment entries and selectable payment accounts. In `invoice_detail_page.dart`, update payment recording dialog to append to payment history.
- [x] Task 6: Frontend Preview & PDF Generator — In `invoice_a4_preview_card.dart` and `local_pdf_document_generator.dart`, render multiple payment accounts in payment instructions and render the Payment History table when payments exist.
- [x] Task 7: Unit Tests & Verification — Add unit tests in `test/features/invoices/offline_invoicing_test.dart` for multiple payment accounts parsing, formatting, and split payment recording.
- [x] Task 8: Bump version code to `1.0.0+82` in `pubspec.yaml` and `app_update_service.dart`.
- [x] Task 9: Commit, push to `feature/invoice-delivery`, and trigger remote CI/CD workflows (`deploy-azure.yml` Run 41634091050 and `build-clients.yml` Run 41630721623).

## Implementation Plan — Production Azure Database Schema Self-Healing & Missing Columns Fix
- [x] Task 1: Diagnose Azure PostgreSQL 500 error on `GET /api/v1/workspaces/mine` (`42703: column t.AuthorizedSignatoryName does not exist`).
- [x] Task 2: Update `backend/src/API/Program.cs` with idempotent DDL (`ALTER TABLE ... ADD COLUMN IF NOT EXISTS`) guaranteeing all columns on `Tenants`, `CustomerInvoices`, `CustomerInvoiceLines`, tables `DocumentTemplates`, `TenantDocumentConfigurations`, `DeliveryNotes`, `DeliveryNoteItems`, and indexes exist on startup.
- [x] Task 3: Register migration history entries (`20261029100000_AddCompleteInvoiceAndBrandingElements`, `20261031180000_AddDeliveryNotesAndDocumentIndexes`, `20261031190000_AddDocumentTemplatesAndTenantConfigurations`, `20261103130000_AddMultiplePaymentMethodsAndInvoicePayments`) with `ON CONFLICT DO NOTHING`.
- [x] Task 4: Deploy update to Azure Container Apps production via `deploy-azure.yml` (Run 41636111394).
- [x] Task 5: Verify container health (`/health` HTTP 200) and live database queries (`/api/v1/auth/check-availability` HTTP 200).

## Implementation Plan — Public Invoice QR Verification Page, Direct PDF & API Endpoints (Build 83)
- [x] Task 1: Backend Domain & Persistence — Add `VerificationToken` to `CustomerInvoice.cs`, map unique index in `BusinessDbContext.cs`, and add idempotent startup DDL in `Program.cs`.
- [x] Task 2: Backend Application CQRS & Public DTOs — Add `GetByVerificationTokenAsync` to `ICustomerInvoiceRepository`, add `PublicInvoiceVerificationDto`, and implement `GetPublicInvoiceVerificationQueryHandler`.
- [x] Task 3: High-Speed Verification HTML Renderer — Create `InvoiceVerificationHtmlRenderer.cs` rendering an ultra-lightweight (<18KB), responsive verification page in <5ms with official seal, live payment status, issuer TIN/profile, line items, payment instructions, print stylesheet, and direct PDF download.
- [x] Task 4: Public Verification Endpoints — Create `PublicInvoiceVerificationEndpoints.cs` mapping `GET /v/{token}` (HTML), `GET /v/{token}/pdf` (PDF binary download), and `GET /api/v1/public/invoices/{token}` (JSON) with anonymous rate-limited access.
- [x] Task 5: Frontend Invoice QR Encoding — Update `invoice_a4_preview_card.dart` and `local_pdf_document_generator.dart` (both A4 and 80mm thermal roll) to encode the public verification URL instead of raw text, with caption `"Skani kuhakiki / Scan to verify"`.
- [x] Task 6: Offline Resilience & Serialization — Add deterministic slug generation (`id.replaceAll('-', '').substring(0, 16)`) in `invoice.dart` and `invoice_repository.dart` for offline-created invoices.
- [x] Task 7: Version Bump — Bump client version to `1.0.0+83` in `pubspec.yaml` and `app_update_service.dart`.
- [x] Task 8: Production Deployment & Release — Deploy backend to Azure Container Apps production (`deploy-azure.yml` Run 41803657182) and build/publish multi-platform release bundles to GitHub Releases (`build-clients.yml` Run 41804705051).

## Implementation Plan — Automated Azure PostgreSQL Disaster Recovery Backup
- [x] Task 1: Update `.github/workflows/db-backup.yml` to authenticate via `secrets.AZURE_CREDENTIALS` (used by `deploy-azure.yml`).
- [x] Task 2: Dynamically discover active `ConnectionStrings__Default` from Azure Container App `jolinx-api` on `rg-jolinx-prod`.
- [x] Task 3: Temporarily whitelist GitHub Actions runner IP in Azure PostgreSQL flexible server firewall (`businessos-pg-prod`) with `always()` cleanup.
- [x] Task 4: Parse connection parameters in Python into standard PG environment variables and mask sensitive passwords with `::add-mask`.
- [x] Task 5: Execute custom compressed `pg_dump` for Production (`businessos`) and Staging (`businessos_staging`) and upload 90-day retention artifact.
- [x] Task 6: Verify end-to-end execution on GitHub Actions (Run 41806147121 completed with SUCCESS).
## Implementation Plan — Tablet POS Pause Order & Quick Sale Auto-Resolution (Build 84)
- [x] Task 1: Add "Weka Oda Pembeni" (Pause Order) icon button (`Icons.pause_circle_outline`) to tablet/desktop cart sidebar (`_DesktopCartSidebar`) alongside the Pay button in `pos_page.dart`.
- [x] Task 2: Add interactive parked orders badge chip (`"${parkedCarts.length} pembeni"`) in `_DesktopCartSidebar` header to view/restore held orders.
- [x] Task 3: In `CheckoutController._tryOnline`, auto-resolve `QuickSaleDefaults.provisionalProductId` to real product ID before submitting online to eliminate 404 "Taarifa hazipatikani".
- [x] Task 4: In `error_mapper.dart`, preserve backend error message on 404 (`NotFoundException(message ?? 'Taarifa hazipatikani.')`).
- [x] Task 5: Bump client version code to `1.0.0+84` in `pubspec.yaml` and `app_update_service.dart`.
- [x] Task 6: Commit, push to `feature/invoice-delivery`, and trigger remote CI/CD workflow `build-clients.yml` (Run 41810430474).

## Implementation Plan — Enterprise Barcode System, Custom Symbologies, Universal Label Sizing & Staging Build (Build 85)
- [x] Task 1: Dependencies & Permissions — Add `barcode_widget: ^2.0.4`, `mobile_scanner: ^6.0.4`, and `android.permission.CAMERA` in `AndroidManifest.xml`.
- [x] Task 2: Domain & Persistence Layer — Create `BarcodeSettingsStore` with custom prefix, symbology choice (Code 128, EAN-13, Both), display toggles, custom sticker dimensions (arbitrary mm width/height), and continuous roll support.
- [x] Task 3: Barcode & Label Engine — Create `BarcodeGeneratorService` (Code 128, GS1 modulo-10 check digits for EAN-13 & UPC-A, format detection) and `BarcodeLabelPrinterService` (dynamic vector rendering for any label size in mm and A4 multi-label sheets).
- [x] Task 4: Zero-Focus Hardware & Mobile Scanner Services — Create `HardwareScannerListener` (capturing keystroke wedge barcode scanners <65ms interval with Enter/Tab terminators) and `MobileBarcodeScannerModal` (reticle overlay, torch toggle, multi-format camera scanning).
- [x] Task 5: Digital Stockrooms & Spatial Mapping — Add `aisleBin` to `Product` model, `CachedCatalogDao` barcode lookups, and `DigitalStockroomSheet` displaying multi-branch stock levels and exact bin coordinates.
- [x] Task 6: POS & Workflow Integration — Wire hardware scanner & camera scan to `pos_page.dart` (instant add-to-cart respecting advisory stock), `product_form_page.dart` (scan, generate, preview & print), `stock_page.dart` (quick locate modal), and `purchase_form_page.dart` (receiving scan).
- [x] Task 7: Settings & Localization — Create `BarcodeLabelSettingsPage` with live sample preview and full English/Swahili translations across 32 strings.
- [x] Task 8: Unit Testing & Verification — Create unit test suites `test/core/barcode/barcode_generator_test.dart` and `test/features/inventory/barcode_label_printer_service_test.dart`.
- [x] Task 9: Version Bump — Bump client version code to `1.0.0+85` in `pubspec.yaml` and `app_update_service.dart`.
- [x] Task 10: Remote Staging Build & Artifact Verification — Commit, push to `feature/invoice-delivery`, and trigger remote CI/CD workflow `build-clients.yml` with `deploy_target: staging` (Run 41822188611 — APK published to `releases/tag/staging-latest`).

## Implementation Plan — Back-Office Portal for Omni-Tenant Management, Platform SuperAdmin Role, and Support Console
- [x] Task 1: Platform Role Architecture & Domain Security — Create `PlatformRoleType` enum (`None`, `PlatformStaff`, `PlatformSuperAdmin`) and `PlatformOperator` aggregate root in `PlatformRole.cs` with EF mapping in `BusinessDbContext.cs` and migration `20261110120000_AddPlatformOperators.cs`.
- [x] Task 2: JWT Claims & Token Identity — Extend `ITokenService` and `JwtTokenService` to inject `platform_role` claim into access tokens on sign-in and token refresh.
- [x] Task 3: Backend Authorization Policies & Minimal APIs — Create `RequirePlatformSuperAdmin()` and `RequirePlatformStaffOrSuperAdmin()` endpoint filters and map endpoints under `/api/v1/admin/fleet/*`, `/api/v1/admin/tenants/{tenantId}/*`, and `/api/v1/admin/platform-team/*`.
- [x] Task 4: Omni-Tenant Application CQRS Handlers — Implement `FleetManagementQueries.cs`, `OmniTenantCatalogCommands.cs` (product table, inline edit, stock adjust, starter packs), `OmniTenantSalesCommands.cs` (sales table, details, void), `OmniTenantInvoicesCommands.cs` (invoices table, status update), `ImpersonateTenantCommand.cs` (support token minting), and `PlatformTeamCommands.cs` (staff directory & invite/revoke).
- [x] Task 5: Database Seeder — Seed primary operator `joberthix@gmail.com` as `PlatformSuperAdmin`.
- [x] Task 6: Portal Central API Client — Create `portal/src/services/api.js` with token storage, base URL configuration, auth headers, and offline fallbacks.
- [x] Task 7: Portal Omni-Tenant Components — Build `OmniProductsTable.jsx` (inline editing, stock adjustment, starter catalog seeding), `OmniSalesTable.jsx` (sales table, receipt inspector modal, voiding), `OmniInvoicesTable.jsx` (invoices table, balance, status switcher), and `OmniCashSessionsTable.jsx` (POS till drawer sessions).
- [x] Task 8: Portal Team Management Component — Build `PlatformTeamManager.jsx` for SuperAdmins to manage platform staff and assign/revoke roles.
- [x] Task 9: Portal Omnipresent Tenant Console — Build `TenantDetailConsole.jsx` with milestone progress tracker (5 steps), health status score, overview KPIs, sub-navigation, and "🚀 Fungua Kwenye App (Support Login)" launcher.
- [x] Task 10: Upgrade Portal App — Integrate Fleet Directory with KPI cards, search, health/status filters, operator profile badge, and login modal in `portal/src/App.jsx`.
- [x] Task 11: Client App Support Banner — Update `AuthUser` in `session.dart` and add top amber Support Mode banner in `dashboard_page.dart`.
- [ ] Task 12: Commit, push to `feature/invoice-delivery`, and verify GitHub Actions deployment to staging (`deploy-azure.yml` -> `jolinx-api-staging`, `deploy-portal.yml` -> Cloudflare Pages `jolinx-portal` staging branch).

## Implementation Plan — Logo Auto-Fitting & End-to-End Delivery Note Workflow (Build 88)
- [x] Task 1: Logo Scaling & Responsive Auto-Fitting — Expand logo constraints in `local_pdf_document_generator.dart` and `invoice_a4_preview_card.dart` to `maxWidth: 150`, `maxHeight: 70` with `BoxFit.contain` so landscape & square logos render crisply without squishing.
- [x] Task 2: Official Branding on A4 Delivery Note — Integrate organization logo and company header info into `generateDeliveryNoteA4` alongside the Delivery Note badge.
- [x] Task 3: Localization — Add Swahili and English translation keys in `app_en.arb`, `app_sw.arb`, and generated localizations (`app_localizations.dart`, `app_localizations_en.dart`, `app_localizations_sw.dart`) for the delivery note creation flow.
- [x] Task 4: Delivery Note Launcher Modal — Create `CreateDeliveryNoteSheet` widget allowing the merchant to input driver/vehicle, adjust dispatch quantities for partial fulfillment, and generate the note.
- [x] Task 5: Invoice Detail Page Integration — Add prominent "Toa Delivery Note" action card and button in `InvoiceDetailPage`.
- [x] Task 6: Version Bump — Bump client version code to `1.0.0+88` in `pubspec.yaml` and `app_update_service.dart`.
- [x] Task 7: Verification & Testing — Added Delivery Note unit tests in `test/features/invoices/offline_invoicing_test.dart`, commit, push to `feature/invoice-delivery`, and trigger remote CI/CD workflow `build-clients.yml`.

## Implementation Plan — Configurable Invoice Prefix & Retroactive Past Invoices Display (Build 89)
- [x] Task 1: Domain & Organization Model Extension — Add `invoicePrefix` to `Organization`, and add `displayNumber([String? customPrefix])` to `CustomerInvoice` & `CustomerInvoiceSummary` with smart retroactive prefix resolution.
- [x] Task 2: UI Configuration in Invoice Branding Sheet & Settings — Add Invoice Prefix selector (`INV`, `CINV`, Custom) to `InvoiceBrandingSheet` and `SettingsPage`.
- [x] Task 3: Retroactive Invoice Number Display Across All Screens — Update `InvoicesPage`, `InvoiceDetailPage`, `InvoiceA4PreviewCard`, `LocalPdfDocumentGenerator`, and `InvoicePreviewScreen` to render `invoice.displayNumber(org?.invoicePrefix)`.
- [x] Task 4: New Invoice Creation & Local Persistence — Update local sequence allocator in `InvoiceRepository.create` to respect `invoicePrefix`.
- [x] Task 5: Localization — Add Swahili and English translation keys in `app_en.arb`, `app_sw.arb`, and generated localizations.
- [x] Task 6: Unit Tests — Add comprehensive tests in `test/features/invoices/offline_invoicing_test.dart` for prefix configuration and retroactive formatting.
- [x] Task 7: Version Bump & Remote Build — Bump version code to `1.0.0+89` in `pubspec.yaml` & `app_update_service.dart`, commit, push to `feature/invoice-delivery`, and trigger remote CI/CD build.

## Implementation Plan — Seamless Invoice Navigation & Persistent Prefix Configuration (Build 90)
- [x] Task 1: Persistent Invoice Prefix in Organization Repository — Update `OrganizationRepository.update()` to include `invoicePrefix` in optimistic model, payload, and `_mergeWithLocalFallback` so saving never erases the user's custom prefix.
- [x] Task 2: Tenant Document Configuration Prefix Integration — Add `invoicePrefix` to `TenantDocumentConfiguration` domain model, serialization, and update payload; add `updateInvoicePrefix()` in `DocumentTemplateController` and bind it to backend `/api/v1/tenant-document-configurations/{documentType}`.
- [x] Task 3: Stage 5 Prefix Persistence in Invoice Branding Sheet — Update `InvoiceBrandingSheet.initState` to read existing prefix from both `Organization` and `TenantDocumentConfiguration`, and persist across both stores in `_save()`.
- [x] Task 4: Seamless Return to Invoices List — Add explicit `AppBar` leading back button, `PopScope` hardware back handler, and full-width "Rudi kwenye Orodha ya Ankara" action button on `InvoiceDetailPage`.
- [x] Task 5: Safe Navigation on Invoice Creation & Preview — Replace stack-destroying `context.go()` with `context.pushReplacement()` in `CreateInvoicePage._save()` so `InvoicesPage` remains in history; add `PopScope` and leading back navigation in `CreateInvoicePage` and `InvoicePreviewScreen`.
- [x] Task 6: Unit Tests & Verification — Add tests in `test/features/invoices/document_template_test.dart` verifying `invoicePrefix` serialization and update request formatting.
- [x] Task 7: Version Bump & Remote CI/CD Build — Bump version code strictly to `1.0.0+90` in `pubspec.yaml` and `app_update_service.dart`, commit, push to `feature/invoice-delivery`, and trigger GitHub Actions build.

## Implementation Plan — Universal PDF Preview Engine, Delivery Note Error Recovery & Delivery Notes List (Build 91)
- [x] Task 1: Cross-Platform Universal PDF Preview (`InvoicePreviewScreen`) — Replace fragile `pdfx` `PdfView` (which showed "null" text on white canvas on Web and mobile due to missing `pdf.js` / plugin channels) with battle-tested `PdfPreview` from package `printing`. Supports high-resolution rendering, pinch-to-zoom, pan, responsive multi-page layouts, and proper error handling with zero external js dependencies.
- [x] Task 2: Delivery Note Preview Error Recovery — Add `final DeliveryNote? initialDeliveryNote;` to `InvoicePreviewScreen` constructor, fallback to it if `getById` fails, update `_effectiveDocNumber` to handle delivery notes, pass `initialDeliveryNote: note` from `create_delivery_note_sheet.dart`, and make `DeliveryNoteRepository.getById` resilient to all network exceptions by falling back to local cache.
- [x] Task 3: Receipts Preview Robustness (`ReceiptPreviewPage`) — Ensure `ReceiptPreviewPage._load()` converts `SaleDto` to `ReceiptPreview` using `ReceiptPrinterService.saleToReceipt` when loading from `saleRepository.getById`, eliminating blank/legacy fallbacks and enabling all action buttons (Print, Copy, Share, Save).
- [x] Task 4: Delivery Notes Controller & State (`delivery_notes_controller.dart`) — Create `DeliveryNotesController` and state (`DeliveryNotesLoading`, `DeliveryNotesLoaded`, `DeliveryNotesFailure`) with pagination, search, status filtering, and silent refresh.
- [x] Task 5: Delivery Notes Tab in Invoices Hub (`invoices_page.dart`) — Add top TabBar ("Ankara za Mauzo" / "Sales Invoices" and "Waraka wa Mzigo" / "Delivery Notes"). Build full delivery notes view with status filters (All, Draft, Dispatched, Delivered, Cancelled), search, item cards displaying DN number, customer, vehicle, driver, item count, sync status, and direct tap/button to open `InvoicePreviewScreen`.
- [x] Task 6: Invoice Detail Page Delivery Notes Section (`invoice_detail_page.dart`) — Show existing delivery notes issued for the invoice under the "Toa Waraka wa Usafirishaji" card, with quick view/print launcher.
- [x] Task 7: Unit Testing & Verification — Update/add unit tests in `test/features/invoices/offline_invoicing_test.dart` and `test/features/invoices/document_template_test.dart` verifying delivery note state, serialization, and preview resilience.
- [x] Task 8: Version Bump — Bump version code to `1.0.0+91` in `pubspec.yaml` and `app_update_service.dart`.
- [x] Task 9: Commit, Push & Remote CI/CD Staging Build — Commit and push to `feature/invoice-delivery`, and trigger GitHub Actions `build-clients.yml` for staging APK release (Run 44487179116 — APK published to `staging-latest`).

## Implementation Plan — Executive Delivery Note Template, SKU Glyph Fix & Sync Validation (Build 92)
- [x] Task 1: Fix SKU Missing Glyph / Broken Icon Bug — Replaced unicode em-dash `\u2014` (`'—'`) in `LocalPdfDocumentGenerator` with clean ASCII hyphen `'-'`. Unicode em-dash was missing from standard PDF WinAnsi font tables, causing the PDF canvas on Web & mobile to render a missing glyph box/icon.
- [x] Task 2: Populate Product SKU Across Invoices & Delivery Notes — Added `sku` to `InvoiceLine`, `InvoiceDraftLine`, `_LineInputs`, `create_invoice_page.dart`, and `create_delivery_note_sheet.dart` with automatic catalog product lookup fallback so actual SKUs are always passed to `DeliveryNoteItem`.
- [x] Task 3: World-Class Executive Delivery Note Template — Redesigned `generateDeliveryNoteA4` with company logo/monogram, linked Sales Invoice reference (`#INV-...`), dual side-by-side logistics cards (Consignee & Destination vs Transport & Dispatch), item verification table with SKU column & completion status (`Complete` vs `Partial`), table totals summary strip, handling notes callout, dual formal sign-off boxes (Dispatched By & Received In Good Condition By with Official Rubber Stamp box), and document security footer.
- [x] Task 4: 80mm Continuous Thermal Delivery Note Profile — Enhanced `generateDeliveryNoteThermal80mm` with linked invoice number, vehicle/driver info, SKU, and recipient signature line.
- [x] Task 5: Backend Synchronization Compliance & Validation Fix — Added `description`, `productName`, `quantityDelivered`, and `quantityToDeliver` to `DeliveryNoteItem.toJson()` and `_syncSingleDeliveryNote` in `SyncQueueProcessor` and `DeliveryNoteRepository`. Added `_isValidGuid` validation to prevent sending empty/invalid IDs to C# backend `Guid?` parameters, resolving HTTP 400 Bad Request errors.
- [x] Task 6: Document Template 404 Prevention — Updated `DocumentTemplateRepository.getTemplate(id)` to immediately return built-in template details for `tpl-` client archetype IDs without firing remote HTTP GET calls that 404 on the backend.
## Implementation Plan — Contiguous Document Numbering & Delivery Note Status Lifecycle (Build 93)
- [x] Task 1: Contiguous Sequential Number Generation — Replaced random epoch milliseconds hash (`now.millisecondsSinceEpoch % 10000`) in `DeliveryNoteRepository` and `InvoiceRepository` with atomic, persistent monthly sequence counters (`dn_seq_YYYYMM` and `inv_seq_PREFIX_YYYYMM`) via `OfflineCacheDao`. Documents are now cleanly, sequentially numbered (`DN-202611-0001`, `DN-202611-0002`... and `INV-202611-0001`, `INV-202611-0002`...).
- [x] Task 2: Controller Status Transitions — Added `dispatch()`, `deliver()`, and `cancel()` state management methods to `DeliveryNotesController` with silent background state reloading.
- [x] Task 3: Interactive Status Transition UI on Delivery Notes List — Upgraded `_DeliveryNoteCard` in `invoices_page.dart` into a `ConsumerWidget` with:
  - Direct "Safirisha / Dispatch" action button (with truck icon) when in `Draft` state.
  - Direct "Imefika / Delivered" action button (with checkmark icon) when in `Dispatched` state.
  - 3-dots popup options menu (`PopupMenuButton`) with full action suite including cancellation.
  - Localized modal dialogs for entering driver/vehicle/carrier details and recipient confirmation.
- [x] Task 4: Interactive Status Transitions on Preview Screen — Added status actions directly into `InvoicePreviewScreen` AppBar so merchants can dispatch or mark delivered right while reviewing the PDF document, triggering an immediate on-the-fly PDF re-render with updated status badges and timestamps.
- [x] Task 5: Unit Tests — Added unit tests in `test/features/invoices/offline_invoicing_test.dart` verifying `DeliveryNoteStatus` transitions (Draft -> Dispatched -> Delivered -> Cancelled) and sequential numbering format compliance.
- [x] Task 6: Version Bump — Bumped version code to `1.0.0+93` in `pubspec.yaml` and `app_update_service.dart`.

## Implementation Plan — Tax Invoice System, Conversion from Proforma/Normal & VRN Configuration (Build 94)
- [x] Task 1: Domain & Organization Layer — Extend `Organization` model in `organization_repository.dart` with `vrn`, `isVatRegistered`, `defaultVatRate` (18.0%), and `isTaxInclusive`. Extend `CustomerInvoice` & `CustomerInvoiceSummary` in `invoice.dart` with `customerVrn` and support for `TAX INVOICE` / `PROFORMA INVOICE` / `INVOICE`.
- [x] Task 2: Repository Conversion & VAT Engine — Add `convertToTaxInvoice({required String id, double vatRate = 18.0, String? customerVrn, bool isTaxInclusive = false})` to `InvoiceRepository` with automatic recalculation of taxable subtotal, 18% VAT amount, and gross total, updating title to `'TAX INVOICE'`.
- [x] Task 3: Interactive Conversion Modal in Invoice Details — Add "Badilisha kuwa Tax Invoice" (Convert to Tax Invoice) action button and modal in `InvoiceDetailPage` with live VAT preview and optional customer VRN input.
- [x] Task 4: Document Type & VAT in Invoice Creation Wizard — Update `CreateInvoicePage` to allow choosing Document Type (Tax Invoice with 18% VAT, Proforma Invoice, or Standard Invoice), defaulting to Tax Invoice if business is VAT-registered.
- [x] Task 5: Organization VRN & VAT Settings UI — Add VRN input, VAT-registered toggle, and default VAT rate configuration in `SettingsPage` and `OrganizationRepository`.
- [x] Task 6: Executive Tax Invoice PDF & Print Layout — Update `LocalPdfDocumentGenerator` and `InvoiceA4PreviewCard` across all archetypes to render official `TAX INVOICE / ANKARA YA KODI` layout with seller TIN & VRN, customer TIN & VRN, and full Tax Breakdown table (Taxable Subtotal, VAT @ 18%, Total Amount).
- [x] Task 7: Unit Tests & Verification — Add comprehensive tests in `test/features/invoices/offline_invoicing_test.dart` verifying VAT calculations, tax inclusive/exclusive modes, and conversion from proforma to tax invoice. All 21 tests pass with zero warnings.
- [x] Task 8: Version Bump — Bump version code to `1.0.0+94` in `pubspec.yaml` and `app_update_service.dart`.

## Implementation Plan — Document Lineage for Tax Invoices & Frictionless Delivery Dispatch (Build 95)
- [x] Task 1: Document Lineage & Immutability — Updated `InvoiceRepository.convertToTaxInvoice` so converting a Proforma generates a brand-NEW `CustomerInvoice` (`documentTitle: 'TAX INVOICE'`, new sequential number, reference pointing back to `'Proforma #${existing.displayNumber}'`, line taxes calculated), while leaving the original Proforma 100% intact as a permanent legal audit trail.
- [x] Task 2: Seamless Navigation in Invoice Details — Updated `InvoiceDetailPage._promptConvertToTaxInvoice` to receive the newly created Tax Invoice, display a clear success notification with the new invoice number, and immediately navigate (`pushReplacement`) to the new Tax Invoice.
- [x] Task 3: Intelligent Direct Dispatch in Sheet — Added `_driverPhoneController` and `directDispatch` support to `CreateDeliveryNoteSheet` and `DeliveryNoteRepository.create`. When driver or vehicle is entered, users can tap "Tengeneza na Safirisha Moja kwa Moja" (Create & Dispatch Directly) to generate the note already in `dispatched` status with zero redundant dialogs, or choose "Hifadhi kama Rasimu (Draft)".
- [x] Task 4: State-Aware 1-Tap Quick Confirmation for Dispatch — Upgraded dispatch actions in `invoices_page.dart` and `invoice_preview_screen.dart`: if transport details (driver/vehicle) already exist on the draft delivery note, clicking "Safirisha / Dispatch" displays a 1-tap confirmation card ("Safirisha Sasa") with an edit option, eliminating repetitive 4-field re-entry forms.
- [x] Task 5: Unit Tests — Added tests in `test/features/invoices/offline_invoicing_test.dart` verifying document lineage immutability and direct dispatch state persistence. All 23 tests pass cleanly.
- [x] Task 6: Version Bump — Bumped version code to `1.0.0+95` in `pubspec.yaml` and `app_update_service.dart`.
- [x] Task 7: Commit, Push & Remote CI/CD Staging Build — Push to `feature/invoice-delivery` and trigger remote GitHub Actions workflow `build-clients.yml`.

## Implementation Plan — Multi-Currency Invoicing & Exchange Rate Management (Build 96)
- [x] Task 1: Shared Currency Registry & Money Formatting — Added `lib/shared/format/currency_registry.dart` and updated `lib/shared/format/money.dart` with ISO-4217 presets (`TZS`, `USD`, `KES`, `UGX`, `RWF`, `BIF`, `EUR`, `GBP`, `ZAR`, `AED`, `CNY`), custom 3-letter codes, and currency-specific decimal precision.
- [x] Task 2: Backend Multi-Currency Domain, API & EF Core Migration — Extended `CustomerInvoice`, `InvoicingDtos`, `InvoicingCommands`, `InvoicingQueries`, `InvoicingValidators`, `InvoiceEndpoints`, and `BusinessDbContext` with `ExchangeRate`, `BaseCurrency`, and `BaseTotalAmount` snapshots, plus migration `20261204150000_AddInvoiceCurrencyExchangeRate`.
- [x] Task 3: Live FX Cache & Offline Fallback — Added `IExchangeRateFeedService`, `GetExchangeRatesQuery`, `ExchangeRateFeedService` (`GET /api/v1/currencies/rates`), and frontend `ExchangeRateService` using `OfflineCacheDao` for 12h rate caching, remembered pair overrides, and East African baseline fallback.
- [x] Task 4: Frontend Invoice Creation, Detail, List, Preview & PDF Parity — Added currency selector, editable exchange rate (`1 [Currency] = X [BaseCurrency]`), native price list priority (`ProductRepository.priceLists`) + FX conversion fallback, drift-free `baseUnitPrice` switching, dual-currency internal views (`≈ TZS ...`), base-currency KPI aggregation, and currency-aware A4/80mm PDF rendering.
- [x] Task 5: Localization & Unit Tests — Added EN/SW localization keys (`app_en.arb`, `app_sw.arb`, generated l10n), backend tests (`CustomerInvoiceTests.cs`, `ExchangeRateFeedServiceTests.cs`), and Flutter tests (`test/features/invoices/multi_currency_invoicing_test.dart`).
- [x] Task 6: Version Bump & Staging Deployment — Bumped client version to `1.0.0+97` in `pubspec.yaml` and `app_update_service.dart`, added Currency & FX controls directly inside the Step 1 Item List in `create_invoice_page.dart`, and pushed to `feature/invoice-delivery` for staging CI/CD workflows.

## Implementation Plan — 3-Stage Fintech Invoice Builder & Mobile Ergonomics (Build 98)
- [x] Task 1: Design & Prototype — Created and refined `invoice_fintech_redesign.html` combining the 3-stage Fintech flow (`Buyer` -> `Items` -> `Finish`) with InvoiceHome completeness guardrails, free-typing custom items/services, and plain-language English/Swahili copy.
- [x] Task 2: Rewrite `CreateInvoicePage` — Implemented the 3-stage Fintech builder in `lib/features/invoices/presentation/pages/create_invoice_page.dart` with seller readiness banner, buyer chips & payment-term tracking, in-stage currency chips + exchange rate, custom/catalog line cards with `Add Item` & `Pick Saved` below the last item (opening a modal bottom drawer), non-skippable Finish checklist, desktop split-screen A4 preview, and responsive Running Total row.
- [x] Task 3: Preview Overflow Fix & Widget Tests — Fixed mobile `RenderFlex` overflow in `invoice_a4_preview_card.dart`, added widget tests in `test/features/invoices/create_invoice_page_test.dart`, and verified `flutter analyze` and all 43 tests in `test/features/invoices/` pass.
- [x] Task 4: Version Bump & Commit — Bumped client version to `1.0.0+98` in `pubspec.yaml` and `app_update_service.dart`.

## Implementation Plan — Role-Adaptive Dashboard & Navigation (Invoice-Only / POS-Only / Unified) (Build 99)
- [x] Task 1: Visual Mockup — Built `dashboard_role_previews.html` comparing Invoice Only, POS Only, and Unified (Both POS + Invoicing) layouts across Desktop/Web and Mobile in EN & SW.
- [x] Task 2: Cashflow & Invoice Metrics — Added `CashflowComparisonChart` (`cashflow_comparison_chart.dart`) and `InvoiceDashboardMetrics` / `InvoiceSetupBanner` / `InvoiceFollowUpCard` / `RecentInvoicesCard` (`invoice_dashboard_sections.dart`) with multi-currency base aggregation (`baseTotalAmount`, `baseAmountPaid`, `baseBalanceDue`) and overdue sorting.
- [x] Task 3: Adaptive DashboardPage — Updated `dashboard_page.dart` to render dedicated KPIs, headers, quick actions, comparison charts, and follow-up queues per workspace mode (`invoiceOnly`, `posOnly`, `unified`) and fixed mobile/desktop `RenderFlex` overflows in `_GreetingHeader` and `_SectionHeader`.
- [x] Task 4: Adaptive HomePage Shell — Updated `home_page.dart` navigation (`Dashboard`, `Customers`, `Invoices`, `Reports`, `More` for Invoice-Only; 6-tab Desktop rail + Direct `Invoices` tab for Unified; original layout for POS-Only).
- [x] Task 5: Tests & Version Bump — Added unit & widget tests in `test/features/dashboard/role_adaptive_dashboard_test.dart`, verified zero analyzer warnings and all dashboard + invoice tests passing, and bumped version to `1.0.0+99`.

## Implementation Plan — Realistic Uploaded Stamp Processing & Hand-Stamped Invoice Visuals (Build 100)
- [x] Task 1: Stamp Image Cleanup & Auto-Trim Service — Added `StampInkTone`, `ProcessedStampPixels`, `stampRotationRadians`, `processStampRgbaPixels`, and `processUploadedStampBase64` in `lib/core/platform/logo_picker_service.dart` using pure `dart:ui` pixel processing: auto-trims empty paper whitespace, smoothly strips white/grey paper background to transparent alpha, boosts stamp ink contrast, and exports a crisp transparent PNG (up to 600px) without upscaling small stamps.
- [x] Task 2: Upload & Preview UX in `InvoiceBrandingSheet` — Updated `_pickSignatureFromGallery` and Section 4 in `lib/features/invoices/presentation/widgets/invoice_branding_sheet.dart` to run `processUploadedStampBase64`, display the processed stamp over a realistic `HandStampedSignatoryBlock` preview card, and support one-tap ink cleanup (`Original`, `Indigo Ink`, `Crimson Ink`, `Black Ink`).
- [x] Task 3: Shared Hand-Stamped Footer Widget (`HandStampedSignatoryBlock`) — Created `lib/features/invoices/presentation/widgets/hand_stamped_signatory_block.dart` (with `Clip.none` `Stack` layering, `90–96 dp` legible stamp sizing, deterministic slight tilt `-5.5°` to `-10.5°` seeded by document number, downward overlap crossing the signature line, and `BlendMode.multiply` + `0.88` ink opacity) and wired it across all 4 layouts in `invoice_a4_preview_card.dart` (plus responsive `Flexible` protection on `_rightAlignedMetaRow`).
- [x] Task 4: PDF Parity in `LocalPdfDocumentGenerator` — Added `_buildPdfHandStampedSignatoryBlock` in `lib/features/invoices/presentation/services/local_pdf_document_generator.dart` (`74–78 pt` stamp height, `pw.Transform.rotate`, crossing the signature rule, `pw.Opacity(0.86)`) across all 4 A4 invoice templates and the Dispatched By block of `generateDeliveryNoteA4`.
- [x] Task 5: Web Portal Preview Parity — Updated `portal/src/components/PhoneInvoicePreviewCanvas.jsx` with `HandStampedSignatoryBlock` rendering `org.signatureBase64` / `invoice.signatureBase64` with `mix-blend-multiply`, deterministic tilt, and line overlap matching Flutter.
- [x] Task 6: Unit & Widget Tests — Added `test/features/invoices/hand_stamped_visuals_test.dart` covering pixel background removal / auto-trim, PNG end-to-end processing, `HandStampedSignatoryBlock` rendering, all 4 `InvoiceA4PreviewCard` layouts, and `LocalPdfDocumentGenerator` A4 invoice + delivery note PDFs.
- [x] Task 7: Verification & Version Bump — Verified `flutter analyze` (zero errors/warnings) and all 49 tests in `test/features/invoices/` passing, and bumped version code to `1.0.0+100` in `pubspec.yaml` and `lib/core/services/app_update_service.dart`.

## Implementation Plan — Cloudflare R2 Stamp Storage & Permanent Wipe/Replace (Build 101)
- [x] Task 1: Backend R2 Storage, Domain & Migration — Replaced database Base64 storage with lightweight object key `StampKey` (`character varying(300)`, nullable) on `Tenant`, `BusinessDbContext`, `Program.cs` `schemaSelfHealingStatements`, EF migration `20261206120000_AddTenantStampKey`, and `BusinessDbContextModelSnapshot.cs`; enabled `DisablePayloadSigning = true` in `S3FileStorage` for Cloudflare R2 compatibility.
- [x] Task 2: R2 Upload, Stream & Delete Endpoints — Created `OrganizationStampCommands.cs` (`UploadOrganizationStampCommand`, `DeleteOrganizationStampCommand`, `GetOrganizationStampQuery`) backed by `IFileStorage` (uploading PNGs to `tenants/{tenantId}/stamps/{guid}.png`, deleting previous object on replace, and permanently deleting object on `DELETE /api/v1/organization/stamp`), mapped `/api/v1/organization/stamp` in `OrganizationEndpoints.cs`, and wired `StampUrl` + `GET /api/v1/public/invoices/{token}/stamp` in `PublicInvoiceVerificationEndpoints.cs` & `InvoiceVerificationHtmlRenderer.cs`.
- [x] Task 3: Flutter R2 Stamp Sync & Wipe — Updated `Organization` & `OrganizationRepository` so `PUT /api/v1/organization` never writes stamp images into PostgreSQL, uploads/replaces go to `POST /api/v1/organization/stamp`, deletes call `DELETE /api/v1/organization/stamp` + wipe `OfflineCacheDao`, and `get()` wipes stale local cache when `stampKey == null` or downloads new PNG bytes when `stampKey` changes; updated `PhoneInvoicePreviewCanvas.jsx` to support `stampUrl` / `/api/v1/organization/stamp`.
- [x] Task 4: Unit Tests (Backend & Flutter) — Added tests in `TenantTests.cs` verifying `SetStampKey` and `UploadOrganizationStampCommandHandler` / `DeleteOrganizationStampCommandHandler` object storage lifecycle without storing image bytes in DB; updated `test/features/settings/organization_repository_test.dart` verifying `POST/GET/DELETE /api/v1/organization/stamp` and multi-device cache cleanup.
- [x] Task 5: Full Verification & Version Bump — Verified `BusinessOS.API` and `BusinessOS.Workers` `dotnet build --warnaserror` (0 warnings, 0 errors), `flutter analyze --no-pub --no-fatal-infos` (0 errors/warnings), and all tests in `test/features/invoices/` and `test/features/settings/` passing; bumped client version to `1.0.0+101` in `pubspec.yaml` and `app_update_service.dart`. (Note: `BusinessOS.Tests` has pre-existing unrelated compile errors in `DeliveryNoteTests.cs`, `TransactionBehaviorTests.cs`, and `TemplateRenderServiceTests.cs` from `feature/invoice-delivery`.)

## Implementation Plan — Executive Unpaid/Paid Invoice Overhaul & Centered Stamp Placement (Build 102)
- [x] Task 1: Shared Invoice Display Helpers (`invoice_template_helpers.dart`) — Added `splitLineDescription`, `formatBillingCurrencyPill`, `formatTwoDecimals`, `formatPaymentTimestamp`, and `resolveStructuredPayment` (Bank grid + `Settlement Confirmation` message builder).
- [x] Task 2: Centered Floating Stamp Placement — Upgraded `HandStampedSignatoryBlock`, `_buildPdfHandStampedSignatoryBlock`, and Web `PhoneInvoicePreviewCanvas` `HandStampedSignatoryBlock` to support clean borderless centered alignment (`CrossAxisAlignment.center` / `alignCenter: true` / `align="center"`) directly overlapping the `Authorized Signature & Stamp` rule.
- [x] Task 3: Unified All 4 Invoice Templates (Flutter Preview, Native PDF, Web Portal, & Verification HTML) — Upgraded `Executive Corporate`, `Modern Ribbon`, `Classic Wholesale Grid`, and `Custom Letterhead` (plus `80mm` slip) across `invoice_a4_preview_card.dart`, `local_pdf_document_generator.dart`, `PhoneInvoicePreviewCanvas.jsx`, and `InvoiceVerificationHtmlRenderer.cs` with: clean top header & soft outlined `UNPAID`/`PAID` pills, `BILLING CURRENCY` badge inside `BILL TO`, 6-column table (`# | ITEM DESCRIPTION | UNIT | QTY | UNIT PRICE | LINE TOTAL`) with secondary subtitle lines, right-aligned summary card with always-visible `Amount Paid` & dynamic amber/navy `Balance Due` bar, 2-column split (Unpaid Amber Bank Transfer grid vs. Paid `PAYMENT HISTORY / RECEIPTS` + Green `Settlement Confirmation` on left, centered floating stamp on right), and dashed QR verification footer strip.
- [x] Task 4: Line Item Subtitle Input — Added optional `Details / Scope Note` field on `_LineInputs` / `_FintechLineCard` in `create_invoice_page.dart` encoding `title\nsubtitle` seamlessly without API breakage.
- [x] Task 5: Tests, Analyzers & Version Bump — Expanded `hand_stamped_visuals_test.dart`, bumped version to `1.0.0+102`, and verified `flutter analyze` (0 errors/warnings), `flutter test test/features/invoices/` (50/50 passed), and `BusinessOS.API` `dotnet build --warnaserror` (0 warnings, 0 errors).

## Implementation Plan — Shadow-Invariant Stamp Background Removal & Larger Logo/Stamp Sizing (Build 103)
- [x] Task 1: 2D Local Flat-Field Paper Remover (`logo_picker_service.dart`) — Replaced global threshold in `processStampRgbaPixels` with a 14×14 bilinear local paper RGB field + normalized reflectance/chroma separation, white-flattened re-clean pass, anti-aliased ink decontamination, and isolated speck removal so unevenly lit/shadowed phone photos strip 100% of rectangular paper borders to transparent `alpha = 0`.
- [x] Task 2: Larger Logo & Stamp Sizing + Clean Line Clearance — Enlarged company logo slots across Flutter A4 (`invoice_a4_preview_card.dart`), PDF (`local_pdf_document_generator.dart`), and Web (`PhoneInvoicePreviewCanvas.jsx`), increased official stamp height/width (`118x168` screen/web, `102x146` PDF) with improved rule clearance (`stampHeight * 0.94`), and added `resolveSignatoryCaption` upgrading legacy `'Authorized Signatory'` placeholders to `'Authorized Signature & Stamp'`.
- [x] Task 3: Regression Test & Verification — Added shadowed-paper gradient test in `hand_stamped_visuals_test.dart`, bumped version to `1.0.0+103`, and verified `flutter analyze` (0 errors/warnings) and `flutter test test/features/invoices/` (51/51 passed).

## Implementation Plan — Real-World 41mm Physical Stamp Scale (Build 104)
- [x] Task 1: Life-Size 41mm Stamp Calibration — Adjusted stamp dimensions across A4 PDF (`116×160 pt` ≈ `40.9×56.4 mm`), Flutter Screen (`132×182 px`), Web Portal (`132×184 px`), Branding Sheet (`124×176 px`), and Verification HTML (`124×176 px`) to match standard 40–42 mm physical rubber stamps while keeping clear rule separation.
- [x] Task 2: Verification & Version Bump — Bumped version to `1.0.0+104` and verified `flutter analyze` (0 errors/warnings), `flutter test test/features/invoices/` (51/51 passed), and `BusinessOS.API` `dotnet build --warnaserror` (0 warnings, 0 errors).

## Implementation Plan — Multi-Account / Multi-Tenant Device Storage Isolation (Build 105)
- [x] Task 1: Tenant-Scoped Local Storage & DAOs (`OfflineCacheDao`, `SyncQueueDao`, `LocalSalesDao`, `LocalReceiptDao`, `CachedCatalogDao`, `LocalSalesService`, `WorkspaceRepository`, `ReceiptCache`, `ReceiptCustomizationNotifier`) — Introduced `activeTenantIdProvider` in `core_providers.dart` so all `OfflineCacheDao` keys namespace under `offline_cache:t:<tenantId>:<key>` and all SQLite queries (`listSales`, `byStatus`, `countByStatus`, `byClientSaleId`, `listByOperationType`, `getReceipt`, `getReceiptText`, `catalog.all`) filter strictly by `tenantId`, preventing cross-account cache merges or leakage even across session expiry.
- [x] Task 2: Complete Logout & Tenant-Switch Cleanup (`AuthController`, `providers.dart`, `SyncQueueProcessor`, `HomePage`) — Updated `AuthController` to set/clear `activeTenantIdProvider`, clear `BranchCache`, `ReceiptCache`, `WorkspaceRepository` cache, tenant entries (`clearForTenant`), and legacy un-scoped cache entries (`clearLegacyUnscoped`) on logout; expanded `workspaceJourneyBindingProvider` to reset/invalidate all feature controllers and report providers on logout or tenant switch; guarded `SyncQueueProcessor` when unauthenticated; and included unsynced invoices/delivery notes in `HomePage._confirmLogout` warning count.
- [x] Task 3: Verification & Version Bump — Updated test mocks, added `test/core/local/multi_tenant_isolation_test.dart`, bumped client version to `1.0.0+105` in `pubspec.yaml` and `app_update_service.dart`, and verified `flutter analyze` + affected test suites.

## Implementation Plan — Back-Office Portal Invoice Preview, Stamp Rendering & 1-Page Print Fix
- [x] Task 1: Embed Tenant Stamp Bytes & Public URL in Admin Preview (`OrganizationDtos.cs`, `OmniTenantInvoicesCommands.cs`) — Added `SignatureBase64` to `TenantOrganizationDto` and updated `GetTenantInvoicePreviewAdminQueryHandler` to inject `IFileStorage`, populate `StampUrl`, and read `org.StampKey` into an inline `data:<mime>;base64,...` URI so stamps render in both the portal modal and `about:blank` print windows without relative-URL or JWT issues.
- [x] Task 2: Full-Width Portal Preview Modal & 1-Page Print Polish (`primitives.jsx`, `OmniInvoicesTable.jsx`, `PhoneInvoicePreviewCanvas.jsx`) — Added `xl` (`max-w-5xl`) and `2xl` (`max-w-6xl`) widths to `Modal` (fixing fallback to 576px `md`), mapped `ribbon` templates properly, tightened `PhoneInvoicePreviewCanvas` vertical spacing and stamp clearance (`h-[94px]` spacer, `max-h-[104px]`), stripped card shadows/borders in print (`@page { size: A4 portrait; margin: 8mm; }`), and awaited image load before printing.





