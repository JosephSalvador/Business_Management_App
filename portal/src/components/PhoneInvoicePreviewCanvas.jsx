import React from 'react';
import { getApiBaseUrl } from '../services/api';

/**
 * Pixel-accurate React implementation of the Flutter mobile app's
 * `InvoiceA4PreviewCard` (`lib/features/invoices/presentation/widgets/invoice_a4_preview_card.dart`).
 *
 * Renders the exact A4 & 80mm invoice layouts that the tenant sees on their phone:
 *  - 'executive' : Executive Corporate Layout (Top accent bar, metadata strip, left-accent Bill To, QR + Signature footer)
 *  - 'ribbon'    : Modern Ribbon Layout (4-column colored highlight ribbon, minimalist horizontal-rule table, pinned footer)
 *  - 'classic'   : Classic Wholesale Grid Layout (Full bordered tabular layout)
 *  - '80mm'      : 80mm Continuous Thermal POS Slip
 */

export function resolvePaymentInstructions(invoice, org) {
  if (invoice?.paymentInstructions && invoice.paymentInstructions.trim()) {
    return invoice.paymentInstructions.trim();
  }

  const lines = [];

  // 1. Parse structured paymentAccountsJson if present
  if (org?.paymentAccountsJson) {
    try {
      const parsed = JSON.parse(org.paymentAccountsJson);
      if (Array.isArray(parsed) && parsed.length > 0) {
        parsed.forEach((acc) => {
          const provider = acc.provider || acc.bankName || acc.title || acc.type || 'Account';
          const number = acc.accountNumber || acc.number || acc.lipaNumber || '';
          const name = acc.accountName || acc.name || '';
          if (number || name) {
            lines.push(
              `${provider}: ${number}${name ? ` (${name})` : ''}`.trim()
            );
          }
        });
      }
    } catch {
      // Fallback to flat fields below
    }
  }

  // 2. Flat Bank details on Organization
  if (lines.length === 0 && (org?.bankName || org?.bankAccountNumber)) {
    const bankLine = [
      org.bankName ? `Bank: ${org.bankName}` : 'Bank',
      org.bankAccountNumber ? `A/C: ${org.bankAccountNumber}` : null,
      org.bankAccountName ? `Name: ${org.bankAccountName}` : null,
      org.bankBranchOrSwift ? `Branch/SWIFT: ${org.bankBranchOrSwift}` : null,
    ]
      .filter(Boolean)
      .join(' • ');
    if (bankLine) lines.push(bankLine);
  }

  // 3. Mobile Money details
  if (org?.mobileMoneyDetails && org.mobileMoneyDetails.trim()) {
    lines.push(`Mobile Money / Lipa: ${org.mobileMoneyDetails.trim()}`);
  }

  if (lines.length === 0) {
    return `Please contact ${org?.name || 'us'} for bank or mobile money payment details.`;
  }

  return lines.join('\n');
}

export function resolveLogoSrc(logoBase64) {
  if (!logoBase64 || !logoBase64.trim()) return null;
  const clean = logoBase64.trim();
  if (clean.startsWith('data:') || clean.startsWith('http://') || clean.startsWith('https://')) {
    return clean;
  }
  if (clean.startsWith('/')) {
    return `${getApiBaseUrl()}${clean}`;
  }
  return `data:image/png;base64,${clean}`;
}

function getDeterministicStampAngleDeg(seed) {
  const s = String(seed || '').trim();
  if (!s) return -8.0;
  let hash = 2166136261;
  for (let i = 0; i < s.length; i += 1) {
    hash ^= s.charCodeAt(i);
    hash = (hash * 16777619) & 0x7fffffff;
  }
  const normalized = (hash % 1000) / 1000.0;
  return -10.5 + normalized * 5.0;
}

function splitLineDescription(rawDescription) {
  const parts = String(rawDescription || '')
    .split(/\r?\n/)
    .map((s) => s.trim())
    .filter(Boolean);
  if (parts.length === 0) return { title: '', subtitle: null };
  if (parts.length === 1) return { title: parts[0], subtitle: null };
  return { title: parts[0], subtitle: parts.slice(1).join(' • ') };
}

function formatBillingCurrencyPill(currencyCode) {
  const code = String(currencyCode || 'TZS').trim().toUpperCase();
  const map = {
    USD: 'USD ($)',
    TZS: 'TZS (TSh)',
    EUR: 'EUR (€)',
    GBP: 'GBP (£)',
    ZAR: 'ZAR (R)',
    CNY: 'CNY (¥)',
  };
  return map[code] || code;
}

function formatTwoDecimals(amount) {
  const num = Number(amount || 0);
  return num.toLocaleString('en-US', {
    minimumFractionDigits: 2,
    maximumFractionDigits: 2,
  });
}

function formatPaymentTimestamp(dateVal) {
  if (!dateVal) return '—';
  const d = new Date(dateVal);
  if (Number.isNaN(d.getTime())) return String(dateVal);
  const datePart = d.toLocaleDateString('en-GB', {
    day: '2-digit',
    month: 'short',
    year: 'numeric',
  });
  const timePart = d.toLocaleTimeString('en-GB', {
    hour: '2-digit',
    minute: '2-digit',
    hour12: false,
  });
  return `${datePart}, ${timePart}`;
}

function resolveStructuredPayment(invoice, org) {
  const clean = (v) => (v && String(v).trim() ? String(v).trim() : null);
  let firstBank = null;
  let firstMobile = null;
  if (org?.paymentAccountsJson) {
    try {
      const parsed = JSON.parse(org.paymentAccountsJson);
      if (Array.isArray(parsed)) {
        for (const acc of parsed) {
          const t = String(acc?.type || '').toLowerCase();
          if (!firstBank && (!t || t.includes('bank'))) firstBank = acc;
          if (!firstMobile && (t.includes('mobile') || t.includes('lipa'))) {
            firstMobile = acc;
          }
        }
      }
    } catch {
      // ignore invalid json
    }
  }

  const bankName =
    clean(org?.bankName) || clean(firstBank?.bankName) || clean(firstBank?.name);
  const accountName =
    clean(org?.bankAccountName) || clean(firstBank?.accountName);
  const accountNumber =
    clean(org?.bankAccountNumber) ||
    clean(firstBank?.accountNumber) ||
    clean(firstBank?.number);
  const branchOrSwift = clean(org?.bankBranchOrSwift) || clean(firstBank?.notes);
  const mobileMoneyDetails =
    clean(org?.mobileMoneyDetails) ||
    (firstMobile
      ? [firstMobile.name || firstMobile.provider, firstMobile.accountNumber || firstMobile.lipaNumber]
          .filter(Boolean)
          .join(' • ')
      : null);

  const hasBankGrid = Boolean(bankName || accountName || accountNumber);
  const payments = Array.isArray(invoice?.payments) ? invoice.payments : [];
  const latestPayment = payments.length > 0 ? payments[payments.length - 1] : null;
  const method = clean(latestPayment?.method || invoice?.paymentMethod) || '';
  const ref = clean(latestPayment?.reference || invoice?.paymentReference) || '';
  const methodLower = method.toLowerCase();
  const isBankMethod =
    !methodLower ||
    methodLower.includes('bank') ||
    methodLower.includes('transfer') ||
    methodLower.includes('benki') ||
    (bankName && methodLower.includes(bankName.toLowerCase()));

  let viaText;
  if (hasBankGrid && isBankMethod) {
    const parts = [];
    if (accountName) parts.push(`Account: ${accountName}`);
    if (accountNumber) parts.push(`No: ${accountNumber}`);
    const bankTitle = bankName || method || 'Bank Transfer';
    viaText = parts.length ? `${bankTitle} (${parts.join(' • ')})` : bankTitle;
  } else if (method) {
    viaText = ref ? `${method} (Ref: ${ref})` : method;
  } else if (mobileMoneyDetails) {
    viaText = mobileMoneyDetails;
  } else {
    viaText = 'Recorded Payment';
  }

  return {
    bankName,
    accountName,
    accountNumber,
    branchOrSwift,
    mobileMoneyDetails,
    hasBankGrid,
    fallbackInstructions: resolvePaymentInstructions(invoice, org),
    settlementMessage: `Paid in full via ${viaText}. No further payment is required.`,
  };
}

function HandStampedSignatoryBlock({
  headerText,
  headerClassName = 'text-[10px] font-bold text-[#64748B] tracking-wide',
  signatureSrc,
  signatoryName,
  signatoryTitle,
  footerCaption,
  primaryColor,
  lineClassName = 'bg-[#334155]',
  align = 'center',
  seed,
  showItalicNameWhenNoImage = false,
}) {
  const isRight = align === 'right';
  const isCenter = align === 'center';
  const hasStamp = Boolean(signatureSrc);
  const angle = getDeterministicStampAngleDeg(seed);

  return (
    <div
      className={
        isCenter ? 'text-center' : isRight ? 'text-right' : 'text-left'
      }
    >
      {headerText && <div className={headerClassName}>{headerText}</div>}
      <div
        className={`relative overflow-visible mt-1 flex flex-col ${
          isCenter
            ? 'items-center'
            : isRight
            ? 'items-end'
            : 'items-start'
        }`}
      >
        {hasStamp ? (
          <div className={isCenter ? 'h-[94px] w-full' : 'h-[76px] w-full'} />
        ) : showItalicNameWhenNoImage && signatoryName ? (
          <div className="mt-2 mb-1 min-h-[28px] italic font-bold text-[15px] text-[#1E293B]">
            {signatoryName}
          </div>
        ) : (
          <div className="h-[34px] w-full" />
        )}

        <div
          className={`h-[1px] ${lineClassName} ${
            isCenter
              ? 'w-52 max-w-full mx-auto'
              : isRight
              ? 'w-36 ml-auto'
              : 'w-full'
          }`}
        />

        {signatoryName && !(showItalicNameWhenNoImage && !hasStamp) && (
          <div
            className="text-[11px] font-extrabold mt-1.5"
            style={{ color: primaryColor }}
          >
            {signatoryName}
          </div>
        )}
        <div className="text-[10.5px] font-semibold text-[#334155] mt-1">
          {footerCaption || signatoryTitle}
        </div>

        {hasStamp && (
          <img
            src={signatureSrc}
            alt="Official Business Stamp"
            className={`pointer-events-none absolute -top-1 max-h-[104px] max-w-[152px] object-contain opacity-[0.88] mix-blend-multiply ${
              isCenter
                ? 'left-1/2'
                : isRight
                ? 'right-1'
                : 'left-1'
            }`}
            style={{
              transform: isCenter
                ? `translateX(-50%) rotate(${angle.toFixed(2)}deg)`
                : `rotate(${angle.toFixed(2)}deg)`,
            }}
          />
        )}
      </div>
    </div>
  );
}

function StatusPillBadge({ statusUpper }) {
  if (statusUpper === 'PAID') {
    return (
      <span className="px-2.5 py-0.5 rounded-[5px] text-[9.5px] font-extrabold uppercase tracking-wider bg-[#DCFCE7] text-[#15803D] border border-[#4ADE80]">
        PAID
      </span>
    );
  }
  if (statusUpper === 'PARTIALLY PAID') {
    return (
      <span className="px-2.5 py-0.5 rounded-[5px] text-[9.5px] font-extrabold uppercase tracking-wider bg-[#F1F5F9] text-[#0D9488] border border-[#0D9488]">
        PARTIAL
      </span>
    );
  }
  if (statusUpper === 'CANCELLED') {
    return (
      <span className="px-2.5 py-0.5 rounded-[5px] text-[9.5px] font-extrabold uppercase tracking-wider bg-[#F1F5F9] text-[#64748B] border border-[#CBD5E1]">
        VOID
      </span>
    );
  }
  return (
    <span className="px-2.5 py-0.5 rounded-[5px] text-[9.5px] font-extrabold uppercase tracking-wider bg-[#FEF3C7] text-[#B45309] border border-[#F59E0B]">
      UNPAID
    </span>
  );
}

function CorporateItemsTable({ lines, currency, primaryColor, darkHeader = true }) {
  return (
    <div className="border border-[#E2E8F0] rounded-[8px] overflow-hidden">
      <table className="w-full text-left border-collapse">
        <thead>
          <tr
            className={`text-[9.5px] font-extrabold uppercase tracking-wider ${
              darkHeader ? 'text-white' : 'text-[#0F172A] bg-[#F8FAFC]'
            }`}
            style={darkHeader ? { backgroundColor: primaryColor } : undefined}
          >
            <th className="py-2.5 px-3 w-8">#</th>
            <th className="py-2.5 px-3">ITEM DESCRIPTION</th>
            <th className="py-2.5 px-2.5 text-center">UNIT</th>
            <th className="py-2.5 px-2.5 text-right">QTY</th>
            <th className="py-2.5 px-3 text-right">UNIT PRICE ({currency})</th>
            <th className="py-2.5 px-3 text-right">LINE TOTAL ({currency})</th>
          </tr>
        </thead>
        <tbody className="divide-y divide-[#E2E8F0] text-[12px]">
          {lines.length === 0 ? (
            <tr>
              <td colSpan={6} className="py-6 text-center text-[#64748B]">
                No line items recorded on this invoice.
              </td>
            </tr>
          ) : (
            lines.map((line, idx) => {
              const split = splitLineDescription(line.description);
              return (
                <tr
                  key={line.id || idx}
                  className={idx % 2 === 1 ? 'bg-[#F8FAFC]' : 'bg-white'}
                >
                  <td className="py-2.5 px-3 font-semibold text-[#64748B]">
                    {idx + 1}
                  </td>
                  <td className="py-2.5 px-3">
                    <div className="font-bold text-[#0F172A]">{split.title}</div>
                    {split.subtitle && (
                      <div className="text-[10.5px] text-[#64748B] mt-0.5">
                        {split.subtitle}
                      </div>
                    )}
                    {Number(line.discountAmount || 0) > 0 && (
                      <div className="text-[10.5px] text-[#B45309] font-normal mt-0.5">
                        Discount: -{formatTwoDecimals(line.discountAmount)}
                      </div>
                    )}
                  </td>
                  <td className="py-2.5 px-2.5 text-center text-[#334155] text-[11.5px]">
                    {line.unitOfMeasure || 'Pcs'}
                  </td>
                  <td className="py-2.5 px-2.5 text-right tabular-nums text-[#334155]">
                    {formatTwoDecimals(line.quantity)}
                  </td>
                  <td className="py-2.5 px-3 text-right tabular-nums text-[#334155]">
                    {formatTwoDecimals(line.unitPrice)}
                  </td>
                  <td className="py-2.5 px-3 text-right tabular-nums font-bold text-[#0F172A]">
                    {formatTwoDecimals(line.lineTotal)}
                  </td>
                </tr>
              );
            })
          )}
        </tbody>
      </table>
    </div>
  );
}

function RightAlignedSummaryCard({
  subtotal,
  discount,
  total,
  amountPaid,
  balanceDue,
  currency,
  isPaid,
}) {
  const isSettled = isPaid || balanceDue <= 0.005;
  return (
    <div className="flex justify-end print-avoid-break">
      <div className="w-full max-w-[300px] bg-white border border-[#E2E8F0] rounded-[8px] overflow-hidden text-[12px]">
        <div className="p-3.5 space-y-1.5">
          <div className="flex justify-between text-[#475569]">
            <span>Subtotal</span>
            <span className="font-semibold tabular-nums text-[#0F172A]">
              {currency} {formatTwoDecimals(subtotal)}
            </span>
          </div>
          {discount > 0 && (
            <div className="flex justify-between text-[#B45309]">
              <span>Discount</span>
              <span className="font-semibold tabular-nums">
                - {currency} {formatTwoDecimals(discount)}
              </span>
            </div>
          )}
          <div className="flex justify-between text-[13px] font-extrabold pt-2 border-t border-[#E2E8F0] text-[#0F172A]">
            <span>Total Amount</span>
            <span className="tabular-nums">
              {currency} {formatTwoDecimals(total)}
            </span>
          </div>
          <div
            className={`flex justify-between text-[12px] ${
              amountPaid > 0 ? 'text-[#15803D] font-bold' : 'text-[#475569]'
            }`}
          >
            <span>Amount Paid</span>
            <span className="tabular-nums">
              {amountPaid > 0
                ? `- ${currency} ${formatTwoDecimals(amountPaid)}`
                : `${currency} ${formatTwoDecimals(0)}`}
            </span>
          </div>
        </div>
        <div
          className="px-3.5 py-2.5 flex justify-between items-center text-white text-[13px] font-black"
          style={{ backgroundColor: isSettled ? '#0F172A' : '#B45309' }}
        >
          <span>Balance Due</span>
          <span className="tabular-nums">
            {currency} {formatTwoDecimals(balanceDue < 0 ? 0 : balanceDue)}
          </span>
        </div>
      </div>
    </div>
  );
}

function LowerPaymentAndStampSplit({
  invoice,
  invoiceNumber,
  paymentDisplay,
  notesAndTerms,
  currency,
  isPaid,
  signatureSrc,
  signatoryName,
  signatoryTitle,
  primaryColor,
}) {
  const payments = Array.isArray(invoice?.payments) ? invoice.payments : [];
  const effectiveNotes =
    notesAndTerms ||
    `Thank you for your business. Please quote Invoice #${invoiceNumber} as your payment reference for all inquiries or remittances.`;

  return (
    <div className="grid grid-cols-12 gap-5 items-end pt-1 print-avoid-break">
      <div className="col-span-7 space-y-2.5">
        {payments.length > 0 && (
          <div>
            <div className="text-[9.5px] font-extrabold uppercase tracking-wider text-[#64748B] mb-1.5">
              PAYMENT HISTORY / RECEIPTS
            </div>
            <div className="border border-[#E2E8F0] rounded-[6px] overflow-hidden">
              <table className="w-full text-left border-collapse text-[11px]">
                <thead>
                  <tr className="bg-[#F1F5F9] text-[#334155] font-bold border-b border-[#E2E8F0]">
                    <th className="py-1.5 px-2.5">Date</th>
                    <th className="py-1.5 px-2.5">Method</th>
                    <th className="py-1.5 px-2.5">Reference</th>
                    <th className="py-1.5 px-2.5 text-right">
                      Amount ({currency})
                    </th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-[#E2E8F0]">
                  {payments.map((p, idx) => (
                    <tr key={p.id || idx}>
                      <td className="py-2 px-2.5 text-[#334155]">
                        {formatPaymentTimestamp(p.paidAtUtc || p.paidAt)}
                      </td>
                      <td className="py-2 px-2.5 font-semibold text-[#0F172A]">
                        {p.method || p.paymentMethod || 'Payment'}
                      </td>
                      <td className="py-2 px-2.5 text-[#64748B]">
                        {p.reference || '—'}
                      </td>
                      <td className="py-2 px-2.5 text-right font-bold tabular-nums text-[#0F172A]">
                        {formatTwoDecimals(p.amount)}
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </div>
        )}

        <div>
          <div className="text-[9.5px] font-extrabold uppercase tracking-wider text-[#64748B]">
            TERMS & NOTES
          </div>
          <div className="text-[11px] text-[#334155] whitespace-pre-line mt-1 leading-relaxed">
            {effectiveNotes}
          </div>
        </div>

        {isPaid ? (
          <div className="p-3 bg-[#F0FDF4] border border-[#86EFAC] rounded-[8px]">
            <div className="text-[11px] font-extrabold text-[#15803D] flex items-center gap-1.5">
              <span>✓</span>
              <span>Settlement Confirmation</span>
            </div>
            <div className="text-[10.5px] text-[#166534] mt-1 leading-relaxed">
              {paymentDisplay.settlementMessage}
            </div>
          </div>
        ) : (
          <div className="p-3 bg-[#FFFBEB] border border-[#FDE68A] rounded-[8px]">
            <div className="text-[9.5px] font-extrabold uppercase tracking-wider text-[#B45309]">
              PAYMENT INSTRUCTIONS (BANK TRANSFER)
            </div>
            {paymentDisplay.hasBankGrid ? (
              <div className="grid grid-cols-2 gap-x-4 gap-y-1 mt-1.5 text-[11px] text-[#78350F]">
                {paymentDisplay.bankName && (
                  <div>
                    Bank Name:{' '}
                    <strong className="text-[#451A03]">
                      {paymentDisplay.bankName}
                    </strong>
                  </div>
                )}
                {paymentDisplay.accountName && (
                  <div>
                    Account Name:{' '}
                    <strong className="text-[#451A03]">
                      {paymentDisplay.accountName}
                    </strong>
                  </div>
                )}
                {paymentDisplay.accountNumber && (
                  <div>
                    Account No:{' '}
                    <strong className="text-[#451A03]">
                      {paymentDisplay.accountNumber}
                    </strong>
                  </div>
                )}
                {paymentDisplay.mobileMoneyDetails && (
                  <div className="col-span-2">
                    Mobile Money:{' '}
                    <strong className="text-[#451A03]">
                      {paymentDisplay.mobileMoneyDetails}
                    </strong>
                  </div>
                )}
              </div>
            ) : (
              <div className="text-[11px] text-[#78350F] whitespace-pre-line mt-1.5 leading-relaxed">
                {paymentDisplay.fallbackInstructions}
              </div>
            )}
            <div className="text-[10.5px] font-bold text-[#92400E] mt-1.5">
              Please quote Invoice #{invoiceNumber} when making payment.
            </div>
          </div>
        )}
      </div>

      <div className="col-span-5 flex justify-center">
        <div className="w-full max-w-[230px]">
          <HandStampedSignatoryBlock
            signatureSrc={signatureSrc}
            signatoryName={signatoryName}
            signatoryTitle={signatoryTitle}
            footerCaption={signatoryTitle}
            primaryColor={primaryColor}
            lineClassName="bg-[#334155]"
            align="center"
            seed={invoiceNumber}
          />
        </div>
      </div>
    </div>
  );
}

function DashedVerificationFooter({ qrImageSrc, invoiceNumber }) {
  return (
    <div className="pt-2.5 border-t border-dashed border-[#CBD5E1] flex items-center justify-between gap-4 print-avoid-break">
      <div className="flex items-center gap-3">
        <img
          src={qrImageSrc}
          alt="Verify Document QR"
          className="w-11 h-11 border border-[#E2E8F0] rounded-[5px] p-0.5 bg-white"
        />
        <div className="text-[10px] leading-tight">
          <div className="font-extrabold text-[#0F172A]">
            Scan to verify document
          </div>
          <div className="text-[#64748B] mt-0.5 font-mono text-[9.5px]">
            ID: {invoiceNumber} • Digitally verified receipt
          </div>
        </div>
      </div>
      <div className="text-[10px] text-[#94A3B8] text-right">
        Generated by Jolinx Business OS
      </div>
    </div>
  );
}

export function formatMoney(amount, currency = 'TZS') {
  const num = Number(amount || 0);
  return `${currency} ${num.toLocaleString(undefined, {
    minimumFractionDigits: 0,
    maximumFractionDigits: 2,
  })}`;
}

export function formatNum(amount) {
  const num = Number(amount || 0);
  return num.toLocaleString(undefined, {
    minimumFractionDigits: 0,
    maximumFractionDigits: 2,
  });
}

export function formatDate(dateVal) {
  if (!dateVal) return '—';
  const d = new Date(dateVal);
  if (Number.isNaN(d.getTime())) return String(dateVal);
  return d.toLocaleDateString('en-GB', {
    day: '2-digit',
    month: 'short',
    year: 'numeric',
  });
}

export default function PhoneInvoicePreviewCanvas({
  invoice,
  organization,
  themePrimaryHex = '#0F172A',
  themeSecondaryHex = '#0D9488',
  layoutStyle = 'executive', // 'executive' | 'ribbon' | 'classic' | '80mm'
  printContainerRef,
}) {
  if (!invoice) return null;

  const org = organization || {};
  const primaryColor = themePrimaryHex || '#0F172A';
  const secondaryColor =
    themeSecondaryHex && themeSecondaryHex !== '#64748B'
      ? themeSecondaryHex
      : '#0D9488';

  const currency = invoice.currency || org.currency || 'TZS';
  const invoiceNumber =
    invoice.number || invoice.invoiceNumber || invoice.id?.slice(0, 8) || 'INV-0001';
  const docTitle = (invoice.documentTitle || 'INVOICE').toUpperCase();
  const logoSrc = resolveLogoSrc(org.logoBase64);
  const signatureSrc = resolveLogoSrc(
    org.signatureBase64 ||
      invoice.signatureBase64 ||
      org.stampUrl ||
      (org.stampKey
        ? `/api/v1/organization/stamp?k=${encodeURIComponent(org.stampKey)}`
        : null)
  );
  const paymentDisplay = resolveStructuredPayment(invoice, org);
  const paymentInstructions = paymentDisplay.fallbackInstructions;
  const notesAndTerms =
    (invoice.notes && invoice.notes.trim()) ||
    (org.invoiceTerms && org.invoiceTerms.trim()) ||
    '';
  const signatoryName =
    (invoice.authorizedSignatoryName && invoice.authorizedSignatoryName.trim()) ||
    (org.authorizedSignatoryName && org.authorizedSignatoryName.trim()) ||
    '';
  const rawTitle =
    (invoice.authorizedSignatoryTitle && invoice.authorizedSignatoryTitle.trim()) ||
    (org.authorizedSignatoryTitle && org.authorizedSignatoryTitle.trim()) ||
    '';
  const signatoryTitle =
    !rawTitle || rawTitle.toLowerCase() === 'authorized signatory'
      ? 'Authorized Signature & Stamp'
      : rawTitle;

  const lines = invoice.lines || [];
  const subtotal = Number(invoice.subtotal ?? invoice.totalAmount ?? 0);
  const discount = Number(invoice.discountAmount ?? 0);
  const tax = Number(invoice.taxAmount ?? 0);
  const total = Number(invoice.totalAmount ?? subtotal - discount + tax);
  const amountPaid = Number(invoice.amountPaid ?? 0);
  const balanceDue = Number(
    invoice.balanceDue ?? Math.max(0, total - amountPaid)
  );

  const rawStatus = String(invoice.status ?? 'Issued');
  const statusUpper =
    rawStatus === '2' || rawStatus.toLowerCase() === 'paid'
      ? 'PAID'
      : rawStatus === '1' || rawStatus.toLowerCase() === 'partiallypaid'
      ? 'PARTIALLY PAID'
      : rawStatus === '3' ||
        rawStatus.toLowerCase() === 'void' ||
        rawStatus.toLowerCase() === 'cancelled'
      ? 'CANCELLED'
      : 'UNPAID / ISSUED';

  const statusColor =
    statusUpper === 'PAID'
      ? '#15803D'
      : statusUpper === 'CANCELLED'
      ? '#DC2626'
      : secondaryColor;

  const verificationToken =
    invoice.verificationToken ||
    (invoice.id ? String(invoice.id).replace(/-/g, '').slice(0, 16) : 'verified');
  const qrUrl = `https://verify.joberthix.xyz/v/${verificationToken}`;
  const qrImageSrc = `https://api.qrserver.com/v1/create-qr-code/?size=110x110&margin=4&data=${encodeURIComponent(
    qrUrl
  )}`;

  const initials = (org.name || 'JB')
    .split(/\s+/)
    .filter(Boolean)
    .slice(0, 2)
    .map((w) => w[0]?.toUpperCase())
    .join('');

  // ── 80MM THERMAL SLIP LAYOUT ──────────────────────────────────────────
  if (layoutStyle === '80mm') {
    return (
      <div
        ref={printContainerRef}
        className="w-[340px] bg-white shadow-lg border border-[#E2E8F0] rounded-[4px] p-4 font-mono text-[12px] text-[#0F172A]"
      >
        <div
          className="h-1.5 w-full rounded-full mb-3"
          style={{ backgroundColor: primaryColor }}
        />
        {logoSrc && (
          <div className="flex justify-center mb-2">
            <img
              src={logoSrc}
              alt="Logo"
              className="max-h-12 max-w-[160px] object-contain"
            />
          </div>
        )}
        <div className="text-center space-y-0.5">
          <div className="font-bold text-[14px] uppercase">
            {org.name || 'BUSINESS NAME'}
          </div>
          {org.tin && <div className="font-bold text-[11px]">TIN: {org.tin}</div>}
          {org.address && (
            <div className="text-[11px] text-[#475569]">{org.address}</div>
          )}
          {org.phone && (
            <div className="text-[11px] text-[#475569]">Tel: {org.phone}</div>
          )}
        </div>

        <div className="border-t border-dashed border-[#94A3B8] my-2.5" />

        <div className="text-center font-bold text-[13px] mb-1">
          {docTitle} #{invoiceNumber}
        </div>
        <div className="space-y-1 text-[11px]">
          <div className="flex justify-between">
            <span className="text-[#64748B]">ISSUE DATE:</span>
            <span className="font-semibold">{formatDate(invoice.issueDate)}</span>
          </div>
          {invoice.dueDate && (
            <div className="flex justify-between">
              <span className="text-[#64748B]">DUE DATE:</span>
              <span className="font-semibold">{formatDate(invoice.dueDate)}</span>
            </div>
          )}
          <div className="flex justify-between">
            <span className="text-[#64748B]">CUSTOMER:</span>
            <span className="font-bold">
              {invoice.customerName || 'Walk-in Customer'}
            </span>
          </div>
          {invoice.customerPhone && (
            <div className="flex justify-between">
              <span className="text-[#64748B]">CUST TEL:</span>
              <span>{invoice.customerPhone}</span>
            </div>
          )}
          {invoice.customerTin && (
            <div className="flex justify-between">
              <span className="text-[#64748B]">CUST TIN:</span>
              <span>{invoice.customerTin}</span>
            </div>
          )}
        </div>

        <div className="border-t border-dashed border-[#94A3B8] my-2.5" />

        <div className="space-y-2">
          {lines.map((line, idx) => {
            const split = splitLineDescription(line.description);
            return (
              <div key={line.id || idx} className="text-[11px]">
                <div className="font-semibold text-[#0F172A]">
                  {idx + 1}. {split.title}
                </div>
                {split.subtitle && (
                  <div className="text-[10px] text-[#64748B]">
                    {split.subtitle}
                  </div>
                )}
                <div className="flex justify-between text-[#475569]">
                  <span>
                    {formatNum(line.quantity)} {line.unitOfMeasure || 'Pcs'} x{' '}
                    {formatNum(line.unitPrice)}
                  </span>
                  <span className="font-bold text-[#0F172A]">
                    {formatNum(line.lineTotal)}
                  </span>
                </div>
              </div>
            );
          })}
        </div>

        <div className="border-t border-dashed border-[#94A3B8] my-2.5" />

        <div className="space-y-1 text-[11px]">
          <div className="flex justify-between">
            <span className="text-[#64748B]">SUBTOTAL:</span>
            <span>{formatMoney(subtotal, currency)}</span>
          </div>
          {discount > 0 && (
            <div className="flex justify-between text-[#B45309]">
              <span>DISCOUNT:</span>
              <span>- {formatMoney(discount, currency)}</span>
            </div>
          )}
          <div className="flex justify-between text-[13px] font-bold pt-1 border-t border-[#E2E8F0]">
            <span>TOTAL:</span>
            <span>{formatMoney(total, currency)}</span>
          </div>
          {amountPaid > 0 && (
            <div className="flex justify-between text-[#15803D]">
              <span>PAID:</span>
              <span>- {formatMoney(amountPaid, currency)}</span>
            </div>
          )}
          <div className="flex justify-between font-bold">
            <span>BALANCE DUE:</span>
            <span>{formatMoney(balanceDue, currency)}</span>
          </div>
        </div>

        <div className="border-t border-dashed border-[#94A3B8] my-2.5" />

        <div className="text-[10px] whitespace-pre-line text-[#334155] mb-2">
          <div className="font-bold text-[#0F172A] mb-0.5">PAYMENT DETAILS:</div>
          {paymentInstructions}
        </div>

        {signatureSrc && (
          <div className="my-2 px-4">
            <HandStampedSignatoryBlock
              signatureSrc={signatureSrc}
              signatoryName=""
              signatoryTitle={signatoryTitle}
              primaryColor="#0F172A"
              lineClassName="bg-[#334155]"
              align="center"
              seed={invoiceNumber}
            />
          </div>
        )}

        <div className="flex flex-col items-center pt-2 border-t border-dashed border-[#94A3B8]">
          <img
            src={qrImageSrc}
            alt="Verify QR"
            className="w-20 h-20 object-contain mb-1"
          />
          <div className="text-[9px] text-[#64748B]">
            Verify: {verificationToken}
          </div>
        </div>
      </div>
    );
  }

  // ── MODERN RIBBON A4 LAYOUT ───────────────────────────────────────────
  if (layoutStyle === 'ribbon') {
    return (
      <div
        ref={printContainerRef}
        className="print-invoice-card w-full max-w-[820px] bg-white shadow-lg border border-[#E2E8F0] rounded-[12px] p-6 text-[#1E293B] font-sans"
      >
        {/* Top Row: Logo + Business Name (Left) | Invoice # (Right) */}
        <div className="flex items-start justify-between gap-6">
          <div>
            {logoSrc ? (
              <img
                src={logoSrc}
                alt="Logo"
                className="max-h-[82px] max-w-[185px] object-contain mb-2"
              />
            ) : (
              <div
                className="w-16 h-16 rounded-[12px] flex items-center justify-center text-white font-black text-[19px] mb-2"
                style={{ backgroundColor: primaryColor }}
              >
                {initials}
              </div>
            )}
            <div className="text-[19px] font-black text-[#1E293B] leading-tight">
              {org.name || 'Your Business Name'}
            </div>
            {org.tin && (
              <div className="text-[11px] font-semibold text-[#64748B] mt-0.5">
                TIN: {org.tin}
              </div>
            )}
          </div>

          <div className="text-right">
            <div className="text-[18px] font-semibold text-[#1E293B]">
              Invoice #{invoiceNumber}
            </div>
            <div className="text-[11px] text-[#64748B]">{docTitle}</div>
            <div className="mt-2 inline-block">
              <StatusPillBadge statusUpper={statusUpper} />
            </div>
          </div>
        </div>

        {/* Second Row: BILL TO (Left) | Dates & Ref (Right) */}
        <div className="grid grid-cols-12 gap-4 mt-6">
          <div className="col-span-7">
            <div className="text-[10px] font-extrabold uppercase tracking-wider text-[#1E293B]">
              BILL TO
            </div>
            <div className="text-[14px] font-bold text-[#1E293B] mt-1">
              {invoice.customerName || 'Walk-in Customer'}
            </div>
            {invoice.customerAttention && (
              <div className="text-[11.5px] text-[#334155]">
                Attn: {invoice.customerAttention}
              </div>
            )}
            {invoice.customerAddress && (
              <div className="text-[11.5px] text-[#334155]">
                {invoice.customerAddress}
              </div>
            )}
            {invoice.customerPhone && (
              <div className="text-[11.5px] text-[#334155]">
                {invoice.customerPhone}
              </div>
            )}
            {invoice.customerEmail && (
              <div className="text-[11.5px] text-[#334155]">
                {invoice.customerEmail}
              </div>
            )}
            {invoice.customerTin && (
              <div className="text-[11.5px] font-semibold text-[#334155]">
                TIN: {invoice.customerTin}
              </div>
            )}
          </div>

          <div className="col-span-5 text-right space-y-1 text-[12px]">
            <div>
              <span className="text-[#64748B] mr-2">Issue date:</span>
              <span className="font-semibold text-[#1E293B]">
                {formatDate(invoice.issueDate)}
              </span>
            </div>
            <div>
              <span className="text-[#64748B] mr-2">Due date:</span>
              <span className="font-semibold text-[#1E293B]">
                {formatDate(invoice.dueDate || invoice.issueDate)}
              </span>
            </div>
            <div>
              <span className="text-[#64748B] mr-2">Reference:</span>
              <span className="font-semibold text-[#1E293B]">
                {invoice.referenceNumber || invoiceNumber}
              </span>
            </div>
          </div>
        </div>

        {/* Third Row: 4-Column Highlight Ribbon */}
        <div className="grid grid-cols-12 mt-5 rounded-[4px] overflow-hidden text-white">
          <div
            className="col-span-3 px-3 py-2.5 border-r border-white/30"
            style={{ backgroundColor: primaryColor }}
          >
            <div className="text-[10px] text-white/80">Invoice No.</div>
            <div className="text-[12.5px] font-extrabold mt-0.5">
              {invoiceNumber}
            </div>
          </div>
          <div
            className="col-span-3 px-3 py-2.5 border-r border-white/30"
            style={{ backgroundColor: primaryColor }}
          >
            <div className="text-[10px] text-white/80">Issue date</div>
            <div className="text-[12.5px] font-extrabold mt-0.5">
              {formatDate(invoice.issueDate)}
            </div>
          </div>
          <div
            className="col-span-3 px-3 py-2.5 border-r border-white/30"
            style={{ backgroundColor: primaryColor }}
          >
            <div className="text-[10px] text-white/80">Due date</div>
            <div className="text-[12.5px] font-extrabold mt-0.5">
              {invoice.dueDate ? formatDate(invoice.dueDate) : '—'}
            </div>
          </div>
          <div
            className="col-span-3 px-3 py-2.5"
            style={{ backgroundColor: secondaryColor }}
          >
            <div className="text-[10px] text-white/90">
              Total due ({currency})
            </div>
            <div className="text-[14px] font-black mt-0.5">
              {formatNum(balanceDue > 0 ? balanceDue : total)}
            </div>
          </div>
        </div>

        {/* Fourth Row: 6-Column Corporate Items Table */}
        <div className="mt-5">
          <CorporateItemsTable
            lines={lines}
            currency={currency}
            primaryColor={primaryColor}
            darkHeader={false}
          />
        </div>

        {/* Totals Section */}
        <div className="mt-4">
          <RightAlignedSummaryCard
            subtotal={subtotal}
            discount={discount}
            total={total}
            amountPaid={amountPaid}
            balanceDue={balanceDue}
            currency={currency}
            isPaid={statusUpper === 'PAID'}
          />
        </div>

        {/* Lower 2-Column Split & Verification Strip */}
        <div className="mt-4">
          <LowerPaymentAndStampSplit
            invoice={invoice}
            invoiceNumber={invoiceNumber}
            paymentDisplay={paymentDisplay}
            notesAndTerms={notesAndTerms}
            currency={currency}
            isPaid={statusUpper === 'PAID'}
            signatureSrc={signatureSrc}
            signatoryName={signatoryName}
            signatoryTitle={signatoryTitle}
            primaryColor={primaryColor}
          />
        </div>

        <div className="mt-5">
          <DashedVerificationFooter
            qrImageSrc={qrImageSrc}
            invoiceNumber={invoiceNumber}
          />
        </div>

        {/* Bottom Contact Footer */}
        <div className="mt-6 pt-3 border-t border-[#334155] flex flex-wrap items-center justify-between gap-2 text-[10.5px] text-[#475569]">
          <div>
            {[org.name, org.address].filter(Boolean).join(' • ')}
          </div>
          <div className="flex items-center gap-4">
            {org.phone && <span>Tel: {org.phone}</span>}
            {org.email && <span>{org.email}</span>}
          </div>
        </div>
      </div>
    );
  }

  // ── DEFAULT: EXECUTIVE CORPORATE A4 LAYOUT (Matches Jolinx Unpaid & Paid Standard) ──
  return (
    <div
      ref={printContainerRef}
      className="print-invoice-card w-full max-w-[820px] bg-white shadow-lg border border-[#E2E8F0] rounded-[12px] overflow-hidden text-[#0F172A] font-sans"
    >
      <div className="p-6 space-y-3.5">
        {/* 1. Clean Seller Identity + INVOICE [STATUS] & Right Metadata */}
        <div className="flex items-start justify-between gap-6 pb-3 border-b border-[#E2E8F0]">
          <div className="flex items-start gap-3.5">
            {logoSrc ? (
              <img
                src={logoSrc}
                alt="Business Logo"
                className="max-h-[82px] max-w-[185px] object-contain rounded-[8px]"
              />
            ) : (
              <div
                className="w-16 h-16 rounded-[12px] flex items-center justify-center text-white font-black text-[19px] shrink-0"
                style={{ backgroundColor: primaryColor }}
              >
                {initials}
              </div>
            )}

            <div>
              <div
                className="text-[16px] font-black uppercase tracking-tight"
                style={{ color: primaryColor }}
              >
                {org.name || 'YOUR BUSINESS NAME'}
              </div>
              {org.address && (
                <div className="text-[11px] text-[#64748B] mt-0.5">
                  {org.address}
                </div>
              )}
              {(org.phone || org.email) && (
                <div className="text-[11px] text-[#64748B] mt-0.5">
                  {[org.phone ? `Tel: ${org.phone}` : null, org.email]
                    .filter(Boolean)
                    .join(' • ')}
                </div>
              )}
              {org.tin && (
                <div className="text-[11px] font-semibold text-[#334155] mt-0.5">
                  TIN: {org.tin}
                </div>
              )}
            </div>
          </div>

          <div className="text-right shrink-0">
            <div className="flex items-center justify-end gap-2">
              <span
                className="text-[22px] font-black uppercase tracking-tight leading-none"
                style={{ color: primaryColor }}
              >
                {docTitle}
              </span>
              <StatusPillBadge statusUpper={statusUpper} />
            </div>
            <div className="mt-2.5 space-y-0.5 text-[11px]">
              <div className="flex justify-end gap-3">
                <span className="text-[#64748B]">Invoice No:</span>
                <span className="font-bold text-[#0F172A] min-w-[110px]">
                  #{invoiceNumber}
                </span>
              </div>
              <div className="flex justify-end gap-3">
                <span className="text-[#64748B]">Issue Date:</span>
                <span className="font-semibold text-[#0F172A] min-w-[110px]">
                  {formatDate(invoice.issueDate)}
                </span>
              </div>
              {invoice.dueDate && (
                <div className="flex justify-end gap-3">
                  <span className="text-[#64748B]">Due Date:</span>
                  <span className="font-semibold text-[#0F172A] min-w-[110px]">
                    {formatDate(invoice.dueDate)}
                  </span>
                </div>
              )}
              {invoice.paymentTerms && (
                <div className="flex justify-end gap-3">
                  <span className="text-[#64748B]">Terms:</span>
                  <span className="font-bold text-[#0F172A] min-w-[110px]">
                    {invoice.paymentTerms}
                  </span>
                </div>
              )}
            </div>
          </div>
        </div>

        {/* 2. Bill To Box + Billing Currency Pill */}
        <div
          className="p-3.5 bg-[#F8FAFC] border border-[#E2E8F0] rounded-[8px] flex items-center justify-between gap-4"
          style={{ borderLeftWidth: '4px', borderLeftColor: primaryColor }}
        >
          <div>
            <div className="text-[9.5px] font-extrabold uppercase tracking-wider text-[#64748B]">
              BILL TO (RECEIVER)
            </div>
            <div
              className="text-[15px] font-extrabold mt-0.5"
              style={{ color: primaryColor }}
            >
              {invoice.customerName || 'Walk-in Customer'}
            </div>
            {(invoice.customerAttention || invoice.customerAddress) && (
              <div className="text-[11.5px] text-[#334155] mt-0.5">
                {[
                  invoice.customerAttention
                    ? `Attn: ${invoice.customerAttention}`
                    : null,
                  invoice.customerAddress,
                ]
                  .filter(Boolean)
                  .join(' • ')}
              </div>
            )}
            {(invoice.customerPhone ||
              invoice.customerEmail ||
              invoice.customerTin) && (
              <div className="flex flex-wrap items-center gap-4 mt-1 text-[11px] text-[#334155]">
                {invoice.customerPhone && (
                  <span className="font-semibold">
                    Tel: {invoice.customerPhone}
                  </span>
                )}
                {invoice.customerEmail && (
                  <span>{invoice.customerEmail}</span>
                )}
                {invoice.customerTin && (
                  <span className="font-bold" style={{ color: secondaryColor }}>
                    TIN: {invoice.customerTin}
                  </span>
                )}
              </div>
            )}
          </div>

          <div className="text-right shrink-0">
            <div className="text-[8.5px] font-bold uppercase tracking-wider text-[#64748B]">
              BILLING CURRENCY
            </div>
            <div className="mt-1 inline-block px-2.5 py-1 bg-white border border-[#E2E8F0] rounded-[6px] text-[11px] font-extrabold text-[#0F172A]">
              {formatBillingCurrencyPill(currency)}
            </div>
          </div>
        </div>

        {/* 3. Itemised 6-Column Table */}
        <CorporateItemsTable
          lines={lines}
          currency={currency}
          primaryColor={primaryColor}
        />

        {/* 4. Compact Right-Aligned Summary Card */}
        <RightAlignedSummaryCard
          subtotal={subtotal}
          discount={discount}
          total={total}
          amountPaid={amountPaid}
          balanceDue={balanceDue}
          currency={currency}
          isPaid={statusUpper === 'PAID'}
        />

        {/* 5. 2-Column Split: Payment / History / Settlement (Left) & Centered Floating Stamp (Right) */}
        <LowerPaymentAndStampSplit
          invoice={invoice}
          invoiceNumber={invoiceNumber}
          paymentDisplay={paymentDisplay}
          notesAndTerms={notesAndTerms}
          currency={currency}
          isPaid={statusUpper === 'PAID'}
          signatureSrc={signatureSrc}
          signatoryName={signatoryName}
          signatoryTitle={signatoryTitle}
          primaryColor={primaryColor}
        />

        {/* 6. Dashed Bottom Verification Footer */}
        <DashedVerificationFooter
          qrImageSrc={qrImageSrc}
          invoiceNumber={invoiceNumber}
        />
      </div>
    </div>
  );
}
