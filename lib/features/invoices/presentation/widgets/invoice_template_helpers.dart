import 'package:intl/intl.dart';

import '../../../../shared/format/currency_registry.dart';
import '../../../settings/data/organization_repository.dart';
import '../../domain/invoice.dart';

/// Parsed title and optional secondary description for a single invoice line.
class InvoiceLineDisplayText {
  const InvoiceLineDisplayText({
    required this.title,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
}

/// Structured payment account details used for both Unpaid Bank Transfer
/// instructions and Paid Settlement Confirmation banners.
class StructuredPaymentDisplay {
  const StructuredPaymentDisplay({
    this.bankName,
    this.accountName,
    this.accountNumber,
    this.branchOrSwift,
    this.mobileMoneyDetails,
    required this.fallbackInstructions,
  });

  final String? bankName;
  final String? accountName;
  final String? accountNumber;
  final String? branchOrSwift;
  final String? mobileMoneyDetails;
  final String fallbackInstructions;

  bool get hasBankGrid =>
      (bankName != null && bankName!.trim().isNotEmpty) ||
      (accountName != null && accountName!.trim().isNotEmpty) ||
      (accountNumber != null && accountNumber!.trim().isNotEmpty);

  /// Formats the green Paid Settlement Confirmation copy cleanly from recorded
  /// payment records and organization bank/mobile details.
  String settlementConfirmationMessage(
    CustomerInvoice invoice, {
    required bool isSwahili,
    String separator = ' • ',
  }) {
    final latestPayment =
        invoice.payments.isNotEmpty ? invoice.payments.last : null;
    final method = (latestPayment?.method ?? invoice.paymentMethod ?? '').trim();
    final ref =
        (latestPayment?.reference ?? invoice.paymentReference ?? '').trim();
    final methodLower = method.toLowerCase();

    final isBankMethod = methodLower.isEmpty ||
        methodLower.contains('bank') ||
        methodLower.contains('transfer') ||
        methodLower.contains('benki') ||
        (bankName != null &&
            bankName!.trim().isNotEmpty &&
            methodLower.contains(bankName!.trim().toLowerCase()));

    String viaText;
    if (hasBankGrid && isBankMethod) {
      final parts = <String>[];
      if (accountName != null && accountName!.trim().isNotEmpty) {
        parts.add(
          '${isSwahili ? "Akaunti" : "Account"}: ${accountName!.trim()}',
        );
      }
      if (accountNumber != null && accountNumber!.trim().isNotEmpty) {
        parts.add(
          '${isSwahili ? "Na." : "No"}: ${accountNumber!.trim()}',
        );
      }
      final bankTitle = (bankName != null && bankName!.trim().isNotEmpty)
          ? bankName!.trim()
          : (method.isNotEmpty ? method : 'Bank Transfer');
      viaText =
          parts.isEmpty ? bankTitle : '$bankTitle (${parts.join(separator)})';
    } else if (method.isNotEmpty) {
      viaText = ref.isEmpty ? method : '$method (Ref: $ref)';
    } else if (mobileMoneyDetails != null &&
        mobileMoneyDetails!.trim().isNotEmpty) {
      viaText = mobileMoneyDetails!.trim();
    } else {
      viaText = isSwahili ? 'Malipo Rasmi' : 'Recorded Payment';
    }

    return isSwahili
        ? 'Imelipwa kikamilifu kupitia $viaText. Hakuna malipo mengine yanayohitajika.'
        : 'Paid in full via $viaText. No further payment is required.';
  }
}

/// Shared formatting and layout helpers across Flutter A4 previews and native PDFs.
class InvoiceTemplateHelpers {
  InvoiceTemplateHelpers._();

  static final NumberFormat _fixedTwoDecimalFmt =
      NumberFormat('#,##0.00', 'en_US');

  /// Splits multi-line item descriptions into a primary title and subtle subtitle.
  static InvoiceLineDisplayText splitLineDescription(String rawDescription) {
    final parts = rawDescription
        .split(RegExp(r'\r?\n'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList(growable: false);
    if (parts.isEmpty) {
      return const InvoiceLineDisplayText(title: '');
    }
    if (parts.length == 1) {
      return InvoiceLineDisplayText(title: parts.first);
    }
    return InvoiceLineDisplayText(
      title: parts.first,
      subtitle: parts.sublist(1).join(' • '),
    );
  }

  /// Formats a currency pill such as `USD ($)` or `TZS (TSh)`.
  static String formatBillingCurrencyPill(String currencyCode) {
    final code = currencyCode.trim().toUpperCase();
    final info = CurrencyRegistry.byCode[code];
    if (info != null &&
        info.symbol.trim().isNotEmpty &&
        info.symbol.trim().toUpperCase() != code) {
      return '$code (${info.symbol.trim()})';
    }
    return code;
  }

  /// Formats quantity/currency table cells cleanly with two decimals (`1.00`, `6,000.00`).
  static String formatTwoDecimals(double value) =>
      _fixedTwoDecimalFmt.format(value);

  /// Formats `06 Dec 2026, 11:10` for the Payment History table.
  static String formatPaymentTimestamp(DateTime utcOrLocal) =>
      DateFormat('dd MMM yyyy, HH:mm').format(utcOrLocal.toLocal());

  /// Resolves the signatory caption, upgrading legacy placeholder defaults
  /// to `Authorized Signature & Stamp`.
  static String resolveSignatoryCaption(
    String? invoiceTitle,
    String? orgTitle, {
    required bool isSwahili,
  }) {
    final candidate =
        (invoiceTitle != null && invoiceTitle.trim().isNotEmpty)
            ? invoiceTitle.trim()
            : (orgTitle?.trim() ?? '');
    final lower = candidate.toLowerCase();
    if (candidate.isEmpty ||
        lower == 'authorized signatory' ||
        lower == 'sahihi iliyoidhinishwa') {
      return isSwahili
          ? 'Sahihi na Muhuri Rasmi'
          : 'Authorized Signature & Stamp';
    }
    return candidate;
  }

  /// Resolves clean payment details (structured bank fields + fallback text).
  static StructuredPaymentDisplay resolveStructuredPayment(
    CustomerInvoice invoice,
    Organization? org, {
    required bool isSwahili,
  }) {
    String? clean(String? v) =>
        (v == null || v.trim().isEmpty) ? null : v.trim();

    PaymentAccount? firstBank;
    PaymentAccount? firstMobile;
    if (org != null && org.paymentAccounts.isNotEmpty) {
      for (final acc in org.paymentAccounts) {
        if (firstBank == null && acc.type == PaymentAccountType.bank) {
          firstBank = acc;
        }
        if (firstMobile == null && acc.type == PaymentAccountType.mobileMoney) {
          firstMobile = acc;
        }
      }
    }

    final bankName = clean(org?.bankName) ?? clean(firstBank?.name);
    final accountName =
        clean(org?.bankAccountName) ?? clean(firstBank?.accountName);
    final accountNumber =
        clean(org?.bankAccountNumber) ?? clean(firstBank?.accountNumber);
    final branchOrSwift =
        clean(org?.bankBranchOrSwift) ?? clean(firstBank?.branchOrSwift);
    final mobileMoneyDetails = clean(org?.mobileMoneyDetails) ??
        (firstMobile != null
            ? [
                if (firstMobile.name.trim().isNotEmpty) firstMobile.name.trim(),
                if (firstMobile.accountNumber.trim().isNotEmpty)
                  firstMobile.accountNumber.trim(),
                if (firstMobile.accountName != null &&
                    firstMobile.accountName!.trim().isNotEmpty)
                  '(${firstMobile.accountName!.trim()})',
              ].join(' • ')
            : null);

    String fallback;
    if (invoice.paymentInstructions != null &&
        invoice.paymentInstructions!.trim().isNotEmpty) {
      fallback = invoice.paymentInstructions!.trim();
    } else if (org != null && org.paymentAccounts.isNotEmpty) {
      fallback = org.formattedPaymentInstructions;
    } else {
      final lines = <String>[
        if (bankName != null) 'Bank: $bankName',
        if (accountName != null) 'Account Name: $accountName',
        if (accountNumber != null) 'Account No: $accountNumber',
        if (branchOrSwift != null) 'Branch / SWIFT: $branchOrSwift',
        if (mobileMoneyDetails != null) 'Mobile Money: $mobileMoneyDetails',
      ];
      fallback = lines.isNotEmpty
          ? lines.join('\n')
          : (isSwahili
              ? 'Lipa kupitia Benki, Simu (M-Pesa / Tigo Pesa / Airtel Money), au Fedha Taslimu.'
              : 'Payable via Bank Transfer, Mobile Money, or Cash.');
    }

    return StructuredPaymentDisplay(
      bankName: bankName,
      accountName: accountName,
      accountNumber: accountNumber,
      branchOrSwift: branchOrSwift,
      mobileMoneyDetails: mobileMoneyDetails,
      fallbackInstructions: fallback,
    );
  }
}
