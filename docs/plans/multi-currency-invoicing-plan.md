# Multi-Currency Invoice Generation & Exchange-Rate Plan (Industry-Standard ERP Pattern)

## Goal Description

Enable users to **choose any currency** when generating an invoice (e.g. `TZS`, `USD`, `KES`, `UGX`, `EUR`, `GBP`, `RWF`, `BIF`, `ZAR`, `AED`, `CNY`, or custom ISO-4217 code), while ensuring **product prices, exchange-rate conversions, line calculations, discounts, taxes, payments, previews, PDFs, and business KPIs** follow the same proven architecture used by major ERPs (**Odoo, Zoho Books, QuickBooks Online, Xero, and SAP Business One**).

### How Major Systems Handle Exchange Rates (And What We Adopt)
1. **Immutable Rate Snapshot per Invoice**: Every invoice locks in its `ExchangeRate` at issue time (`1 USD = 2,650 TZS`). Future market rate changes **never** alter historical invoices, totals, or tax records.
2. **Two-Tier Rate Source (Cached Live/Org Rates + Manual Override)**:
   - The system maintains cached exchange rates (fetched from a free FX feed when online or configured in Organization/Currency settings, cached locally for **100% offline** use).
   - Users can always **override the rate per invoice** (e.g., agreed bank/bureau rate `2,680`) and the app remembers the last-used rate for that currency pair.
3. **Two-Tier Product Price Resolution (Price List First, FX Conversion Fallback)**:
   - **Priority 1 (Native Currency Price List)**: If a product has an explicit price in `ProductPrices` for the selected currency (e.g., a `USD` price list), use it directly without conversion.
   - **Priority 2 (FX Conversion Fallback)**: Otherwise, convert the product's base-currency price using the invoice's exchange rate (`basePrice / exchangeRate`).
4. **Drift-Free Currency Switching on Draft Lines**:
   - Store each draft line's `baseUnitPrice` (in base currency) when picked/entered so switching `TZS → USD → TZS` recalculates cleanly without rounding drift.
5. **Customer-Facing vs. Internal Dual-Currency Display**:
   - **PDF / Print / Customer View**: Shows **only** the selected invoice currency (`USD 100.00`) for a clean, professional document.
   - **Internal App View (`InvoiceDetailPage` & `InvoicesPage`)**: Shows the invoice in its native currency plus a subtle base-currency equivalent (`≈ TZS 265,000`), and aggregates dashboard KPIs (`Total Billed`, `Collected`, `Outstanding`) in the organization's base currency.

---

## User Review Required

> [!IMPORTANT]
> **Exchange Rate Convention (`1 [Invoice Currency] = X [Base Currency]`)**
> Using East African market convention (`1 USD = 2,650 TZS`):
> - Converting Base → Invoice: `invoiceAmount = baseAmount / exchangeRate`
> - Converting Invoice → Base: `baseAmount = invoiceAmount * exchangeRate`
> - When `invoiceCurrency == baseCurrency`, `exchangeRate` is locked to `1.0`.

> [!NOTE]
> **Payments on Foreign-Currency Invoices**
> Following Xero / QuickBooks / Zoho Books standard: payments recorded against a `USD` invoice are entered and tracked in `USD` so `BalanceDue = TotalAmount - AmountPaid` is always exact in the invoice's currency.

---

## Open Questions

> [!IMPORTANT]
> Please confirm if you'd like:
> 1. **Automatic live FX rate fetching** (via a free, no-key endpoint like `open.er-api.com` / backend proxy cached daily, with offline fallback to last-known rate + manual edit), OR **manual + remembered rates only** for v1?
> 2. **Decimal precision**: `USD`, `EUR`, `GBP`, `KES` always display 2 decimals (`USD 10.50`), while `TZS`, `UGX`, `RWF`, `BIF` omit `.00` when whole (`TZS 10,000`)?

---

## Proposed Changes

### 1. Shared Currency Registry & Money Formatting (Frontend)

#### [NEW] `lib/shared/format/currency_registry.dart`
Centralize ISO-4217 metadata, symbols, and decimal precision rules:
```dart
class CurrencyInfo {
  const CurrencyInfo({
    required this.code,
    required this.symbol,
    required this.nameEn,
    required this.nameSw,
    this.decimalDigits = 2,
    this.showDecimalsWhenWhole = false,
  });

  final String code;
  final String symbol;
  final String nameEn;
  final String nameSw;
  final int decimalDigits;
  final bool showDecimalsWhenWhole;
}
```
Presets: `TZS`, `USD`, `KES`, `UGX`, `RWF`, `BIF`, `EUR`, `GBP`, `ZAR`, `AED`, `CNY` (plus custom 3-letter ISO code support).

#### [MODIFY] `lib/shared/format/money.dart`
- Add `roundToCurrency(double value, String currencyCode)` and `formatCurrencyAmount(double amount, {required String currencyCode, bool? alwaysDecimals})`.
- Keep `formatMoney` backward-compatible while respecting `CurrencyRegistry` decimal rules when `symbol` matches a known currency code.

---

### 2. Exchange Rate Cache & Resolution Service (Backend + Frontend)

#### [NEW] `backend/src/Application/Features/Invoicing/ExchangeRateQueries.cs` & Endpoint
- Optional/lightweight `GET /api/v1/currencies/rates?base=TZS` endpoint returning cached daily FX rates (e.g., `IMemoryCache` 12-hour TTL backed by `open.er-api.com` with graceful fallback if offline/unreachable).

#### [NEW] `lib/features/invoices/data/exchange_rate_service.dart`
- Offline-first FX rate resolver:
  1. Checks local `SharedPreferences` cache (`fx_rate_${from}_$to` + timestamp).
  2. Refreshes from backend `GET /api/v1/currencies/rates` when online.
  3. Allows instant user override on the invoice and persists the user's preferred rate locally for offline reuse.

---

### 3. Backend Domain, Application, Persistence & API

#### [MODIFY] `backend/src/Domain/Invoicing/CustomerInvoice.cs`
- Add `ExchangeRate` (`decimal`, default `1m`, must be `> 0`), `BaseCurrency` (`string`, default `Currency`), and `BaseTotalAmount` (`decimal.Round(TotalAmount * ExchangeRate, 2)`).
- Update `CustomerInvoice.Create(...)` to accept `decimal exchangeRate = 1m` and `string? baseCurrency = null`.
- Enforce: if `Currency == BaseCurrency`, `ExchangeRate = 1m`.

#### [MODIFY] `backend/src/Application/Features/Invoicing/InvoicingCommands.cs`
- Add `decimal ExchangeRate = 1m` and `string? BaseCurrency = null` to `CreateCustomerInvoiceCommand`, `CreateInvoiceCommand`, `CustomerInvoiceDto`, and `CustomerInvoiceSummaryDto`.
- Update `CustomerInvoiceMappers` and `CreateCustomerInvoiceCommandHandler` (resolving `BaseCurrency` from the tenant's organization currency when omitted).

#### [MODIFY] `backend/src/API/Endpoints/InvoiceEndpoints.cs`
- Add `decimal ExchangeRate = 1m` and `string? BaseCurrency = null` to `CreateInvoiceRequest`.

#### [MODIFY] `backend/src/Infrastructure/Persistence/BusinessDbContext.cs` & New EF Migration
- Map `ExchangeRate` (`decimal(18,6)`), `BaseCurrency` (`HasMaxLength(3)`), `BaseTotalAmount` (`decimal(18,2)`).
- Generate EF Core migration `AddInvoiceCurrencyExchangeRate`.

#### [MODIFY] `backend/src/Infrastructure/Services/InvoiceTemplateRenderService.cs`
- Ensure `Currency` always uses `invoice.Currency` (never hardcoded `"TZS"` when `invoice.Currency` is set).

---

### 4. Frontend Invoice Domain, Repository & Offline Sync

#### [MODIFY] `lib/features/invoices/domain/invoice.dart`
- Add `final double exchangeRate;` (default `1.0`), `final String? baseCurrency;`, and `double get baseTotalAmount => totalAmount * exchangeRate;` to `CustomerInvoice` and `CustomerInvoiceSummary`.

#### [MODIFY] `lib/features/invoices/data/invoice_repository.dart` & `invoices_controller.dart`
- Add `double exchangeRate = 1.0` and `String? baseCurrency` to `create(...)` and persist them in Drift/SQLite + `SyncQueue`.

#### [MODIFY] `lib/core/sync/sync_engine.dart`
- Forward `currency`, `exchangeRate`, and `baseCurrency` in `invoice.create` sync payloads.

---

### 5. Frontend Invoice Creation & Multi-Currency Pricing (`create_invoice_page.dart`)

#### [MODIFY] `lib/features/invoices/presentation/pages/create_invoice_page.dart`
1. **Currency & Exchange Rate Card (Step 0)**:
   - Currency selector dropdown (defaults to `org?.currency ?? 'TZS'`).
   - When `_currency != _baseCurrency`: show editable **Exchange Rate** field (`1 $_currency = [rate] $_baseCurrency`) pre-filled from `ExchangeRateService` (cached/offline-ready).
2. **Two-Tier Product Price Resolution (`_pickProductForLine` & `_CatalogPickerSheet`)**:
   - Check if product has an explicit price in `_currency` (via `PriceLists`); otherwise convert base-currency price via `roundToCurrency(basePrice / _exchangeRate, _currency)`.
   - In `_CatalogPickerSheet`, display the converted price in `_currency` (and base price as subtitle when converted).
   - Format inserted `unitPrice.text` using currency-appropriate decimals instead of `.toStringAsFixed(0)`.
3. **Drift-Free Live Currency Switching**:
   - Store `double? baseUnitPrice` on `_LineInputs` when a product is picked or price is entered.
   - When `_currency` or `_exchangeRate` changes, recalculate line `unitPrice`, line `discount`, `_invoiceDiscount`, and `_initialPaymentEntries` cleanly in the new currency.
4. **All Totals & Save**:
   - Pass `symbol: _currency` to all `formatMoney(...)` calls.
   - Pass `currency: _currency`, `exchangeRate: _exchangeRate`, `baseCurrency: _baseCurrency` to `invoicesControllerProvider.notifier.create(...)`.

---

### 6. Invoice List, Detail, Preview & PDF Parity

#### [MODIFY] `lib/features/invoices/presentation/widgets/invoice_a4_preview_card.dart`
- Use `invoice.currency` (falling back to `organization.currency ?? 'TZS'`) instead of `organization.currency` directly.

#### [MODIFY] `lib/features/invoices/presentation/pages/invoice_detail_page.dart`
- Pass `symbol: invoice.currency` to all `formatMoney(...)` calls and payment dialogs.
- Show a subtle `≈ TZS 265,000` equivalent chip when `invoice.currency != baseCurrency`.

#### [MODIFY] `lib/features/invoices/presentation/pages/invoices_page.dart`
- Pass `symbol: invoice.currency` on each invoice list tile.
- Aggregate KPI cards (`Total Billed`, `Collected`, `Outstanding`) using `invoice.baseTotalAmount` (and `amountPaid * exchangeRate`, `balanceDue * exchangeRate`) in the organization's base currency.

#### [MODIFY] `lib/features/invoices/presentation/services/local_pdf_document_generator.dart`
- Apply currency-aware decimal formatting (`#,##0.00` for `USD`/`EUR`/`GBP`/`KES` vs `#,##0.##` for `TZS`/`UGX`).

---

### 7. Localization

#### [MODIFY] `lib/l10n/app_en.arb` & `lib/l10n/app_sw.arb`
- Add `invoiceCurrency`, `invoiceExchangeRate`, `invoiceRateHelper`, `invoiceConvertedFromBase`, `invoiceBaseEquivalent`.

---

## Verification Plan

### Automated Tests
1. `cd backend && dotnet test` — Verify `CustomerInvoice.Create` with `USD` + `ExchangeRate = 2650m` + `BaseCurrency = "TZS"` computes `TotalAmount` and `BaseTotalAmount`, and persists/queries cleanly.
2. `flutter analyze && flutter test test/features/invoices/` — Verify `CurrencyRegistry`, `ExchangeRateService`, drift-free line conversion, `InvoiceA4PreviewCard`, and `LocalPdfDocumentGenerator`.

### Manual Verification
1. Create an invoice in `USD` with rate `1 USD = 2,650 TZS`, pick a `TZS 265,000` product -> verify it populates `100.00` USD.
2. Switch currency `USD → KES → TZS` -> verify existing lines recalculate without rounding drift.
3. Save online & offline -> verify PDF/Preview shows `USD 100.00`, Detail shows `≈ TZS 265,000`, and Invoices KPI aggregates in `TZS`.
