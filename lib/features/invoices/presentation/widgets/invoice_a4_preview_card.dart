import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../../core/config/app_config.dart';
import '../../../../shared/format/currency_registry.dart';
import '../../../settings/data/organization_repository.dart';
import '../../application/document_template_controller.dart';
import '../../domain/document_template.dart';
import '../../domain/invoice.dart';
import 'hand_stamped_signatory_block.dart';
import 'invoice_template_helpers.dart';

/// Renders an executive A4 paper visual preview of a [CustomerInvoice]
/// directly inside the mobile or desktop screen so the user can inspect
/// the exact layout that will be exported to PDF / printed on A4.
///
/// Automatically adapts to the tenant's active [TenantDocumentConfiguration]
/// ([InvoiceLayoutStyle.modernRibbon], [InvoiceLayoutStyle.executiveCorporate],
/// [InvoiceLayoutStyle.classicGrid], or [InvoiceLayoutStyle.customLetterhead]),
/// brand colors, logo visibility, uploaded signature/stamp, and letterhead banner.
class InvoiceA4PreviewCard extends ConsumerWidget {
  const InvoiceA4PreviewCard({
    super.key,
    required this.invoice,
    required this.organization,
    required this.isSwahili,
    this.onConfigureBranding,
    this.templateConfig,
  });

  final CustomerInvoice invoice;
  final Organization organization;
  final bool isSwahili;
  final VoidCallback? onConfigureBranding;
  final TenantDocumentConfiguration? templateConfig;

  static const Color _navy = Color(0xFF0F172A);
  static const Color _teal = Color(0xFF0D9488);
  static const Color _slate700 = Color(0xFF334155);
  static const Color _slate500 = Color(0xFF64748B);
  static const Color _slate200 = Color(0xFFE2E8F0);
  static const Color _slate50 = Color(0xFFF8FAFC);

  String get _displayInvoiceNumber =>
      invoice.displayNumber(organization.invoicePrefix);

  Color _parseHex(String? hex, Color fallback) {
    if (hex == null || hex.trim().isEmpty) return fallback;
    final clean = hex.replaceAll('#', '').trim();
    if (clean.length == 6) {
      final parsed = int.tryParse('FF$clean', radix: 16);
      if (parsed != null) return Color(parsed);
    }
    return fallback;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeConfig = templateConfig ??
        ref
            .watch(documentTemplateControllerProvider)
            .currentInvoiceConfiguration;
    final style = activeConfig.layoutStyle;
    final primaryColor = _parseHex(
      activeConfig.themePrimaryHex,
      _parseHex(style.defaultPrimaryHex, _navy),
    );
    final secondaryColor = _parseHex(
      activeConfig.themeSecondaryHex,
      _parseHex(style.defaultSecondaryHex, _teal),
    );
    final showLogo = activeConfig.showLogo;

    final dateFormat = DateFormat('dd MMM yyyy');
    final currency = invoice.currency.trim().isNotEmpty
        ? invoice.currency.trim().toUpperCase()
        : (organization.currency != null &&
                organization.currency!.trim().isNotEmpty
            ? organization.currency!.trim().toUpperCase()
            : 'TZS');
    final numberFormat = CurrencyRegistry.numberFormatFor(currency);

    String fmtMoney(double amount) =>
        CurrencyRegistry.formatAmount(amount, currencyCode: currency);

    final logoBytes =
        showLogo ? _decodeBase64Bytes(organization.logoBase64) : null;
    final signatureBytes = _decodeBase64Bytes(organization.signatureBase64);
    final letterheadBytes =
        _decodeBase64Bytes(organization.letterheadHeaderBase64);
    final paymentDisplay = InvoiceTemplateHelpers.resolveStructuredPayment(
      invoice,
      organization,
      isSwahili: isSwahili,
    );
    final paymentInstructions = paymentDisplay.fallbackInstructions;
    final notesAndTerms = _resolveNotesAndTerms(activeConfig.footerNotes);
    final signatoryName =
        (invoice.authorizedSignatoryName?.trim().isNotEmpty ?? false)
            ? invoice.authorizedSignatoryName!.trim()
            : (organization.authorizedSignatoryName?.trim().isNotEmpty ?? false)
                ? organization.authorizedSignatoryName!.trim()
                : '';
    final signatoryTitle = (invoice.authorizedSignatoryTitle
                ?.trim()
                .isNotEmpty ??
            false)
        ? invoice.authorizedSignatoryTitle!.trim()
        : (organization.authorizedSignatoryTitle?.trim().isNotEmpty ?? false)
            ? organization.authorizedSignatoryTitle!.trim()
            : (isSwahili
                ? 'Sahihi na Muhuri Rasmi'
                : 'Authorized Signature & Stamp');

    final verificationBaseUrl = () {
      try {
        return AppConfig.instance.publicVerificationBaseUrl;
      } catch (_) {
        return 'https://api.jolinx.org/v';
      }
    }();
    final qrData = '$verificationBaseUrl/${invoice.effectiveVerificationToken}';

    switch (style) {
      case InvoiceLayoutStyle.modernRibbon:
        return _buildModernRibbonLayout(
          primaryColor: primaryColor,
          secondaryColor: secondaryColor,
          showLogo: showLogo,
          logoBytes: logoBytes,
          signatureBytes: signatureBytes,
          dateFormat: dateFormat,
          numberFormat: numberFormat,
          currency: currency,
          fmtMoney: fmtMoney,
          paymentDisplay: paymentDisplay,
          paymentInstructions: paymentInstructions,
          notesAndTerms: notesAndTerms,
          signatoryName: signatoryName,
          signatoryTitle: signatoryTitle,
          qrData: qrData,
        );
      case InvoiceLayoutStyle.classicGrid:
        return _buildClassicGridLayout(
          primaryColor: primaryColor,
          secondaryColor: secondaryColor,
          showLogo: showLogo,
          logoBytes: logoBytes,
          signatureBytes: signatureBytes,
          dateFormat: dateFormat,
          numberFormat: numberFormat,
          currency: currency,
          fmtMoney: fmtMoney,
          paymentDisplay: paymentDisplay,
          paymentInstructions: paymentInstructions,
          notesAndTerms: notesAndTerms,
          signatoryName: signatoryName,
          signatoryTitle: signatoryTitle,
          qrData: qrData,
        );
      case InvoiceLayoutStyle.customLetterhead:
        return _buildCustomLetterheadLayout(
          primaryColor: primaryColor,
          secondaryColor: secondaryColor,
          showLogo: showLogo,
          logoBytes: logoBytes,
          signatureBytes: signatureBytes,
          letterheadBytes: letterheadBytes,
          dateFormat: dateFormat,
          numberFormat: numberFormat,
          currency: currency,
          fmtMoney: fmtMoney,
          paymentDisplay: paymentDisplay,
          paymentInstructions: paymentInstructions,
          notesAndTerms: notesAndTerms,
          signatoryName: signatoryName,
          signatoryTitle: signatoryTitle,
          qrData: qrData,
        );
      case InvoiceLayoutStyle.executiveCorporate:
        return _buildExecutiveCorporateLayout(
          primaryColor: primaryColor,
          secondaryColor: secondaryColor,
          showLogo: showLogo,
          logoBytes: logoBytes,
          signatureBytes: signatureBytes,
          dateFormat: dateFormat,
          numberFormat: numberFormat,
          currency: currency,
          fmtMoney: fmtMoney,
          paymentDisplay: paymentDisplay,
          paymentInstructions: paymentInstructions,
          notesAndTerms: notesAndTerms,
          signatoryName: signatoryName,
          signatoryTitle: signatoryTitle,
          qrData: qrData,
        );
    }
  }

  // ══════════════════════════════════════════════════════════════════════════
  // 1. MODERN RIBBON LAYOUT (Matches the uploaded Gold & Charcoal sample)
  // ══════════════════════════════════════════════════════════════════════════
  Widget _buildModernRibbonLayout({
    required Color primaryColor,
    required Color secondaryColor,
    required bool showLogo,
    required Uint8List? logoBytes,
    required Uint8List? signatureBytes,
    required DateFormat dateFormat,
    required NumberFormat numberFormat,
    required String currency,
    required String Function(double) fmtMoney,
    required StructuredPaymentDisplay paymentDisplay,
    required String paymentInstructions,
    required String notesAndTerms,
    required String signatoryName,
    required String signatoryTitle,
    required String qrData,
  }) {
    final isPrimaryLight = primaryColor.computeLuminance() > 0.55;
    final ribbonFg = isPrimaryLight ? const Color(0xFF1E293B) : Colors.white;
    final ribbonLabelFg = isPrimaryLight
        ? const Color(0xFF334155)
        : Colors.white.withValues(alpha: 0.88);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _slate200),
        boxShadow: const [
          BoxShadow(
            color: Color(0x140F172A),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Row: Stacked Logo + Business Name (Left) | "Invoice #2022435" (Right)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                flex: 6,
                child: GestureDetector(
                  onTap: onConfigureBranding,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (showLogo) ...[
                        _buildLogoAvatar(
                          logoBytes,
                          primaryColor,
                          maxWidth: 150,
                          maxHeight: 70,
                        ),
                        const SizedBox(height: 8),
                      ],
                      Text(
                        (organization.name != null &&
                                organization.name!.trim().isNotEmpty)
                            ? organization.name!.trim()
                            : 'Your Business Name',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF1E293B),
                          height: 1.15,
                        ),
                      ),
                      if (organization.taxId != null &&
                          organization.taxId!.trim().isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            'TIN: ${organization.taxId!.trim()}',
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: _slate500,
                            ),
                          ),
                        ),
                      if (organization.vrn != null &&
                          organization.vrn!.trim().isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            'VRN: ${organization.vrn!.trim()}',
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: _slate500,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Flexible(
                flex: 5,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'Invoice $_displayInvoiceNumber',
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF1E293B),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      invoice.documentTitle,
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: _slate500,
                      ),
                    ),
                    const SizedBox(height: 6),
                    _buildStatusBadge(secondaryColor),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 20),

          // Second Row: BILL TO (Left) | Issue date / Due date / Reference (Right)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 6,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isSwahili ? 'KWA MTEJA (BILL TO)' : 'BILL TO',
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF1E293B),
                        letterSpacing: 0.4,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      invoice.customerLabel,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF1E293B),
                      ),
                    ),
                    if (invoice.customerAttention != null &&
                        invoice.customerAttention!.trim().isNotEmpty)
                      Text(
                        'Attn: ${invoice.customerAttention!.trim()}',
                        style: const TextStyle(fontSize: 11, color: _slate700),
                      ),
                    if (invoice.customerAddress != null &&
                        invoice.customerAddress!.trim().isNotEmpty)
                      Text(
                        invoice.customerAddress!.trim(),
                        style: const TextStyle(fontSize: 11, color: _slate700),
                      ),
                    if (invoice.customerPhone != null &&
                        invoice.customerPhone!.trim().isNotEmpty)
                      Text(
                        invoice.customerPhone!.trim(),
                        style: const TextStyle(fontSize: 11, color: _slate700),
                      ),
                    if (invoice.customerEmail != null &&
                        invoice.customerEmail!.trim().isNotEmpty)
                      Text(
                        invoice.customerEmail!.trim(),
                        style: const TextStyle(fontSize: 11, color: _slate700),
                      ),
                    if (invoice.customerTin != null &&
                        invoice.customerTin!.trim().isNotEmpty)
                      Text(
                        'TIN: ${invoice.customerTin!.trim()}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: _slate700,
                        ),
                      ),
                    if (invoice.customerVrn != null &&
                        invoice.customerVrn!.trim().isNotEmpty)
                      Text(
                        'VRN: ${invoice.customerVrn!.trim()}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: _slate700,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 5,
                child: Column(
                  children: [
                    _rightAlignedMetaRow(
                      isSwahili ? 'Tarehe:' : 'Issue date:',
                      dateFormat.format(invoice.issueDate.toLocal()),
                    ),
                    const SizedBox(height: 3),
                    _rightAlignedMetaRow(
                      isSwahili ? 'Mwisho:' : 'Due date:',
                      invoice.dueDate != null
                          ? dateFormat.format(invoice.dueDate!.toLocal())
                          : dateFormat.format(invoice.issueDate.toLocal()),
                    ),
                    const SizedBox(height: 8),
                    _rightAlignedMetaRow(
                      isSwahili ? 'Kumbukumbu:' : 'Reference:',
                      (invoice.referenceNumber != null &&
                              invoice.referenceNumber!.trim().isNotEmpty)
                          ? invoice.referenceNumber!.trim()
                          : _displayInvoiceNumber,
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          // Third Row: 4-Column Colored Highlight Ribbon
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 3,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: primaryColor,
                      border: const Border(
                        right: BorderSide(color: Colors.white, width: 1),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isSwahili ? 'Na. ya Ankara' : 'Invoice No.',
                          style: TextStyle(fontSize: 9.5, color: ribbonLabelFg),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _displayInvoiceNumber,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: ribbonFg,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: primaryColor,
                      border: const Border(
                        right: BorderSide(color: Colors.white, width: 1),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isSwahili ? 'Tarehe' : 'Issue date',
                          style: TextStyle(fontSize: 9.5, color: ribbonLabelFg),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          dateFormat.format(invoice.issueDate.toLocal()),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: ribbonFg,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: primaryColor,
                      border: const Border(
                        right: BorderSide(color: Colors.white, width: 1),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isSwahili ? 'Mwisho' : 'Due date',
                          style: TextStyle(fontSize: 9.5, color: ribbonLabelFg),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          invoice.dueDate != null
                              ? dateFormat.format(invoice.dueDate!.toLocal())
                              : '-',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: ribbonFg,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  flex: 4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 10,
                    ),
                    color: secondaryColor,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isSwahili
                              ? 'Jumla ($currency)'
                              : 'Total due ($currency)',
                          style: TextStyle(
                            fontSize: 9.5,
                            color: Colors.white.withValues(alpha: 0.9),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          numberFormat.format(
                            invoice.balanceDue > 0
                                ? invoice.balanceDue
                                : invoice.totalAmount,
                          ),
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // Fourth Row: Crisp 6-Column Corporate Items Table
          _buildCorporateItemsTable(
            primaryColor: primaryColor,
            currency: currency,
            darkHeader: false,
          ),

          const SizedBox(height: 14),

          // Totals Section (Compact Right-Aligned with Always-Visible Amount Paid & Balance Bar)
          _buildRightAlignedSummaryCard(
            primaryColor: primaryColor,
            fmtMoney: fmtMoney,
            currency: currency,
          ),

          const SizedBox(height: 18),

          // Lower 2-Column Split: Payment / History / Settlement (Left) + Centered Floating Stamp (Right)
          _buildLowerPaymentAndStampSplit(
            paymentDisplay: paymentDisplay,
            paymentInstructions: paymentInstructions,
            notesAndTerms: notesAndTerms,
            currency: currency,
            numberFormat: numberFormat,
            primaryColor: primaryColor,
            signatureBytes: signatureBytes,
            signatoryName: signatoryName,
            signatoryTitle: signatoryTitle,
          ),

          const SizedBox(height: 18),

          _buildDashedVerificationFooter(qrData),

          const SizedBox(height: 12),

          // Pinned Bottom Contact Footer (Phone | Website | Email + Divider + Address)
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 12,
            runSpacing: 4,
            children: [
              if (organization.phone != null &&
                  organization.phone!.trim().isNotEmpty)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.phone, size: 12, color: Color(0xFF1E293B)),
                    const SizedBox(width: 4),
                    Text(
                      organization.phone!.trim(),
                      style: const TextStyle(
                        fontSize: 10,
                        color: Color(0xFF1E293B),
                      ),
                    ),
                  ],
                ),
              if (organization.website != null &&
                  organization.website!.trim().isNotEmpty)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.language,
                      size: 12,
                      color: Color(0xFF1E293B),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      organization.website!.trim(),
                      style: const TextStyle(
                        fontSize: 10,
                        color: Color(0xFF1E293B),
                      ),
                    ),
                  ],
                ),
              if (organization.email != null &&
                  organization.email!.trim().isNotEmpty)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.send_outlined,
                      size: 12,
                      color: Color(0xFF1E293B),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      organization.email!.trim(),
                      style: const TextStyle(
                        fontSize: 10,
                        color: Color(0xFF1E293B),
                      ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 4),
          const Divider(height: 1, thickness: 1, color: Color(0xFF334155)),
          const SizedBox(height: 6),
          Text(
            [
              if (organization.name != null &&
                  organization.name!.trim().isNotEmpty)
                organization.name!.trim(),
              if (organization.address != null &&
                  organization.address!.trim().isNotEmpty)
                organization.address!.trim(),
            ].join(' • '),
            style: const TextStyle(
              fontSize: 9.5,
              color: _slate700,
            ),
          ),
        ],
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  // 2. CLASSIC WHOLESALE GRID LAYOUT (Full bordered tabular layout)
  // ══════════════════════════════════════════════════════════════════════════
  Widget _buildClassicGridLayout({
    required Color primaryColor,
    required Color secondaryColor,
    required bool showLogo,
    required Uint8List? logoBytes,
    required Uint8List? signatureBytes,
    required DateFormat dateFormat,
    required NumberFormat numberFormat,
    required String currency,
    required String Function(double) fmtMoney,
    required StructuredPaymentDisplay paymentDisplay,
    required String paymentInstructions,
    required String notesAndTerms,
    required String signatoryName,
    required String signatoryTitle,
    required String qrData,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: primaryColor, width: 1.5),
      ),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Banner Title
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
            color: primaryColor,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  invoice.documentTitle.toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1,
                  ),
                ),
                Text(
                  'NO: $_displayInvoiceNumber',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),

          // Boxed Seller & Buyer Grid
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      border: Border(
                        left: BorderSide(color: primaryColor),
                        bottom: BorderSide(color: primaryColor),
                        right: BorderSide(color: primaryColor),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            if (showLogo && logoBytes != null) ...[
                              _buildLogoAvatar(
                                logoBytes,
                                primaryColor,
                                maxWidth: 70,
                                maxHeight: 38,
                                size: 38,
                              ),
                              const SizedBox(width: 8),
                            ],
                            Expanded(
                              child: Text(
                                (organization.name ?? 'SELLER').toUpperCase(),
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w900,
                                  color: primaryColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (organization.address != null &&
                            organization.address!.trim().isNotEmpty)
                          Text(
                            organization.address!.trim(),
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: _slate700,
                            ),
                          ),
                        if (organization.phone != null &&
                            organization.phone!.trim().isNotEmpty)
                          Text(
                            'Tel: ${organization.phone!.trim()}',
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: _slate700,
                            ),
                          ),
                        if (organization.taxId != null &&
                            organization.taxId!.trim().isNotEmpty)
                          Text(
                            'TIN: ${organization.taxId!.trim()}',
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: _slate700,
                            ),
                          ),
                        if (organization.vrn != null &&
                            organization.vrn!.trim().isNotEmpty)
                          Text(
                            'VRN: ${organization.vrn!.trim()}',
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: _slate700,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: primaryColor),
                        right: BorderSide(color: primaryColor),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isSwahili ? 'MTEJA (CUSTOMER):' : 'CUSTOMER / BUYER:',
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: secondaryColor,
                          ),
                        ),
                        Text(
                          invoice.customerLabel,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: _navy,
                          ),
                        ),
                        if (invoice.customerAddress != null &&
                            invoice.customerAddress!.trim().isNotEmpty)
                          Text(
                            invoice.customerAddress!.trim(),
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: _slate700,
                            ),
                          ),
                        if (invoice.customerPhone != null &&
                            invoice.customerPhone!.trim().isNotEmpty)
                          Text(
                            'Tel: ${invoice.customerPhone!.trim()}',
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: _slate700,
                            ),
                          ),
                        if (invoice.customerTin != null &&
                            invoice.customerTin!.trim().isNotEmpty)
                          Text(
                            'TIN: ${invoice.customerTin!.trim()}',
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: _slate700,
                            ),
                          ),
                        if (invoice.customerVrn != null &&
                            invoice.customerVrn!.trim().isNotEmpty)
                          Text(
                            'VRN: ${invoice.customerVrn!.trim()}',
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: _navy,
                            ),
                          ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.end,
                          children: [
                            Text(
                              '${isSwahili ? "Tarehe" : "Date"}: ${dateFormat.format(invoice.issueDate.toLocal())}',
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: _navy,
                              ),
                            ),
                            _buildBillingCurrencyPill(currency),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          // Gridded 6-Column Items Table with Unit & Subtitles
          _buildCorporateItemsTable(
            primaryColor: primaryColor,
            currency: currency,
            borderedGrid: true,
          ),

          const SizedBox(height: 12),

          // Compact Right-Aligned Totals Card
          _buildRightAlignedSummaryCard(
            primaryColor: primaryColor,
            fmtMoney: fmtMoney,
            currency: currency,
          ),

          const SizedBox(height: 14),

          // Structured Payment Instructions / Payment History & Settlement Confirmation
          _buildPaymentAndSettlementLeftColumn(
            paymentDisplay: paymentDisplay,
            paymentInstructions: paymentInstructions,
            notesAndTerms: notesAndTerms,
            currency: currency,
            numberFormat: numberFormat,
            primaryColor: primaryColor,
          ),

          const SizedBox(height: 18),

          // Dual Signatures: Centered Floating Official Stamp (Left) & Customer Receipt (Right)
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: HandStampedSignatoryBlock(
                  signatureBytes: signatureBytes,
                  signatoryName: signatoryName,
                  signatoryTitle: signatoryTitle,
                  footerCaption: signatoryTitle,
                  primaryColor: primaryColor,
                  lineColor: primaryColor,
                  alignment: CrossAxisAlignment.center,
                  seed: invoice.displayNumber(),
                  stampHeight: 94,
                  stampMaxWidth: 148,
                ),
              ),
              const SizedBox(width: 24),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const SizedBox(height: 36),
                    Container(height: 1.1, color: primaryColor),
                    const SizedBox(height: 6),
                    Text(
                      isSwahili
                          ? 'Imepokelewa Na Mteja (Sahihi)'
                          : 'Received & Accepted By Customer',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: _slate700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          _buildDashedVerificationFooter(qrData),
        ],
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  // 3. CUSTOM LETTERHEAD / PRE-PRINTED STATIONERY LAYOUT
  // ══════════════════════════════════════════════════════════════════════════
  Widget _buildCustomLetterheadLayout({
    required Color primaryColor,
    required Color secondaryColor,
    required bool showLogo,
    required Uint8List? logoBytes,
    required Uint8List? signatureBytes,
    required Uint8List? letterheadBytes,
    required DateFormat dateFormat,
    required NumberFormat numberFormat,
    required String currency,
    required String Function(double) fmtMoney,
    required StructuredPaymentDisplay paymentDisplay,
    required String paymentInstructions,
    required String notesAndTerms,
    required String signatoryName,
    required String signatoryTitle,
    required String qrData,
  }) {
    final topMarginMm = organization.prePrintedTopMarginMm ?? 38;
    final hasCustomTop =
        organization.hideHeaderForPrePrinted || letterheadBytes != null;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _slate200),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (organization.hideHeaderForPrePrinted)
            Container(
              height: (topMarginMm * 2.1).clamp(48.0, 160.0),
              margin: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _slate50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _slate200),
              ),
              alignment: Alignment.center,
              child: Text(
                isSwahili
                    ? 'NAFASI YA LETTERHEAD ILIYOKO KWENYE KARATASI (${topMarginMm.toInt()} mm)\n(Sehemu hii itaachwa wazi wakati wa ku-print)'
                    : 'PRE-PRINTED STATIONERY HEADER SPACE (${topMarginMm.toInt()} mm)\n(Left blank when printing on your physical letterhead)',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: _slate500,
                ),
              ),
            )
          else if (letterheadBytes != null)
            Image.memory(
              letterheadBytes,
              fit: BoxFit.fitWidth,
              width: double.infinity,
            )
          else
            Container(
              padding: const EdgeInsets.all(14),
              color: primaryColor,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    (organization.name ?? 'YOUR BUSINESS LETTERHEAD')
                        .toUpperCase(),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
                  ),
                  if (onConfigureBranding != null)
                    Text(
                      isSwahili
                          ? 'Pakia Picha ya Letterhead'
                          : 'Upload Header Banner',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 10.5,
                      ),
                    ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: _buildExecutiveCorporateBodyContent(
              primaryColor: primaryColor,
              secondaryColor: secondaryColor,
              showLogo: showLogo,
              logoBytes: logoBytes,
              signatureBytes: signatureBytes,
              dateFormat: dateFormat,
              numberFormat: numberFormat,
              currency: currency,
              fmtMoney: fmtMoney,
              paymentDisplay: paymentDisplay,
              paymentInstructions: paymentInstructions,
              notesAndTerms: notesAndTerms,
              signatoryName: signatoryName,
              signatoryTitle: signatoryTitle,
              qrData: qrData,
              omitSellerHeader: hasCustomTop,
            ),
          ),
        ],
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  // 4. EXECUTIVE CORPORATE LAYOUT (Matches Jolinx Unpaid & Paid Standard)
  // ══════════════════════════════════════════════════════════════════════════
  Widget _buildExecutiveCorporateLayout({
    required Color primaryColor,
    required Color secondaryColor,
    required bool showLogo,
    required Uint8List? logoBytes,
    required Uint8List? signatureBytes,
    required DateFormat dateFormat,
    required NumberFormat numberFormat,
    required String currency,
    required String Function(double) fmtMoney,
    required StructuredPaymentDisplay paymentDisplay,
    required String paymentInstructions,
    required String notesAndTerms,
    required String signatoryName,
    required String signatoryTitle,
    required String qrData,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _slate200),
        boxShadow: const [
          BoxShadow(
            color: Color(0x140F172A),
            blurRadius: 20,
            offset: Offset(0, 8),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
      child: _buildExecutiveCorporateBodyContent(
        primaryColor: primaryColor,
        secondaryColor: secondaryColor,
        showLogo: showLogo,
        logoBytes: logoBytes,
        signatureBytes: signatureBytes,
        dateFormat: dateFormat,
        numberFormat: numberFormat,
        currency: currency,
        fmtMoney: fmtMoney,
        paymentDisplay: paymentDisplay,
        paymentInstructions: paymentInstructions,
        notesAndTerms: notesAndTerms,
        signatoryName: signatoryName,
        signatoryTitle: signatoryTitle,
        qrData: qrData,
        omitSellerHeader: false,
      ),
    );
  }

  Widget _buildExecutiveCorporateBodyContent({
    required Color primaryColor,
    required Color secondaryColor,
    required bool showLogo,
    required Uint8List? logoBytes,
    required Uint8List? signatureBytes,
    required DateFormat dateFormat,
    required NumberFormat numberFormat,
    required String currency,
    required String Function(double) fmtMoney,
    required StructuredPaymentDisplay paymentDisplay,
    required String paymentInstructions,
    required String notesAndTerms,
    required String signatoryName,
    required String signatoryTitle,
    required String qrData,
    required bool omitSellerHeader,
  }) {
    final orgContactParts = <String>[
      if (organization.phone != null && organization.phone!.trim().isNotEmpty)
        'Tel: ${organization.phone!.trim()}',
      if (organization.email != null && organization.email!.trim().isNotEmpty)
        organization.email!.trim(),
    ];
    final billToMetaParts = <String>[
      if (invoice.customerAttention != null &&
          invoice.customerAttention!.trim().isNotEmpty)
        '${isSwahili ? "Kwa" : "Attn"}: ${invoice.customerAttention!.trim()}',
      if (invoice.customerAddress != null &&
          invoice.customerAddress!.trim().isNotEmpty)
        invoice.customerAddress!.trim(),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!omitSellerHeader) ...[
          // 1. Clean Seller Identity (Left) + INVOICE [STATUS] & Dates (Right)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 12,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (showLogo) ...[
                      GestureDetector(
                        onTap: onConfigureBranding,
                        child: _buildLogoAvatar(
                          logoBytes,
                          primaryColor,
                          maxWidth: 112,
                          maxHeight: 56,
                          size: 52,
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            (organization.name != null &&
                                    organization.name!.isNotEmpty)
                                ? organization.name!.toUpperCase()
                                : 'YOUR BUSINESS NAME',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w900,
                              color: primaryColor,
                              letterSpacing: 0.2,
                              height: 1.15,
                            ),
                          ),
                          if (organization.address != null &&
                              organization.address!.trim().isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 3),
                              child: Text(
                                organization.address!.trim(),
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  color: _slate500,
                                ),
                              ),
                            ),
                          if (orgContactParts.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 1.5),
                              child: Text(
                                orgContactParts.join(' • '),
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  color: _slate500,
                                ),
                              ),
                            ),
                          if (organization.taxId != null &&
                              organization.taxId!.trim().isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 1.5),
                              child: Text(
                                'TIN: ${organization.taxId!.trim()}',
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: _slate700,
                                ),
                              ),
                            ),
                          if (organization.vrn != null &&
                              organization.vrn!.trim().isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 1),
                              child: Text(
                                'VRN: ${organization.vrn!.trim()}',
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: _slate700,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 9,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.end,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        Text(
                          invoice.documentTitle.toUpperCase(),
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            color: primaryColor,
                            letterSpacing: 0.4,
                            height: 1.0,
                          ),
                        ),
                        _buildCorporateStatusPill(secondaryColor),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _rightAlignedMetaRow(
                      isSwahili ? 'Na. ya Ankara:' : 'Invoice No:',
                      '#$_displayInvoiceNumber',
                    ),
                    const SizedBox(height: 2),
                    _rightAlignedMetaRow(
                      isSwahili ? 'Tarehe:' : 'Issue Date:',
                      dateFormat.format(invoice.issueDate.toLocal()),
                    ),
                    if (invoice.dueDate != null) ...[
                      const SizedBox(height: 2),
                      _rightAlignedMetaRow(
                        isSwahili ? 'Mwisho:' : 'Due Date:',
                        dateFormat.format(invoice.dueDate!.toLocal()),
                      ),
                    ],
                    if (invoice.paymentTerms != null &&
                        invoice.paymentTerms!.trim().isNotEmpty) ...[
                      const SizedBox(height: 2),
                      _rightAlignedMetaRow(
                        isSwahili ? 'Masharti:' : 'Terms:',
                        invoice.paymentTerms!.trim(),
                      ),
                    ],
                    if (invoice.referenceNumber != null &&
                        invoice.referenceNumber!.trim().isNotEmpty) ...[
                      const SizedBox(height: 2),
                      _rightAlignedMetaRow(
                        isSwahili ? 'Kumbukumbu:' : 'Ref / PO:',
                        invoice.referenceNumber!.trim(),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const Divider(height: 24, thickness: 0.9, color: _slate200),
        ] else ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    children: [
                      Text(
                        invoice.documentTitle.toUpperCase(),
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                          color: primaryColor,
                        ),
                      ),
                      _buildCorporateStatusPill(secondaryColor),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '#$_displayInvoiceNumber',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _slate700,
                    ),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${isSwahili ? "Tarehe" : "Issue Date"}: ${dateFormat.format(invoice.issueDate.toLocal())}',
                    style: const TextStyle(fontSize: 10.5, color: _slate700),
                  ),
                  if (invoice.dueDate != null)
                    Text(
                      '${isSwahili ? "Mwisho" : "Due Date"}: ${dateFormat.format(invoice.dueDate!.toLocal())}',
                      style: const TextStyle(fontSize: 10.5, color: _slate700),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
        ],

        // 2. Left-Accent Bill To Box + Right-Side Billing Currency Badge
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: _slate50,
              border: Border(
                left: BorderSide(color: primaryColor, width: 3.5),
                top: const BorderSide(color: _slate200),
                right: const BorderSide(color: _slate200),
                bottom: const BorderSide(color: _slate200),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isSwahili
                            ? 'KWA MTEJA (BILL TO)'
                            : 'BILL TO (RECEIVER)',
                        style: const TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: _slate500,
                          letterSpacing: 0.7,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        invoice.customerLabel,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: primaryColor,
                        ),
                      ),
                      if (billToMetaParts.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            billToMetaParts.join(' • '),
                            style: const TextStyle(
                              fontSize: 11,
                              color: _slate700,
                            ),
                          ),
                        ),
                      if ((invoice.customerPhone?.trim().isNotEmpty ?? false) ||
                          (invoice.customerEmail?.trim().isNotEmpty ?? false) ||
                          (invoice.customerTin?.trim().isNotEmpty ?? false) ||
                          (invoice.customerVrn?.trim().isNotEmpty ?? false)) ...[
                        const SizedBox(height: 3),
                        Wrap(
                          spacing: 12,
                          runSpacing: 2,
                          children: [
                            if (invoice.customerPhone != null &&
                                invoice.customerPhone!.trim().isNotEmpty)
                              Text(
                                'Tel: ${invoice.customerPhone!.trim()}',
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: _slate700,
                                ),
                              ),
                            if (invoice.customerEmail != null &&
                                invoice.customerEmail!.trim().isNotEmpty)
                              Text(
                                invoice.customerEmail!.trim(),
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  color: _slate700,
                                ),
                              ),
                            if (invoice.customerTin != null &&
                                invoice.customerTin!.trim().isNotEmpty)
                              Text(
                                'TIN: ${invoice.customerTin!.trim()}',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: secondaryColor,
                                ),
                              ),
                            if (invoice.customerVrn != null &&
                                invoice.customerVrn!.trim().isNotEmpty)
                              Text(
                                'VRN: ${invoice.customerVrn!.trim()}',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: secondaryColor,
                                ),
                              ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                _buildBillingCurrencyPill(currency),
              ],
            ),
          ),
        ),

        const SizedBox(height: 16),

        // 3. 6-Column Itemized Table (# | ITEM DESCRIPTION | UNIT | QTY | UNIT PRICE | LINE TOTAL)
        _buildCorporateItemsTable(
          primaryColor: primaryColor,
          currency: currency,
        ),

        const SizedBox(height: 14),

        // 4. Compact Right-Aligned Totals Card
        _buildRightAlignedSummaryCard(
          primaryColor: primaryColor,
          fmtMoney: fmtMoney,
          currency: currency,
        ),

        const SizedBox(height: 18),

        // 5. Lower 2-Column Split: Payment / History / Settlement (Left) | Centered Floating Stamp (Right)
        _buildLowerPaymentAndStampSplit(
          paymentDisplay: paymentDisplay,
          paymentInstructions: paymentInstructions,
          notesAndTerms: notesAndTerms,
          currency: currency,
          numberFormat: numberFormat,
          primaryColor: primaryColor,
          signatureBytes: signatureBytes,
          signatoryName: signatoryName,
          signatoryTitle: signatoryTitle,
        ),

        const SizedBox(height: 18),

        // 6. Bottom Verification Dashed Bar (QR + ID + Generated by Jolinx Business OS)
        _buildDashedVerificationFooter(qrData),
      ],
    );
  }

  Widget _buildCorporateItemsTable({
    required Color primaryColor,
    required String currency,
    bool darkHeader = true,
    bool borderedGrid = false,
  }) {
    final isLightHeader =
        !darkHeader || primaryColor.computeLuminance() > 0.55;
    final headerBg = borderedGrid
        ? primaryColor.withValues(alpha: 0.1)
        : (darkHeader ? primaryColor : _slate50);
    final headerFg =
        (darkHeader && !borderedGrid && !isLightHeader) ? Colors.white : _navy;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderedGrid ? 4 : 8),
        border: Border.all(
          color: borderedGrid ? primaryColor : _slate200,
          width: borderedGrid ? 0.9 : 1.0,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Container(
            color: headerBg,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            child: Row(
              children: [
                SizedBox(
                  width: 20,
                  child: Text(
                    '#',
                    style: TextStyle(
                      color: headerFg,
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Expanded(
                  flex: 38,
                  child: Text(
                    isSwahili ? 'MAELEZO YA BIDHAA' : 'ITEM DESCRIPTION',
                    style: TextStyle(
                      color: headerFg,
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
                Expanded(
                  flex: 14,
                  child: Text(
                    isSwahili ? 'KIPIMO' : 'UNIT',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: headerFg,
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
                Expanded(
                  flex: 12,
                  child: Text(
                    isSwahili ? 'IDADI' : 'QTY',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: headerFg,
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.3,
                    ),
                  ),
                ),
                Expanded(
                  flex: 18,
                  child: Text(
                    isSwahili
                        ? 'BEI ($currency)'
                        : 'UNIT PRICE ($currency)',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: headerFg,
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
                Expanded(
                  flex: 18,
                  child: Text(
                    isSwahili
                        ? 'JUMLA ($currency)'
                        : 'LINE TOTAL ($currency)',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: headerFg,
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
              ],
            ),
          ),
          ...List.generate(invoice.lines.length, (i) {
            final line = invoice.lines[i];
            final split =
                InvoiceTemplateHelpers.splitLineDescription(line.description);
            final unit = line.unitOfMeasure.trim().isNotEmpty
                ? line.unitOfMeasure.trim()
                : 'Pcs';
            return Container(
              decoration: BoxDecoration(
                color: i.isEven ? Colors.white : _slate50,
                border: Border(
                  top: BorderSide(
                    color: borderedGrid ? primaryColor.withValues(alpha: 0.3) : _slate200,
                    width: 0.6,
                  ),
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 20,
                    child: Text(
                      '${i + 1}',
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: _slate500,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 38,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          split.title,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: _navy,
                          ),
                        ),
                        if (split.subtitle != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 1.5),
                            child: Text(
                              split.subtitle!,
                              style: const TextStyle(
                                fontSize: 10,
                                color: _slate500,
                              ),
                            ),
                          ),
                        if (line.discountAmount > 0)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              '${isSwahili ? "Punguzo" : "Disc"}: -${InvoiceTemplateHelpers.formatTwoDecimals(line.discountAmount)}',
                              style: const TextStyle(
                                fontSize: 9.5,
                                color: Color(0xFFB45309),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    flex: 14,
                    child: Text(
                      unit,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: _slate700,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 12,
                    child: Text(
                      InvoiceTemplateHelpers.formatTwoDecimals(line.quantity),
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: _slate700,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 18,
                    child: Text(
                      InvoiceTemplateHelpers.formatTwoDecimals(line.unitPrice),
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: _slate700,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 18,
                    child: Text(
                      InvoiceTemplateHelpers.formatTwoDecimals(line.lineTotal),
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: _navy,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildRightAlignedSummaryCard({
    required Color primaryColor,
    required String Function(double) fmtMoney,
    required String currency,
  }) {
    final isSettled =
        invoice.status == InvoiceStatus.paid || invoice.balanceDue <= 0.005;
    final barBg = isSettled ? _navy : const Color(0xFFB45309);
    const barFg = Colors.white;

    return Align(
      alignment: Alignment.centerRight,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 315),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _slate200),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
                child: Column(
                  children: [
                    _summaryRow(
                      isSwahili ? 'Jumla Ndogo (Subtotal)' : 'Subtotal',
                      fmtMoney(invoice.subtotal),
                    ),
                    if (invoice.discountAmount > 0) ...[
                      const SizedBox(height: 5),
                      _summaryRow(
                        isSwahili ? 'Punguzo (Discount)' : 'Discount',
                        '- ${fmtMoney(invoice.discountAmount)}',
                        valueColor: const Color(0xFFB45309),
                      ),
                    ],
                    if (invoice.taxAmount > 0) ...[
                      const SizedBox(height: 5),
                      _summaryRow(
                        isSwahili ? 'VAT / Kodi' : 'Tax / VAT',
                        fmtMoney(invoice.taxAmount),
                      ),
                    ],
                    const Divider(height: 14, color: _slate200),
                    _summaryRow(
                      isSwahili ? 'Jumla Kuu (Total)' : 'Total Amount',
                      fmtMoney(invoice.totalAmount),
                      isBold: true,
                    ),
                    const SizedBox(height: 5),
                    _summaryRow(
                      isSwahili ? 'Kiasi Kilicholipwa' : 'Amount Paid',
                      invoice.amountPaid > 0
                          ? '- ${fmtMoney(invoice.amountPaid)}'
                          : fmtMoney(0),
                      valueColor: invoice.amountPaid > 0
                          ? const Color(0xFF15803D)
                          : _slate700,
                      isBold: invoice.amountPaid > 0,
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                color: barBg,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Text(
                        isSwahili ? 'Salio la Kulipwa' : 'Balance Due',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: barFg,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        fmtMoney(invoice.balanceDue < 0 ? 0 : invoice.balanceDue),
                        textAlign: TextAlign.right,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: barFg,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLowerPaymentAndStampSplit({
    required StructuredPaymentDisplay paymentDisplay,
    required String paymentInstructions,
    required String notesAndTerms,
    required String currency,
    required NumberFormat numberFormat,
    required Color primaryColor,
    required Uint8List? signatureBytes,
    required String signatoryName,
    required String signatoryTitle,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          flex: 11,
          child: _buildPaymentAndSettlementLeftColumn(
            paymentDisplay: paymentDisplay,
            paymentInstructions: paymentInstructions,
            notesAndTerms: notesAndTerms,
            currency: currency,
            numberFormat: numberFormat,
            primaryColor: primaryColor,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          flex: 8,
          child: HandStampedSignatoryBlock(
            signatureBytes: signatureBytes,
            signatoryName: signatoryName,
            signatoryTitle: signatoryTitle,
            footerCaption: signatoryTitle,
            primaryColor: primaryColor,
            lineColor: _slate700,
            alignment: CrossAxisAlignment.center,
            seed: invoice.displayNumber(),
            stampHeight: 96,
            stampMaxWidth: 148,
          ),
        ),
      ],
    );
  }

  Widget _buildPaymentAndSettlementLeftColumn({
    required StructuredPaymentDisplay paymentDisplay,
    required String paymentInstructions,
    required String notesAndTerms,
    required String currency,
    required NumberFormat numberFormat,
    required Color primaryColor,
  }) {
    final isPaid = invoice.status == InvoiceStatus.paid ||
        (invoice.balanceDue <= 0.005 && invoice.amountPaid > 0);
    final effectiveNotes = notesAndTerms.isNotEmpty
        ? notesAndTerms
        : (isSwahili
            ? 'Asante kwa biashara yako. Taja namba ya ankara #$_displayInvoiceNumber kama kumbukumbu ya malipo.'
            : 'Thank you for your business. Please quote Invoice #$_displayInvoiceNumber as your payment reference for all inquiries or remittances.');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isPaid && invoice.payments.isNotEmpty) ...[
          _buildPaymentHistoryTable(
            numberFormat: numberFormat,
            currency: currency,
            primaryColor: primaryColor,
          ),
          const SizedBox(height: 12),
        ] else if (!isPaid && invoice.payments.isNotEmpty) ...[
          _buildPaymentHistoryTable(
            numberFormat: numberFormat,
            currency: currency,
            primaryColor: primaryColor,
          ),
          const SizedBox(height: 12),
        ],
        Text(
          isSwahili ? 'MASHARTI NA MAELEZO' : 'TERMS & NOTES',
          style: const TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w800,
            color: _slate500,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          effectiveNotes,
          style: const TextStyle(
            fontSize: 10.5,
            color: _slate700,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 12),
        if (isPaid)
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: const Color(0xFFF0FDF4),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFF86EFAC)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.check,
                      size: 13.5,
                      color: Color(0xFF15803D),
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        isSwahili
                            ? 'Uthibitisho wa Malipo'
                            : 'Settlement Confirmation',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF15803D),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  paymentDisplay.settlementConfirmationMessage(
                    invoice,
                    isSwahili: isSwahili,
                  ),
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: Color(0xFF166534),
                    height: 1.35,
                  ),
                ),
              ],
            ),
          )
        else
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFBEB),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFFDE68A)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        isSwahili
                            ? 'MAELEKEZO YA MALIPO (BENKI / SIMU)'
                            : 'PAYMENT INSTRUCTIONS (BANK TRANSFER)',
                        style: const TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFFB45309),
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                    if (onConfigureBranding != null)
                      InkWell(
                        onTap: onConfigureBranding,
                        child: Text(
                          isSwahili ? 'Hariri' : 'Edit',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFB45309),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                if (paymentDisplay.hasBankGrid) ...[
                  Wrap(
                    spacing: 16,
                    runSpacing: 4,
                    children: [
                      if (paymentDisplay.bankName != null)
                        _bankDetailPair(
                          isSwahili ? 'Benki:' : 'Bank Name:',
                          paymentDisplay.bankName!,
                        ),
                      if (paymentDisplay.accountName != null)
                        _bankDetailPair(
                          isSwahili ? 'Jina la Akaunti:' : 'Account Name:',
                          paymentDisplay.accountName!,
                        ),
                      if (paymentDisplay.accountNumber != null)
                        _bankDetailPair(
                          isSwahili ? 'Namba ya Akaunti:' : 'Account No:',
                          paymentDisplay.accountNumber!,
                        ),
                      if (paymentDisplay.branchOrSwift != null)
                        _bankDetailPair(
                          'SWIFT:',
                          paymentDisplay.branchOrSwift!,
                        ),
                    ],
                  ),
                  if (paymentDisplay.mobileMoneyDetails != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Mobile Money: ${paymentDisplay.mobileMoneyDetails}',
                      style: const TextStyle(
                        fontSize: 10,
                        color: Color(0xFF78350F),
                      ),
                    ),
                  ],
                ] else
                  Text(
                    paymentInstructions,
                    style: const TextStyle(
                      fontSize: 10.5,
                      color: Color(0xFF78350F),
                      height: 1.35,
                    ),
                  ),
                const SizedBox(height: 6),
                Text(
                  isSwahili
                      ? 'Taja namba ya ankara #$_displayInvoiceNumber unapofanya malipo.'
                      : 'Please quote Invoice #$_displayInvoiceNumber when making payment.',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF92400E),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _bankDetailPair(String label, String value) {
    return RichText(
      text: TextSpan(
        style: const TextStyle(fontSize: 10.5, color: Color(0xFF78350F)),
        children: [
          TextSpan(text: '$label '),
          TextSpan(
            text: value,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: Color(0xFF451A03),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDashedVerificationFooter(String qrData) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CustomPaint(
          painter: _DashedLinePainter(color: const Color(0xFFCBD5E1)),
          child: const SizedBox(height: 1, width: double.infinity),
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final isCompact = constraints.maxWidth < 430;
            return Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(color: _slate200),
                  ),
                  child: QrImageView(
                    data: qrData,
                    size: 40,
                    padding: EdgeInsets.zero,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isSwahili
                            ? 'Skani kuhakiki hati'
                            : 'Scan to verify document',
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: _navy,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        'ID: $_displayInvoiceNumber • ${isSwahili ? "Risiti Iliyothibitishwa Kidijitali" : "Digitally verified receipt"}',
                        style: const TextStyle(
                          fontSize: 9.5,
                          color: _slate500,
                        ),
                      ),
                      if (isCompact) ...[
                        const SizedBox(height: 2),
                        const Text(
                          'Generated by Jolinx Business OS',
                          style: TextStyle(
                            fontSize: 9,
                            color: Color(0xFF94A3B8),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (!isCompact) ...[
                  const SizedBox(width: 8),
                  const Text(
                    'Generated by Jolinx Business OS',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 9.5,
                      color: Color(0xFF94A3B8),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildBillingCurrencyPill(String currency) {
    final pillText = InvoiceTemplateHelpers.formatBillingCurrencyPill(currency);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          isSwahili ? 'SARUFI YA MALIPO' : 'BILLING CURRENCY',
          style: const TextStyle(
            fontSize: 8.5,
            fontWeight: FontWeight.w700,
            color: _slate500,
            letterSpacing: 0.4,
          ),
        ),
        const SizedBox(height: 3),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: _slate200),
          ),
          child: Text(
            pillText,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: _navy,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCorporateStatusPill(Color secondaryColor) {
    Color bg = const Color(0xFFFEF3C7);
    Color border = const Color(0xFFF59E0B);
    Color fg = const Color(0xFFB45309);
    String text = isSwahili ? 'INASUBIRI' : 'UNPAID';

    if (invoice.status == InvoiceStatus.paid) {
      bg = const Color(0xFFDCFCE7);
      border = const Color(0xFF4ADE80);
      fg = const Color(0xFF15803D);
      text = isSwahili ? 'IMELIPWA' : 'PAID';
    } else if (invoice.status == InvoiceStatus.partiallyPaid) {
      bg = secondaryColor.withValues(alpha: 0.12);
      border = secondaryColor.withValues(alpha: 0.45);
      fg = secondaryColor;
      text = isSwahili ? 'IMELIPWA NUSU' : 'PARTIAL';
    } else if (invoice.status == InvoiceStatus.voided) {
      bg = _slate50;
      border = _slate200;
      fg = _slate500;
      text = isSwahili ? 'IMEFUTWA' : 'VOID';
    } else if (invoice.isOverdue) {
      bg = const Color(0xFFFEE2E2);
      border = const Color(0xFFF87171);
      fg = const Color(0xFFB91C1C);
      text = isSwahili ? 'IMECHELEWA' : 'OVERDUE';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: border),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: fg,
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
        ),
      ),
    );
  }

  Widget _buildStatusBadge(Color secondaryColor) =>
      _buildCorporateStatusPill(secondaryColor);

  Widget _rightAlignedMetaRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10.5, color: _slate700),
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: Color(0xFF1E293B),
            ),
          ),
        ),
      ],
    );
  }

  Widget _gridCell(
    String text, {
    bool isHeader = false,
    bool alignRight = false,
    bool isBold = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      child: Text(
        text,
        textAlign: alignRight ? TextAlign.right : TextAlign.left,
        style: TextStyle(
          fontSize: isHeader ? 10.5 : 11,
          fontWeight: (isHeader || isBold) ? FontWeight.w800 : FontWeight.w500,
          color: _navy,
        ),
      ),
    );
  }

  Widget _buildLogoAvatar(
    Uint8List? logoBytes,
    Color primaryColor, {
    double? maxWidth,
    double? maxHeight,
    double size = 56,
  }) {
    if (logoBytes != null) {
      return Container(
        constraints: BoxConstraints(
          maxWidth: maxWidth ?? 150,
          maxHeight: maxHeight ?? 70,
        ),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
        ),
        clipBehavior: Clip.antiAlias,
        child: Image.memory(logoBytes, fit: BoxFit.contain),
      );
    }
    final words = (organization.name ?? 'JB')
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    final initials = words.isEmpty
        ? 'JB'
        : words.length == 1
            ? (words.first.length >= 2
                ? words.first.substring(0, 2).toUpperCase()
                : words.first.toUpperCase())
            : '${words[0][0]}${words[1][0]}'.toUpperCase();

    final isLight = primaryColor.computeLuminance() > 0.55;
    return Container(
      width: size - 4,
      height: size - 4,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: primaryColor,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        initials,
        style: TextStyle(
          color: isLight ? const Color(0xFF1E293B) : Colors.white,
          fontSize: 18,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _summaryRow(
    String label,
    String value, {
    bool isBold = false,
    Color valueColor = _navy,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
              color: _slate700,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: isBold ? 13 : 12,
              fontWeight: isBold ? FontWeight.w800 : FontWeight.w600,
              color: valueColor,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPaymentHistoryTable({
    required NumberFormat numberFormat,
    required String currency,
    required Color primaryColor,
  }) {
    if (invoice.payments.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isSwahili ? 'HISTORIA YA MALIPO' : 'PAYMENT HISTORY / RECEIPTS',
          style: const TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w800,
            color: _slate500,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 5),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: _slate200),
          ),
          clipBehavior: Clip.antiAlias,
          child: Table(
            border: const TableBorder.symmetric(
              inside: BorderSide(color: _slate200, width: 0.5),
            ),
            columnWidths: const {
              0: FlexColumnWidth(2.7),
              1: FlexColumnWidth(2.4),
              2: FlexColumnWidth(2.0),
              3: FlexColumnWidth(2.4),
            },
            children: [
              TableRow(
                decoration: const BoxDecoration(color: Color(0xFFF1F5F9)),
                children: [
                  _gridCell(isSwahili ? 'Tarehe' : 'Date', isHeader: true),
                  _gridCell(isSwahili ? 'Njia' : 'Method', isHeader: true),
                  _gridCell(isSwahili ? 'Rejea' : 'Reference', isHeader: true),
                  _gridCell(
                    isSwahili ? 'Kiasi ($currency)' : 'Amount ($currency)',
                    isHeader: true,
                    alignRight: true,
                  ),
                ],
              ),
              for (final pmt in invoice.payments)
                TableRow(
                  children: [
                    _gridCell(
                      InvoiceTemplateHelpers.formatPaymentTimestamp(
                        pmt.paidAtUtc,
                      ),
                    ),
                    _gridCell(pmt.method),
                    _gridCell(
                      (pmt.reference != null &&
                              pmt.reference!.trim().isNotEmpty)
                          ? pmt.reference!.trim()
                          : '—',
                    ),
                    _gridCell(
                      InvoiceTemplateHelpers.formatTwoDecimals(pmt.amount),
                      alignRight: true,
                      isBold: true,
                    ),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }

  Uint8List? _decodeBase64Bytes(String? rawBase64) {
    if (rawBase64 == null || rawBase64.trim().isEmpty) return null;
    try {
      var raw = rawBase64.trim();
      final commaIndex = raw.indexOf(',');
      if (raw.startsWith('data:') && commaIndex != -1) {
        raw = raw.substring(commaIndex + 1);
      }
      final bytes = base64Decode(raw);
      return bytes.isEmpty ? null : bytes;
    } catch (_) {
      return null;
    }
  }

  String _resolveNotesAndTerms(String? templateFooterNotes) {
    if (invoice.notes != null && invoice.notes!.trim().isNotEmpty) {
      return invoice.notes!.trim();
    }
    if (templateFooterNotes != null && templateFooterNotes.trim().isNotEmpty) {
      return templateFooterNotes.trim();
    }
    if (organization.invoiceTerms != null &&
        organization.invoiceTerms!.trim().isNotEmpty) {
      return organization.invoiceTerms!.trim();
    }
    return '';
  }
}

class _DashedLinePainter extends CustomPainter {
  const _DashedLinePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.0;
    const dashWidth = 4.0;
    const dashSpace = 4.0;
    double x = 0;
    while (x < size.width) {
      canvas.drawLine(
        Offset(x, 0),
        Offset((x + dashWidth).clamp(0.0, size.width), 0),
        paint,
      );
      x += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedLinePainter oldDelegate) =>
      oldDelegate.color != color;
}
