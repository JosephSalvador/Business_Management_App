import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../../core/config/app_config.dart';
import '../../../../core/platform/logo_picker_service.dart';
import '../../../../shared/format/currency_registry.dart';
import '../../../settings/data/organization_repository.dart';
import '../../domain/delivery_note.dart';
import '../../domain/document_template.dart';
import '../../domain/invoice.dart';
import '../widgets/invoice_template_helpers.dart';

final localPdfDocumentGeneratorProvider =
    Provider<LocalPdfDocumentGenerator>((ref) {
  return LocalPdfDocumentGenerator();
});

/// High-performance on-device native PDF compiler running completely offline
/// on the client canvas/GPU without any WebView or external network dependency.
class LocalPdfDocumentGenerator {
  static const PdfColor _defaultPrimary = PdfColor.fromInt(0xFF0F172A);
  static const PdfColor _defaultSecondary = PdfColor.fromInt(0xFF0D9488);
  static const PdfColor _slate700 = PdfColor.fromInt(0xFF334155);
  static const PdfColor _slate500 = PdfColor.fromInt(0xFF64748B);
  static const PdfColor _slate200 = PdfColor.fromInt(0xFFE2E8F0);
  static const PdfColor _slate100 = PdfColor.fromInt(0xFFF1F5F9);
  static const PdfColor _slate50 = PdfColor.fromInt(0xFFF8FAFC);
  static const PdfColor _green700 = PdfColor.fromInt(0xFF15803D);
  static const PdfColor _amber700 = PdfColor.fromInt(0xFFB45309);
  static const PdfColor _red700 = PdfColor.fromInt(0xFFB91C1C);

  PdfColor _parseHex(String? hex, PdfColor fallback) {
    if (hex == null || hex.isEmpty) return fallback;
    final clean = hex.replaceAll('#', '').trim();
    if (clean.length == 6) {
      final val = int.tryParse('FF$clean', radix: 16);
      if (val != null) return PdfColor.fromInt(val);
    }
    return fallback;
  }

  pw.MemoryImage? _decodeLogo(String? logoBase64) {
    if (logoBase64 == null || logoBase64.trim().isEmpty) return null;
    try {
      var raw = logoBase64.trim();
      final commaIndex = raw.indexOf(',');
      if (raw.startsWith('data:') && commaIndex != -1) {
        raw = raw.substring(commaIndex + 1);
      }
      final bytes = base64Decode(raw);
      if (bytes.isEmpty) return null;
      return pw.MemoryImage(bytes);
    } catch (_) {
      return null;
    }
  }

  String _resolveNotes(
    CustomerInvoice invoice,
    Organization? organization, [
    String? templateFooterNotes,
  ]) {
    if (invoice.notes != null && invoice.notes!.trim().isNotEmpty) {
      return invoice.notes!.trim();
    }
    if (templateFooterNotes != null && templateFooterNotes.trim().isNotEmpty) {
      return templateFooterNotes.trim();
    }
    if (organization?.invoiceTerms != null &&
        organization!.invoiceTerms!.trim().isNotEmpty) {
      return organization.invoiceTerms!.trim();
    }
    return '';
  }

  // =========================================================================
  // 1. INVOICE - A4 CORPORATE STANDARD PROFILE (MULTI-LAYOUT ENGINE)
  // =========================================================================

  Future<Uint8List> generateInvoiceA4({
    required CustomerInvoice invoice,
    Organization? organization,
    TenantDocumentConfiguration? templateConfig,
    String? primaryHex,
    String? secondaryHex,
    bool isSwahili = false,
  }) async {
    final style =
        templateConfig?.layoutStyle ?? InvoiceLayoutStyle.executiveCorporate;
    final effectivePrimaryHex = primaryHex ??
        templateConfig?.themePrimaryHex ??
        style.defaultPrimaryHex;
    final effectiveSecondaryHex = secondaryHex ??
        templateConfig?.themeSecondaryHex ??
        style.defaultSecondaryHex;

    final primaryColor = _parseHex(effectivePrimaryHex, _defaultPrimary);
    final secondaryColor = _parseHex(effectiveSecondaryHex, _defaultSecondary);
    final showLogo = templateConfig?.showLogo ?? true;

    final String orgName =
        (organization?.name != null && organization!.name!.trim().isNotEmpty)
            ? organization.name!.trim()
            : 'Biashara Yetu';
    final currency = invoice.currency.isNotEmpty
        ? invoice.currency
        : (organization?.currency != null &&
                organization!.currency!.trim().isNotEmpty
            ? organization.currency!.trim()
            : 'TZS');

    final invNumber = invoice.displayNumber(organization?.invoicePrefix);
    final document = pw.Document(
      title: '${invoice.documentTitle} $invNumber',
      author: orgName,
      creator: 'Jolinx Business OS',
    );

    final dateFmt = DateFormat('dd MMM yyyy');
    final slashDateFmt = DateFormat('dd/MM/yyyy');
    final numFmt = CurrencyRegistry.numberFormatFor(currency);
    String fmtMoney(double amount) =>
        CurrencyRegistry.formatAmount(amount, currencyCode: currency);

    final logoImage = showLogo ? _decodeLogo(organization?.logoBase64) : null;
    final signatureImage = _decodeLogo(organization?.signatureBase64);
    final letterheadImage = _decodeLogo(organization?.letterheadHeaderBase64);
    final paymentDisplay = InvoiceTemplateHelpers.resolveStructuredPayment(
      invoice,
      organization,
      isSwahili: isSwahili,
    );
    final paymentInstructions = paymentDisplay.fallbackInstructions;
    final notesAndTerms =
        _resolveNotes(invoice, organization, templateConfig?.footerNotes);
    final signatoryName = (invoice.authorizedSignatoryName?.trim().isNotEmpty ??
            false)
        ? invoice.authorizedSignatoryName!.trim()
        : ((organization?.authorizedSignatoryName?.trim().isNotEmpty ?? false)
            ? organization!.authorizedSignatoryName!.trim()
            : '');
    final signatoryTitle = (invoice.authorizedSignatoryTitle
                ?.trim()
                .isNotEmpty ??
            false)
        ? invoice.authorizedSignatoryTitle!.trim()
        : ((organization?.authorizedSignatoryTitle?.trim().isNotEmpty ?? false)
            ? organization!.authorizedSignatoryTitle!.trim()
            : (isSwahili
                ? 'Sahihi na Muhuri Rasmi'
                : 'Authorized Signature & Stamp'));

    final verificationBaseUrl = () {
      try {
        return AppConfig.instance.publicVerificationBaseUrl;
      } catch (_) {
        return 'https://api.jolinx.org/v';
      }
    }();
    final qrData = '$verificationBaseUrl/${invoice.effectiveVerificationToken}';

    final words =
        orgName.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    final initials = words.isEmpty
        ? 'JB'
        : words.length == 1
            ? (words.first.length >= 2
                ? words.first.substring(0, 2).toUpperCase()
                : words.first.toUpperCase())
            : '${words[0][0]}${words[1][0]}'.toUpperCase();

    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        footer: (context) => style == InvoiceLayoutStyle.modernRibbon
            ? _buildModernRibbonFooter(
                context: context,
                organization: organization,
                orgName: orgName,
                invoice: invoice,
                isSwahili: isSwahili,
              )
            : (context.pagesCount > 1
                ? pw.Container(
                    margin: const pw.EdgeInsets.only(top: 10),
                    alignment: pw.Alignment.centerRight,
                    child: pw.Text(
                      '${isSwahili ? "Ukurasa" : "Page"} ${context.pageNumber} / ${context.pagesCount}',
                      style: const pw.TextStyle(color: _slate500, fontSize: 7.5),
                    ),
                  )
                : pw.SizedBox.shrink()),
        build: (context) {
          switch (style) {
            case InvoiceLayoutStyle.modernRibbon:
              return _buildModernRibbonPdfBody(
                invoice: invoice,
                organization: organization,
                orgName: orgName,
                initials: initials,
                primaryColor: primaryColor,
                secondaryColor: secondaryColor,
                showLogo: showLogo,
                logoImage: logoImage,
                signatureImage: signatureImage,
                slashDateFmt: slashDateFmt,
                numFmt: numFmt,
                currency: currency,
                fmtMoney: fmtMoney,
                paymentDisplay: paymentDisplay,
                paymentInstructions: paymentInstructions,
                notesAndTerms: notesAndTerms,
                signatoryName: signatoryName,
                signatoryTitle: signatoryTitle,
                qrData: qrData,
                isSwahili: isSwahili,
              );
            case InvoiceLayoutStyle.classicGrid:
              return _buildClassicGridPdfBody(
                invoice: invoice,
                organization: organization,
                orgName: orgName,
                initials: initials,
                primaryColor: primaryColor,
                secondaryColor: secondaryColor,
                showLogo: showLogo,
                logoImage: logoImage,
                signatureImage: signatureImage,
                slashDateFmt: slashDateFmt,
                numFmt: numFmt,
                currency: currency,
                fmtMoney: fmtMoney,
                paymentDisplay: paymentDisplay,
                paymentInstructions: paymentInstructions,
                notesAndTerms: notesAndTerms,
                signatoryName: signatoryName,
                signatoryTitle: signatoryTitle,
                qrData: qrData,
                isSwahili: isSwahili,
              );
            case InvoiceLayoutStyle.customLetterhead:
              return _buildCustomLetterheadPdfBody(
                invoice: invoice,
                organization: organization,
                orgName: orgName,
                primaryColor: primaryColor,
                secondaryColor: secondaryColor,
                letterheadImage: letterheadImage,
                signatureImage: signatureImage,
                dateFmt: dateFmt,
                numFmt: numFmt,
                currency: currency,
                fmtMoney: fmtMoney,
                paymentDisplay: paymentDisplay,
                paymentInstructions: paymentInstructions,
                notesAndTerms: notesAndTerms,
                signatoryName: signatoryName,
                signatoryTitle: signatoryTitle,
                qrData: qrData,
                isSwahili: isSwahili,
              );
            case InvoiceLayoutStyle.executiveCorporate:
              return _buildExecutiveCorporatePdfBody(
                invoice: invoice,
                organization: organization,
                orgName: orgName,
                initials: initials,
                primaryColor: primaryColor,
                secondaryColor: secondaryColor,
                showLogo: showLogo,
                logoImage: logoImage,
                signatureImage: signatureImage,
                dateFmt: dateFmt,
                numFmt: numFmt,
                currency: currency,
                fmtMoney: fmtMoney,
                paymentDisplay: paymentDisplay,
                paymentInstructions: paymentInstructions,
                notesAndTerms: notesAndTerms,
                signatoryName: signatoryName,
                signatoryTitle: signatoryTitle,
                qrData: qrData,
                isSwahili: isSwahili,
              );
          }
        },
      ),
    );

    return document.save();
  }

  // ── 1A. MODERN RIBBON PDF BODY (Matches the uploaded Gold & Charcoal sample) ──
  List<pw.Widget> _buildModernRibbonPdfBody({
    required CustomerInvoice invoice,
    required Organization? organization,
    required String orgName,
    required String initials,
    required PdfColor primaryColor,
    required PdfColor secondaryColor,
    required bool showLogo,
    required pw.MemoryImage? logoImage,
    required pw.MemoryImage? signatureImage,
    required DateFormat slashDateFmt,
    required NumberFormat numFmt,
    required String currency,
    required String Function(double) fmtMoney,
    required StructuredPaymentDisplay paymentDisplay,
    required String paymentInstructions,
    required String notesAndTerms,
    required String signatoryName,
    required String signatoryTitle,
    required String qrData,
    required bool isSwahili,
  }) {
    final isPrimaryLight = primaryColor.luminance > 0.55;
    final ribbonFg = isPrimaryLight ? _defaultPrimary : PdfColors.white;
    final invNumber = invoice.displayNumber(organization?.invoicePrefix);

    return [
      // Top Row: Stacked Logo + Business Name (Left) | "Invoice #2022435" (Right)
      pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Expanded(
            flex: 6,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                if (showLogo) ...[
                  if (logoImage != null)
                    pw.Container(
                      constraints: const pw.BoxConstraints(
                        maxWidth: 150,
                        maxHeight: 70,
                      ),
                      child: pw.Image(logoImage, fit: pw.BoxFit.contain),
                    )
                  else
                    pw.Container(
                      width: 52,
                      height: 52,
                      alignment: pw.Alignment.center,
                      decoration: pw.BoxDecoration(
                        color: primaryColor,
                        borderRadius:
                            const pw.BorderRadius.all(pw.Radius.circular(6)),
                      ),
                      child: pw.Text(
                        initials,
                        style: pw.TextStyle(
                          color: ribbonFg,
                          fontSize: 16,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    ),
                  pw.SizedBox(height: 8),
                ],
                pw.Text(
                  orgName,
                  style: pw.TextStyle(
                    color: _defaultPrimary,
                    fontSize: 17,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                if (organization?.taxId != null &&
                    organization!.taxId!.trim().isNotEmpty)
                  pw.Text(
                    'TIN: ${organization.taxId!.trim()}',
                    style: const pw.TextStyle(color: _slate500, fontSize: 9),
                  ),
                if (organization?.vrn != null &&
                    organization!.vrn!.trim().isNotEmpty)
                  pw.Text(
                    'VRN: ${organization.vrn!.trim()}',
                    style: const pw.TextStyle(color: _slate500, fontSize: 9),
                  ),
              ],
            ),
          ),
          pw.SizedBox(width: 14),
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.end,
            children: [
              pw.Text(
                'Invoice $invNumber',
                style: const pw.TextStyle(
                  color: _defaultPrimary,
                  fontSize: 16,
                ),
              ),
              pw.SizedBox(height: 2),
              pw.Text(
                invoice.documentTitle,
                style: const pw.TextStyle(color: _slate500, fontSize: 9.5),
              ),
            ],
          ),
        ],
      ),
      pw.SizedBox(height: 18),

      // Second Row: BILL TO (Left) | Issue date / Due date / Reference (Right)
      pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            flex: 6,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  isSwahili ? 'KWA MTEJA (BILL TO)' : 'BILL TO',
                  style: pw.TextStyle(
                    color: _defaultPrimary,
                    fontSize: 9,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 3),
                pw.Text(
                  invoice.customerLabel,
                  style: pw.TextStyle(
                    color: _defaultPrimary,
                    fontSize: 11.5,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                if (invoice.customerAttention != null &&
                    invoice.customerAttention!.trim().isNotEmpty)
                  pw.Text(
                    'Attn: ${invoice.customerAttention!.trim()}',
                    style: const pw.TextStyle(color: _slate700, fontSize: 9),
                  ),
                if (invoice.customerAddress != null &&
                    invoice.customerAddress!.trim().isNotEmpty)
                  pw.Text(
                    invoice.customerAddress!.trim(),
                    style: const pw.TextStyle(color: _slate700, fontSize: 9),
                  ),
                if (invoice.customerPhone != null &&
                    invoice.customerPhone!.trim().isNotEmpty)
                  pw.Text(
                    invoice.customerPhone!.trim(),
                    style: const pw.TextStyle(color: _slate700, fontSize: 9),
                  ),
                if (invoice.customerEmail != null &&
                    invoice.customerEmail!.trim().isNotEmpty)
                  pw.Text(
                    invoice.customerEmail!.trim(),
                    style: const pw.TextStyle(color: _slate700, fontSize: 9),
                  ),
                if (invoice.customerTin != null &&
                    invoice.customerTin!.trim().isNotEmpty)
                  pw.Text(
                    'TIN: ${invoice.customerTin!.trim()}',
                    style: pw.TextStyle(
                      color: _slate700,
                      fontSize: 9,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                if (invoice.customerVrn != null &&
                    invoice.customerVrn!.trim().isNotEmpty)
                  pw.Text(
                    'VRN: ${invoice.customerVrn!.trim()}',
                    style: pw.TextStyle(
                      color: _slate700,
                      fontSize: 9,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
              ],
            ),
          ),
          pw.SizedBox(width: 14),
          pw.Expanded(
            flex: 4,
            child: pw.Column(
              children: [
                _buildTotalRow(
                  isSwahili ? 'Tarehe:' : 'Issue date:',
                  slashDateFmt.format(invoice.issueDate.toLocal()),
                  isBold: true,
                ),
                _buildTotalRow(
                  isSwahili ? 'Mwisho:' : 'Due date:',
                  invoice.dueDate != null
                      ? slashDateFmt.format(invoice.dueDate!.toLocal())
                      : slashDateFmt.format(invoice.issueDate.toLocal()),
                  isBold: true,
                ),
                pw.SizedBox(height: 6),
                _buildTotalRow(
                  isSwahili ? 'Kumbukumbu:' : 'Reference:',
                  (invoice.referenceNumber != null &&
                          invoice.referenceNumber!.trim().isNotEmpty)
                      ? invoice.referenceNumber!.trim()
                      : invNumber,
                  isBold: true,
                ),
              ],
            ),
          ),
        ],
      ),
      pw.SizedBox(height: 16),

      // Third Row: 4-Column Colored Highlight Ribbon
      pw.Row(
        children: [
          pw.Expanded(
            flex: 3,
            child: pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: primaryColor,
                border: const pw.Border(
                  right: pw.BorderSide(color: PdfColors.white, width: 1),
                ),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    isSwahili ? 'Na. ya Ankara' : 'Invoice No.',
                    style: pw.TextStyle(color: ribbonFg, fontSize: 8.5),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    invNumber,
                    style: pw.TextStyle(
                      color: ribbonFg,
                      fontSize: 11.5,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
          pw.Expanded(
            flex: 3,
            child: pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: primaryColor,
                border: const pw.Border(
                  right: pw.BorderSide(color: PdfColors.white, width: 1),
                ),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    isSwahili ? 'Tarehe' : 'Issue date',
                    style: pw.TextStyle(color: ribbonFg, fontSize: 8.5),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    slashDateFmt.format(invoice.issueDate.toLocal()),
                    style: pw.TextStyle(
                      color: ribbonFg,
                      fontSize: 11.5,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
          pw.Expanded(
            flex: 3,
            child: pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: primaryColor,
                border: const pw.Border(
                  right: pw.BorderSide(color: PdfColors.white, width: 1),
                ),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    isSwahili ? 'Mwisho' : 'Due date',
                    style: pw.TextStyle(color: ribbonFg, fontSize: 8.5),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    invoice.dueDate != null
                        ? slashDateFmt.format(invoice.dueDate!.toLocal())
                        : '-',
                    style: pw.TextStyle(
                      color: ribbonFg,
                      fontSize: 11.5,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
          pw.Expanded(
            flex: 4,
            child: pw.Container(
              padding: const pw.EdgeInsets.all(10),
              color: secondaryColor,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    isSwahili ? 'Jumla ($currency)' : 'Total due ($currency)',
                    style: const pw.TextStyle(
                      color: PdfColors.white,
                      fontSize: 8.5,
                    ),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    numFmt.format(
                      invoice.balanceDue > 0
                          ? invoice.balanceDue
                          : invoice.totalAmount,
                    ),
                    style: pw.TextStyle(
                      color: PdfColors.white,
                      fontSize: 12.5,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      pw.SizedBox(height: 16),

      // Fourth Row: 6-Column Corporate Items Table
      _buildPdfCorporateItemsTable(
        invoice: invoice,
        primaryColor: primaryColor,
        currency: currency,
        isSwahili: isSwahili,
        darkHeader: false,
      ),
      pw.SizedBox(height: 12),

      // Right-Aligned Totals Card
      _buildPdfRightAlignedSummaryCard(
        invoice: invoice,
        primaryColor: primaryColor,
        fmtMoney: fmtMoney,
        isSwahili: isSwahili,
      ),
      pw.SizedBox(height: 16),

      // Lower 2-Column Split: Payment Instructions / Settlement (Left) + Centered Floating Stamp (Right)
      _buildPdfLowerPaymentAndStampSplit(
        invoice: invoice,
        invNumber: invNumber,
        paymentDisplay: paymentDisplay,
        paymentInstructions: paymentInstructions,
        notesAndTerms: notesAndTerms,
        currency: currency,
        isSwahili: isSwahili,
        primaryColor: primaryColor,
        signatureImage: signatureImage,
        signatoryName: signatoryName,
        signatoryTitle: signatoryTitle,
      ),
      pw.SizedBox(height: 14),
      _buildPdfDashedVerificationFooter(
        invNumber: invNumber,
        qrData: qrData,
        isSwahili: isSwahili,
      ),
    ];
  }

  pw.Widget _buildModernRibbonFooter({
    required pw.Context context,
    required Organization? organization,
    required String orgName,
    required CustomerInvoice invoice,
    required bool isSwahili,
  }) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 12),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              if (organization?.phone != null &&
                  organization!.phone!.trim().isNotEmpty)
                pw.Text(
                  'Tel: ${organization.phone!.trim()}',
                  style: const pw.TextStyle(
                    color: _defaultPrimary,
                    fontSize: 8.5,
                  ),
                ),
              if (organization?.website != null &&
                  organization!.website!.trim().isNotEmpty)
                pw.Text(
                  organization.website!.trim(),
                  style: const pw.TextStyle(
                    color: _defaultPrimary,
                    fontSize: 8.5,
                  ),
                ),
              if (organization?.email != null &&
                  organization!.email!.trim().isNotEmpty)
                pw.Text(
                  organization.email!.trim(),
                  style: const pw.TextStyle(
                    color: _defaultPrimary,
                    fontSize: 8.5,
                  ),
                ),
            ],
          ),
          pw.SizedBox(height: 4),
          pw.Divider(color: _slate700, thickness: 0.8),
          pw.SizedBox(height: 3),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                [
                  orgName,
                  if (organization?.address != null &&
                      organization!.address!.trim().isNotEmpty)
                    organization.address!.trim(),
                ].join('  |  '),
                style: const pw.TextStyle(color: _slate700, fontSize: 8),
              ),
              pw.Text(
                '${isSwahili ? "Ukurasa" : "Page"} ${context.pageNumber} / ${context.pagesCount}',
                style: const pw.TextStyle(color: _slate500, fontSize: 8),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── 1B. CLASSIC WHOLESALE GRID PDF BODY ──
  List<pw.Widget> _buildClassicGridPdfBody({
    required CustomerInvoice invoice,
    required Organization? organization,
    required String orgName,
    required String initials,
    required PdfColor primaryColor,
    required PdfColor secondaryColor,
    required bool showLogo,
    required pw.MemoryImage? logoImage,
    required pw.MemoryImage? signatureImage,
    required DateFormat slashDateFmt,
    required NumberFormat numFmt,
    required String currency,
    required String Function(double) fmtMoney,
    required StructuredPaymentDisplay paymentDisplay,
    required String paymentInstructions,
    required String notesAndTerms,
    required String signatoryName,
    required String signatoryTitle,
    required String qrData,
    required bool isSwahili,
  }) {
    final invNumber = invoice.displayNumber(organization?.invoicePrefix);
    return [
      pw.Container(
        padding: const pw.EdgeInsets.symmetric(vertical: 8, horizontal: 12),
        color: primaryColor,
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              invoice.documentTitle.toUpperCase(),
              style: pw.TextStyle(
                color: PdfColors.white,
                fontSize: 13,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.Text(
              'NO: $invNumber',
              style: pw.TextStyle(
                color: PdfColors.white,
                fontSize: 11.5,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
      pw.Container(
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: primaryColor, width: 0.9),
        ),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    orgName.toUpperCase(),
                    style: pw.TextStyle(
                      color: primaryColor,
                      fontSize: 11.5,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  if (organization?.address != null &&
                      organization!.address!.trim().isNotEmpty)
                    pw.Text(
                      organization.address!.trim(),
                      style: const pw.TextStyle(color: _slate700, fontSize: 9),
                    ),
                  if (organization?.phone != null &&
                      organization!.phone!.trim().isNotEmpty)
                    pw.Text(
                      'Tel: ${organization.phone!.trim()}',
                      style: const pw.TextStyle(color: _slate700, fontSize: 9),
                    ),
                  if (organization?.taxId != null &&
                      organization!.taxId!.trim().isNotEmpty)
                    pw.Text(
                      'TIN: ${organization.taxId!.trim()}',
                      style: pw.TextStyle(
                        color: _slate700,
                        fontSize: 9,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  if (organization?.vrn != null &&
                      organization!.vrn!.trim().isNotEmpty)
                    pw.Text(
                      'VRN: ${organization.vrn!.trim()}',
                      style: pw.TextStyle(
                        color: _slate700,
                        fontSize: 9,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                ],
              ),
            ),
            pw.SizedBox(width: 14),
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    isSwahili ? 'MTEJA (CUSTOMER):' : 'CUSTOMER / BUYER:',
                    style: pw.TextStyle(
                      color: secondaryColor,
                      fontSize: 8.5,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Text(
                    invoice.customerLabel,
                    style: pw.TextStyle(
                      color: _defaultPrimary,
                      fontSize: 11,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  if (invoice.customerAddress != null &&
                      invoice.customerAddress!.trim().isNotEmpty)
                    pw.Text(
                      invoice.customerAddress!.trim(),
                      style: const pw.TextStyle(color: _slate700, fontSize: 9),
                    ),
                  if (invoice.customerPhone != null &&
                      invoice.customerPhone!.trim().isNotEmpty)
                    pw.Text(
                      'Tel: ${invoice.customerPhone!.trim()}',
                      style: const pw.TextStyle(color: _slate700, fontSize: 9),
                    ),
                  if (invoice.customerTin != null &&
                      invoice.customerTin!.trim().isNotEmpty)
                    pw.Text(
                      'TIN: ${invoice.customerTin!.trim()}',
                      style: pw.TextStyle(
                        color: _slate700,
                        fontSize: 9,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  if (invoice.customerVrn != null &&
                      invoice.customerVrn!.trim().isNotEmpty)
                    pw.Text(
                      'VRN: ${invoice.customerVrn!.trim()}',
                      style: pw.TextStyle(
                        color: _slate700,
                        fontSize: 9,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  pw.SizedBox(height: 4),
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Text(
                        '${isSwahili ? "Tarehe" : "Date"}: ${slashDateFmt.format(invoice.issueDate.toLocal())}',
                        style: pw.TextStyle(
                          color: _defaultPrimary,
                          fontSize: 9,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      _buildPdfBillingCurrencyPill(currency, isSwahili),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      pw.SizedBox(height: 12),
      _buildPdfCorporateItemsTable(
        invoice: invoice,
        primaryColor: primaryColor,
        currency: currency,
        isSwahili: isSwahili,
        borderedGrid: true,
      ),
      pw.SizedBox(height: 10),
      _buildPdfRightAlignedSummaryCard(
        invoice: invoice,
        primaryColor: primaryColor,
        fmtMoney: fmtMoney,
        isSwahili: isSwahili,
      ),
      pw.SizedBox(height: 12),
      _buildPdfPaymentAndSettlementLeftColumn(
        invoice: invoice,
        invNumber: invNumber,
        paymentDisplay: paymentDisplay,
        paymentInstructions: paymentInstructions,
        notesAndTerms: notesAndTerms,
        currency: currency,
        isSwahili: isSwahili,
      ),
      pw.SizedBox(height: 18),
      pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          pw.Expanded(
            child: _buildPdfHandStampedSignatoryBlock(
              signatureImage: signatureImage,
              signatoryName: signatoryName,
              signatoryTitle: signatoryTitle,
              footerCaption: signatoryTitle,
              primaryColor: primaryColor,
              lineColor: primaryColor,
              alignCenter: true,
              seed: invoice.displayNumber(),
              stampHeight: 78,
              stampMaxWidth: 124,
            ),
          ),
          pw.SizedBox(width: 24),
          pw.Expanded(
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.SizedBox(height: 24),
                pw.Divider(color: primaryColor, thickness: 0.8),
                pw.Text(
                  isSwahili
                      ? 'Imepokelewa Na Mteja (Sahihi)'
                      : 'Received & Accepted By Customer',
                  style: pw.TextStyle(
                    color: _slate700,
                    fontSize: 8.5,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      pw.SizedBox(height: 14),
      _buildPdfDashedVerificationFooter(
        invNumber: invNumber,
        qrData: qrData,
        isSwahili: isSwahili,
      ),
    ];
  }

  // ── 1C. CUSTOM LETTERHEAD / PRE-PRINTED PAPER PDF BODY ──
  List<pw.Widget> _buildCustomLetterheadPdfBody({
    required CustomerInvoice invoice,
    required Organization? organization,
    required String orgName,
    required PdfColor primaryColor,
    required PdfColor secondaryColor,
    required pw.MemoryImage? letterheadImage,
    required pw.MemoryImage? signatureImage,
    required DateFormat dateFmt,
    required NumberFormat numFmt,
    required String currency,
    required String Function(double) fmtMoney,
    required StructuredPaymentDisplay paymentDisplay,
    required String paymentInstructions,
    required String notesAndTerms,
    required String signatoryName,
    required String signatoryTitle,
    required String qrData,
    required bool isSwahili,
  }) {
    final topMarginMm = organization?.prePrintedTopMarginMm ?? 38.0;
    return [
      if (organization?.hideHeaderForPrePrinted ?? false)
        pw.SizedBox(height: topMarginMm * PdfPageFormat.mm)
      else if (letterheadImage != null) ...[
        pw.Container(
          width: double.infinity,
          child: pw.Image(letterheadImage, fit: pw.BoxFit.fitWidth),
        ),
        pw.SizedBox(height: 12),
      ],
      ..._buildExecutiveCorporatePdfBody(
        invoice: invoice,
        organization: organization,
        orgName: orgName,
        initials: 'JB',
        primaryColor: primaryColor,
        secondaryColor: secondaryColor,
        showLogo: false,
        logoImage: null,
        signatureImage: signatureImage,
        dateFmt: dateFmt,
        numFmt: numFmt,
        currency: currency,
        fmtMoney: fmtMoney,
        paymentDisplay: paymentDisplay,
        paymentInstructions: paymentInstructions,
        notesAndTerms: notesAndTerms,
        signatoryName: signatoryName,
        signatoryTitle: signatoryTitle,
        qrData: qrData,
        isSwahili: isSwahili,
        omitSellerHeader: (organization?.hideHeaderForPrePrinted ?? false) ||
            letterheadImage != null,
      ),
    ];
  }

  // ── 1D. EXECUTIVE CORPORATE PDF BODY (Matches Jolinx Unpaid & Paid Standard) ──
  List<pw.Widget> _buildExecutiveCorporatePdfBody({
    required CustomerInvoice invoice,
    required Organization? organization,
    required String orgName,
    required String initials,
    required PdfColor primaryColor,
    required PdfColor secondaryColor,
    required bool showLogo,
    required pw.MemoryImage? logoImage,
    required pw.MemoryImage? signatureImage,
    required DateFormat dateFmt,
    required NumberFormat numFmt,
    required String currency,
    required String Function(double) fmtMoney,
    required StructuredPaymentDisplay paymentDisplay,
    required String paymentInstructions,
    required String notesAndTerms,
    required String signatoryName,
    required String signatoryTitle,
    required String qrData,
    required bool isSwahili,
    bool omitSellerHeader = false,
  }) {
    final invNumber = invoice.displayNumber(organization?.invoicePrefix);
    final orgContactParts = <String>[
      if (organization?.phone != null &&
          organization!.phone!.trim().isNotEmpty)
        'Tel: ${organization.phone!.trim()}',
      if (organization?.email != null &&
          organization!.email!.trim().isNotEmpty)
        organization.email!.trim(),
    ];
    final billToMetaParts = <String>[
      if (invoice.customerAttention != null &&
          invoice.customerAttention!.trim().isNotEmpty)
        'Attn: ${invoice.customerAttention!.trim()}',
      if (invoice.customerAddress != null &&
          invoice.customerAddress!.trim().isNotEmpty)
        invoice.customerAddress!.trim(),
    ];

    return [
      if (!omitSellerHeader) ...[
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Expanded(
              flex: 12,
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  if (showLogo) ...[
                    if (logoImage != null)
                      pw.Container(
                        constraints: const pw.BoxConstraints(
                          maxWidth: 110,
                          maxHeight: 54,
                        ),
                        margin: const pw.EdgeInsets.only(right: 10),
                        child: pw.Image(logoImage, fit: pw.BoxFit.contain),
                      )
                    else
                      pw.Container(
                        width: 44,
                        height: 44,
                        margin: const pw.EdgeInsets.only(right: 10),
                        alignment: pw.Alignment.center,
                        decoration: pw.BoxDecoration(
                          color: primaryColor,
                          borderRadius:
                              const pw.BorderRadius.all(pw.Radius.circular(8)),
                        ),
                        child: pw.Text(
                          initials,
                          style: pw.TextStyle(
                            color: PdfColors.white,
                            fontSize: 14,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ),
                  ],
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          orgName.toUpperCase(),
                          style: pw.TextStyle(
                            color: primaryColor,
                            fontSize: 13.5,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                        if (organization?.address != null &&
                            organization!.address!.trim().isNotEmpty)
                          pw.Padding(
                            padding: const pw.EdgeInsets.only(top: 2),
                            child: pw.Text(
                              organization.address!.trim(),
                              style: const pw.TextStyle(
                                color: _slate500,
                                fontSize: 8.5,
                              ),
                            ),
                          ),
                        if (orgContactParts.isNotEmpty)
                          pw.Padding(
                            padding: const pw.EdgeInsets.only(top: 1.5),
                            child: pw.Text(
                              orgContactParts.join(' | '),
                              style: const pw.TextStyle(
                                color: _slate500,
                                fontSize: 8.5,
                              ),
                            ),
                          ),
                        if (organization?.taxId != null &&
                            organization!.taxId!.trim().isNotEmpty)
                          pw.Padding(
                            padding: const pw.EdgeInsets.only(top: 1.5),
                            child: pw.Text(
                              'TIN: ${organization.taxId!.trim()}',
                              style: pw.TextStyle(
                                color: _slate700,
                                fontSize: 8.5,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                          ),
                        if (organization?.vrn != null &&
                            organization!.vrn!.trim().isNotEmpty)
                          pw.Padding(
                            padding: const pw.EdgeInsets.only(top: 1),
                            child: pw.Text(
                              'VRN: ${organization.vrn!.trim()}',
                              style: pw.TextStyle(
                                color: _slate700,
                                fontSize: 8.5,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            pw.SizedBox(width: 12),
            pw.Expanded(
              flex: 9,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.end,
                    crossAxisAlignment: pw.CrossAxisAlignment.center,
                    children: [
                      pw.Text(
                        invoice.documentTitle.toUpperCase(),
                        style: pw.TextStyle(
                          color: primaryColor,
                          fontSize: 18,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.SizedBox(width: 6),
                      _buildPdfStatusPill(invoice, secondaryColor, isSwahili),
                    ],
                  ),
                  pw.SizedBox(height: 6),
                  _buildPdfMetaPair(
                    isSwahili ? 'Na. ya Ankara:' : 'Invoice No:',
                    '#$invNumber',
                  ),
                  _buildPdfMetaPair(
                    isSwahili ? 'Tarehe:' : 'Issue Date:',
                    dateFmt.format(invoice.issueDate.toLocal()),
                  ),
                  if (invoice.dueDate != null)
                    _buildPdfMetaPair(
                      isSwahili ? 'Mwisho:' : 'Due Date:',
                      dateFmt.format(invoice.dueDate!.toLocal()),
                    ),
                  if (invoice.paymentTerms != null &&
                      invoice.paymentTerms!.trim().isNotEmpty)
                    _buildPdfMetaPair(
                      isSwahili ? 'Masharti:' : 'Terms:',
                      invoice.paymentTerms!.trim(),
                    ),
                  if (invoice.referenceNumber != null &&
                      invoice.referenceNumber!.trim().isNotEmpty)
                    _buildPdfMetaPair(
                      isSwahili ? 'Kumbukumbu:' : 'Ref / PO:',
                      invoice.referenceNumber!.trim(),
                    ),
                ],
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 10),
        pw.Divider(color: _slate200, thickness: 0.7),
        pw.SizedBox(height: 10),
      ] else ...[
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Row(
              children: [
                pw.Text(
                  invoice.documentTitle.toUpperCase(),
                  style: pw.TextStyle(
                    color: primaryColor,
                    fontSize: 16,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(width: 6),
                _buildPdfStatusPill(invoice, secondaryColor, isSwahili),
              ],
            ),
            pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                _buildPdfMetaPair('Invoice No:', '#$invNumber'),
                _buildPdfMetaPair(
                  'Issue Date:',
                  dateFmt.format(invoice.issueDate.toLocal()),
                ),
              ],
            ),
          ],
        ),
        pw.SizedBox(height: 10),
      ],

      // Bill To Card + Right-Side Billing Currency Badge
      pw.ClipRRect(
        horizontalRadius: 6,
        verticalRadius: 6,
        child: pw.Container(
          decoration: pw.BoxDecoration(
            color: _slate50,
            border: pw.Border(
              left: pw.BorderSide(color: primaryColor, width: 3.5),
              top: const pw.BorderSide(color: _slate200, width: 0.6),
              right: const pw.BorderSide(color: _slate200, width: 0.6),
              bottom: const pw.BorderSide(color: _slate200, width: 0.6),
            ),
          ),
          padding: const pw.EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 10,
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      isSwahili
                          ? 'KWA MTEJA (BILL TO)'
                          : 'BILL TO (RECEIVER)',
                      style: pw.TextStyle(
                        color: _slate500,
                        fontSize: 7.5,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 2),
                    pw.Text(
                      invoice.customerLabel,
                      style: pw.TextStyle(
                        color: primaryColor,
                        fontSize: 12,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    if (billToMetaParts.isNotEmpty)
                      pw.Padding(
                        padding: const pw.EdgeInsets.only(top: 1.5),
                        child: pw.Text(
                          billToMetaParts.join(' | '),
                          style: const pw.TextStyle(
                            color: _slate700,
                            fontSize: 8.5,
                          ),
                        ),
                      ),
                    if ((invoice.customerPhone?.trim().isNotEmpty ?? false) ||
                        (invoice.customerEmail?.trim().isNotEmpty ?? false) ||
                        (invoice.customerTin?.trim().isNotEmpty ?? false) ||
                        (invoice.customerVrn?.trim().isNotEmpty ?? false))
                      pw.Padding(
                        padding: const pw.EdgeInsets.only(top: 2),
                        child: pw.Wrap(
                          spacing: 10,
                          children: [
                            if (invoice.customerPhone != null &&
                                invoice.customerPhone!.trim().isNotEmpty)
                              pw.Text(
                                'Tel: ${invoice.customerPhone!.trim()}',
                                style: const pw.TextStyle(
                                  color: _slate700,
                                  fontSize: 8,
                                ),
                              ),
                            if (invoice.customerEmail != null &&
                                invoice.customerEmail!.trim().isNotEmpty)
                              pw.Text(
                                invoice.customerEmail!.trim(),
                                style: const pw.TextStyle(
                                  color: _slate700,
                                  fontSize: 8,
                                ),
                              ),
                            if (invoice.customerTin != null &&
                                invoice.customerTin!.trim().isNotEmpty)
                              pw.Text(
                                'TIN: ${invoice.customerTin!.trim()}',
                                style: pw.TextStyle(
                                  color: secondaryColor,
                                  fontSize: 8,
                                  fontWeight: pw.FontWeight.bold,
                                ),
                              ),
                            if (invoice.customerVrn != null &&
                                invoice.customerVrn!.trim().isNotEmpty)
                              pw.Text(
                                'VRN: ${invoice.customerVrn!.trim()}',
                                style: pw.TextStyle(
                                  color: secondaryColor,
                                  fontSize: 8,
                                  fontWeight: pw.FontWeight.bold,
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              pw.SizedBox(width: 10),
              _buildPdfBillingCurrencyPill(currency, isSwahili),
            ],
          ),
        ),
      ),
      pw.SizedBox(height: 14),

      // 6-Column Itemised Table
      _buildPdfCorporateItemsTable(
        invoice: invoice,
        primaryColor: primaryColor,
        currency: currency,
        isSwahili: isSwahili,
      ),
      pw.SizedBox(height: 12),

      // Compact Right-Aligned Totals Card
      _buildPdfRightAlignedSummaryCard(
        invoice: invoice,
        primaryColor: primaryColor,
        fmtMoney: fmtMoney,
        isSwahili: isSwahili,
      ),
      pw.SizedBox(height: 16),

      // 2-Column Split: Payment / History / Settlement (Left) + Centered Floating Stamp (Right)
      _buildPdfLowerPaymentAndStampSplit(
        invoice: invoice,
        invNumber: invNumber,
        paymentDisplay: paymentDisplay,
        paymentInstructions: paymentInstructions,
        notesAndTerms: notesAndTerms,
        currency: currency,
        isSwahili: isSwahili,
        primaryColor: primaryColor,
        signatureImage: signatureImage,
        signatoryName: signatoryName,
        signatoryTitle: signatoryTitle,
      ),
      pw.SizedBox(height: 14),

      // Bottom Verification Dashed Footer Bar
      _buildPdfDashedVerificationFooter(
        invNumber: invNumber,
        qrData: qrData,
        isSwahili: isSwahili,
      ),
    ];
  }

  pw.Widget _buildPdfMetaPair(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 1.5),
      child: pw.Row(
        mainAxisSize: pw.MainAxisSize.min,
        children: [
          pw.Text(
            '$label  ',
            style: const pw.TextStyle(color: _slate500, fontSize: 8.5),
          ),
          pw.Text(
            value,
            style: pw.TextStyle(
              color: _defaultPrimary,
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _buildPdfStatusPill(
    CustomerInvoice invoice,
    PdfColor secondaryColor,
    bool isSwahili,
  ) {
    PdfColor bg = const PdfColor.fromInt(0xFFFEF3C7);
    PdfColor border = const PdfColor.fromInt(0xFFF59E0B);
    PdfColor fg = _amber700;
    String text = isSwahili ? 'INASUBIRI' : 'UNPAID';

    if (invoice.status == InvoiceStatus.paid) {
      bg = const PdfColor.fromInt(0xFFDCFCE7);
      border = const PdfColor.fromInt(0xFF4ADE80);
      fg = _green700;
      text = isSwahili ? 'IMELIPWA' : 'PAID';
    } else if (invoice.status == InvoiceStatus.partiallyPaid) {
      bg = const PdfColor.fromInt(0xFFF1F5F9);
      border = secondaryColor;
      fg = secondaryColor;
      text = isSwahili ? 'IMELIPWA NUSU' : 'PARTIAL';
    } else if (invoice.status == InvoiceStatus.voided) {
      bg = _slate100;
      border = _slate200;
      fg = _slate500;
      text = isSwahili ? 'IMEFUTWA' : 'VOID';
    } else if (invoice.isOverdue) {
      bg = const PdfColor.fromInt(0xFFFEE2E2);
      border = const PdfColor.fromInt(0xFFF87171);
      fg = _red700;
      text = isSwahili ? 'IMECHELEWA' : 'OVERDUE';
    }

    return pw.Container(
      padding: const pw.EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: pw.BoxDecoration(
        color: bg,
        borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
        border: pw.Border.all(color: border, width: 0.7),
      ),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          color: fg,
          fontSize: 7.5,
          fontWeight: pw.FontWeight.bold,
        ),
      ),
    );
  }

  pw.Widget _buildPdfBillingCurrencyPill(String currency, bool isSwahili) {
    final pillText = InvoiceTemplateHelpers.formatBillingCurrencyPill(currency);
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.end,
      children: [
        pw.Text(
          isSwahili ? 'SARUFI YA MALIPO' : 'BILLING CURRENCY',
          style: pw.TextStyle(
            color: _slate500,
            fontSize: 6.5,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
        pw.SizedBox(height: 2),
        pw.Container(
          padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: pw.BoxDecoration(
            color: PdfColors.white,
            borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
            border: pw.Border.all(color: _slate200, width: 0.6),
          ),
          child: pw.Text(
            pillText,
            style: pw.TextStyle(
              color: _defaultPrimary,
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  pw.Widget _buildPdfCorporateItemsTable({
    required CustomerInvoice invoice,
    required PdfColor primaryColor,
    required String currency,
    required bool isSwahili,
    bool darkHeader = true,
    bool borderedGrid = false,
  }) {
    final isLightHeader = !darkHeader || primaryColor.luminance > 0.55;
    final headerBg = borderedGrid
        ? _slate100
        : (darkHeader ? primaryColor : _slate50);
    final headerFg =
        (darkHeader && !borderedGrid && !isLightHeader) ? PdfColors.white : _defaultPrimary;

    return pw.Table(
      border: borderedGrid
          ? pw.TableBorder.all(color: primaryColor, width: 0.6)
          : pw.TableBorder(
              top: pw.BorderSide(color: _slate200, width: 0.6),
              bottom: pw.BorderSide(color: _slate200, width: 0.6),
              left: pw.BorderSide(color: _slate200, width: 0.6),
              right: pw.BorderSide(color: _slate200, width: 0.6),
              horizontalInside: pw.BorderSide(color: _slate200, width: 0.5),
            ),
      columnWidths: const {
        0: pw.FixedColumnWidth(22),
        1: pw.FlexColumnWidth(3.8),
        2: pw.FlexColumnWidth(1.1),
        3: pw.FlexColumnWidth(1.0),
        4: pw.FlexColumnWidth(1.6),
        5: pw.FlexColumnWidth(1.6),
      },
      children: [
        pw.TableRow(
          decoration: pw.BoxDecoration(color: headerBg),
          children: [
            _pdfTableHeaderCell('#', headerFg, pw.TextAlign.left),
            _pdfTableHeaderCell(
              isSwahili ? 'MAELEZO YA BIDHAA' : 'ITEM DESCRIPTION',
              headerFg,
              pw.TextAlign.left,
            ),
            _pdfTableHeaderCell(
              isSwahili ? 'KIPIMO' : 'UNIT',
              headerFg,
              pw.TextAlign.center,
            ),
            _pdfTableHeaderCell(
              isSwahili ? 'IDADI' : 'QTY',
              headerFg,
              pw.TextAlign.right,
            ),
            _pdfTableHeaderCell(
              isSwahili ? 'BEI ($currency)' : 'UNIT PRICE ($currency)',
              headerFg,
              pw.TextAlign.right,
            ),
            _pdfTableHeaderCell(
              isSwahili ? 'JUMLA ($currency)' : 'LINE TOTAL ($currency)',
              headerFg,
              pw.TextAlign.right,
            ),
          ],
        ),
        for (var i = 0; i < invoice.lines.length; i++)
          _buildPdfItemRow(
            index: i,
            line: invoice.lines[i],
            isSwahili: isSwahili,
          ),
      ],
    );
  }

  pw.Widget _pdfTableHeaderCell(
    String text,
    PdfColor color,
    pw.TextAlign align,
  ) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 7),
      child: pw.Text(
        text,
        textAlign: align,
        style: pw.TextStyle(
          color: color,
          fontSize: 7.5,
          fontWeight: pw.FontWeight.bold,
        ),
      ),
    );
  }

  pw.TableRow _buildPdfItemRow({
    required int index,
    required InvoiceLine line,
    required bool isSwahili,
  }) {
    final split = InvoiceTemplateHelpers.splitLineDescription(line.description);
    final unit =
        line.unitOfMeasure.trim().isNotEmpty ? line.unitOfMeasure.trim() : 'Pcs';

    return pw.TableRow(
      decoration: pw.BoxDecoration(
        color: index.isEven ? PdfColors.white : _slate50,
      ),
      verticalAlignment: pw.TableCellVerticalAlignment.middle,
      children: [
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 7),
          child: pw.Text(
            '${index + 1}',
            style: const pw.TextStyle(color: _slate500, fontSize: 8.5),
          ),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 7),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                split.title,
                style: pw.TextStyle(
                  color: _defaultPrimary,
                  fontSize: 9,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              if (split.subtitle != null)
                pw.Padding(
                  padding: const pw.EdgeInsets.only(top: 1.5),
                  child: pw.Text(
                    split.subtitle!,
                    style: const pw.TextStyle(color: _slate500, fontSize: 7.5),
                  ),
                ),
              if (line.discountAmount > 0)
                pw.Padding(
                  padding: const pw.EdgeInsets.only(top: 1.5),
                  child: pw.Text(
                    '${isSwahili ? "Punguzo" : "Disc"}: -${InvoiceTemplateHelpers.formatTwoDecimals(line.discountAmount)}',
                    style: const pw.TextStyle(color: _amber700, fontSize: 7.5),
                  ),
                ),
            ],
          ),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 7),
          child: pw.Text(
            unit,
            textAlign: pw.TextAlign.center,
            style: const pw.TextStyle(color: _slate700, fontSize: 8.5),
          ),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 7),
          child: pw.Text(
            InvoiceTemplateHelpers.formatTwoDecimals(line.quantity),
            textAlign: pw.TextAlign.right,
            style: const pw.TextStyle(color: _slate700, fontSize: 8.5),
          ),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 7),
          child: pw.Text(
            InvoiceTemplateHelpers.formatTwoDecimals(line.unitPrice),
            textAlign: pw.TextAlign.right,
            style: const pw.TextStyle(color: _slate700, fontSize: 8.5),
          ),
        ),
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 7),
          child: pw.Text(
            InvoiceTemplateHelpers.formatTwoDecimals(line.lineTotal),
            textAlign: pw.TextAlign.right,
            style: pw.TextStyle(
              color: _defaultPrimary,
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }

  pw.Widget _buildPdfRightAlignedSummaryCard({
    required CustomerInvoice invoice,
    required PdfColor primaryColor,
    required String Function(double) fmtMoney,
    required bool isSwahili,
  }) {
    final isSettled =
        invoice.status == InvoiceStatus.paid || invoice.balanceDue <= 0.005;
    final barBg = isSettled ? _defaultPrimary : _amber700;

    return pw.Align(
      alignment: pw.Alignment.centerRight,
      child: pw.Container(
        width: 225,
        decoration: pw.BoxDecoration(
          color: PdfColors.white,
          borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
          border: pw.Border.all(color: _slate200, width: 0.6),
        ),
        child: pw.Column(
          children: [
            pw.Padding(
              padding: const pw.EdgeInsets.fromLTRB(10, 8, 10, 7),
              child: pw.Column(
                children: [
                  _buildTotalRow(
                    isSwahili ? 'Jumla Ndogo:' : 'Subtotal',
                    fmtMoney(invoice.subtotal),
                  ),
                  if (invoice.discountAmount > 0)
                    _buildTotalRow(
                      isSwahili ? 'Punguzo:' : 'Discount',
                      '- ${fmtMoney(invoice.discountAmount)}',
                      valueColor: _amber700,
                    ),
                  if (invoice.taxAmount > 0 || invoice.isTaxInvoice)
                    _buildTotalRow(
                      isSwahili ? 'VAT / Kodi:' : 'Tax / VAT',
                      fmtMoney(invoice.taxAmount),
                      valueColor: primaryColor,
                    ),
                  pw.Divider(color: _slate200, thickness: 0.5),
                  _buildTotalRow(
                    isSwahili ? 'Jumla Kuu:' : 'Total Amount',
                    fmtMoney(invoice.totalAmount),
                    isBold: true,
                    fontSize: 9.5,
                    valueColor: _defaultPrimary,
                  ),
                  _buildTotalRow(
                    isSwahili ? 'Kiasi Kilicholipwa:' : 'Amount Paid',
                    invoice.amountPaid > 0
                        ? '- ${fmtMoney(invoice.amountPaid)}'
                        : fmtMoney(0),
                    isBold: invoice.amountPaid > 0,
                    valueColor: invoice.amountPaid > 0 ? _green700 : _slate700,
                  ),
                ],
              ),
            ),
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 7,
              ),
              decoration: pw.BoxDecoration(
                color: barBg,
                borderRadius: const pw.BorderRadius.vertical(
                  bottom: pw.Radius.circular(5),
                ),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    isSwahili ? 'Salio la Kulipwa' : 'Balance Due',
                    style: pw.TextStyle(
                      color: PdfColors.white,
                      fontSize: 9.5,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Text(
                    fmtMoney(invoice.balanceDue < 0 ? 0 : invoice.balanceDue),
                    style: pw.TextStyle(
                      color: PdfColors.white,
                      fontSize: 10.5,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  pw.Widget _buildPdfLowerPaymentAndStampSplit({
    required CustomerInvoice invoice,
    required String invNumber,
    required StructuredPaymentDisplay paymentDisplay,
    required String paymentInstructions,
    required String notesAndTerms,
    required String currency,
    required bool isSwahili,
    required PdfColor primaryColor,
    required pw.MemoryImage? signatureImage,
    required String signatoryName,
    required String signatoryTitle,
  }) {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.end,
      children: [
        pw.Expanded(
          flex: 11,
          child: _buildPdfPaymentAndSettlementLeftColumn(
            invoice: invoice,
            invNumber: invNumber,
            paymentDisplay: paymentDisplay,
            paymentInstructions: paymentInstructions,
            notesAndTerms: notesAndTerms,
            currency: currency,
            isSwahili: isSwahili,
          ),
        ),
        pw.SizedBox(width: 14),
        pw.Expanded(
          flex: 8,
          child: _buildPdfHandStampedSignatoryBlock(
            signatureImage: signatureImage,
            signatoryName: signatoryName,
            signatoryTitle: signatoryTitle,
            footerCaption: signatoryTitle,
            primaryColor: primaryColor,
            lineColor: _slate700,
            alignCenter: true,
            seed: invoice.displayNumber(),
            stampHeight: 82,
            stampMaxWidth: 128,
          ),
        ),
      ],
    );
  }

  pw.Widget _buildPdfPaymentAndSettlementLeftColumn({
    required CustomerInvoice invoice,
    required String invNumber,
    required StructuredPaymentDisplay paymentDisplay,
    required String paymentInstructions,
    required String notesAndTerms,
    required String currency,
    required bool isSwahili,
  }) {
    final isPaid = invoice.status == InvoiceStatus.paid ||
        (invoice.balanceDue <= 0.005 && invoice.amountPaid > 0);
    final effectiveNotes = notesAndTerms.isNotEmpty
        ? notesAndTerms
        : (isSwahili
            ? 'Asante kwa biashara yako. Taja namba ya ankara #$invNumber kama kumbukumbu ya malipo.'
            : 'Thank you for your business. Please quote Invoice #$invNumber as your payment reference for all inquiries or remittances.');

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        if (invoice.payments.isNotEmpty) ...[
          _buildPdfPaymentHistoryTable(
            invoice: invoice,
            numFmt: NumberFormat('#,##0.00', 'en_US'),
            currency: currency,
            isSwahili: isSwahili,
          ),
          pw.SizedBox(height: 10),
        ],
        pw.Text(
          isSwahili ? 'MASHARTI NA MAELEZO' : 'TERMS & NOTES',
          style: pw.TextStyle(
            color: _slate500,
            fontSize: 7.5,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
        pw.SizedBox(height: 3),
        pw.Text(
          effectiveNotes,
          style: const pw.TextStyle(
            color: _slate700,
            fontSize: 8.5,
            lineSpacing: 1.5,
          ),
        ),
        pw.SizedBox(height: 10),
        if (isPaid)
          pw.Container(
            padding: const pw.EdgeInsets.all(9),
            decoration: pw.BoxDecoration(
              color: const PdfColor.fromInt(0xFFF0FDF4),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
              border: pw.Border.all(
                color: const PdfColor.fromInt(0xFF86EFAC),
                width: 0.7,
              ),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  isSwahili
                      ? 'Uthibitisho wa Malipo'
                      : 'Settlement Confirmation',
                  style: pw.TextStyle(
                    color: _green700,
                    fontSize: 8.5,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 3),
                pw.Text(
                  paymentDisplay.settlementConfirmationMessage(
                    invoice,
                    isSwahili: isSwahili,
                    separator: ' | ',
                  ),
                  style: const pw.TextStyle(
                    color: PdfColor.fromInt(0xFF166534),
                    fontSize: 8,
                    lineSpacing: 1.4,
                  ),
                ),
              ],
            ),
          )
        else
          pw.Container(
            padding: const pw.EdgeInsets.all(9),
            decoration: pw.BoxDecoration(
              color: const PdfColor.fromInt(0xFFFFFBEB),
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
              border: pw.Border.all(
                color: const PdfColor.fromInt(0xFFFDE68A),
                width: 0.7,
              ),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  isSwahili
                      ? 'MAELEKEZO YA MALIPO (BENKI / SIMU)'
                      : 'PAYMENT INSTRUCTIONS (BANK TRANSFER)',
                  style: pw.TextStyle(
                    color: _amber700,
                    fontSize: 7.5,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 4),
                if (paymentDisplay.hasBankGrid) ...[
                  pw.Wrap(
                    spacing: 14,
                    runSpacing: 3,
                    children: [
                      if (paymentDisplay.bankName != null)
                        _pdfBankDetailPair(
                          isSwahili ? 'Benki:' : 'Bank Name:',
                          paymentDisplay.bankName!,
                        ),
                      if (paymentDisplay.accountName != null)
                        _pdfBankDetailPair(
                          isSwahili ? 'Jina la Akaunti:' : 'Account Name:',
                          paymentDisplay.accountName!,
                        ),
                      if (paymentDisplay.accountNumber != null)
                        _pdfBankDetailPair(
                          isSwahili ? 'Namba ya Akaunti:' : 'Account No:',
                          paymentDisplay.accountNumber!,
                        ),
                      if (paymentDisplay.branchOrSwift != null)
                        _pdfBankDetailPair(
                          'SWIFT:',
                          paymentDisplay.branchOrSwift!,
                        ),
                    ],
                  ),
                  if (paymentDisplay.mobileMoneyDetails != null) ...[
                    pw.SizedBox(height: 3),
                    pw.Text(
                      'Mobile Money: ${paymentDisplay.mobileMoneyDetails}',
                      style: const pw.TextStyle(
                        color: PdfColor.fromInt(0xFF78350F),
                        fontSize: 8,
                      ),
                    ),
                  ],
                ] else
                  pw.Text(
                    paymentInstructions,
                    style: const pw.TextStyle(
                      color: PdfColor.fromInt(0xFF78350F),
                      fontSize: 8,
                      lineSpacing: 1.4,
                    ),
                  ),
                pw.SizedBox(height: 4),
                pw.Text(
                  isSwahili
                      ? 'Taja namba ya ankara #$invNumber unapofanya malipo.'
                      : 'Please quote Invoice #$invNumber when making payment.',
                  style: pw.TextStyle(
                    color: const PdfColor.fromInt(0xFF92400E),
                    fontSize: 7.5,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  pw.Widget _pdfBankDetailPair(String label, String value) {
    return pw.Row(
      mainAxisSize: pw.MainAxisSize.min,
      children: [
        pw.Text(
          '$label ',
          style: const pw.TextStyle(
            color: PdfColor.fromInt(0xFF78350F),
            fontSize: 8,
          ),
        ),
        pw.Text(
          value,
          style: pw.TextStyle(
            color: const PdfColor.fromInt(0xFF451A03),
            fontSize: 8,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
      ],
    );
  }

  pw.Widget _buildPdfDashedVerificationFooter({
    required String invNumber,
    required String qrData,
    required bool isSwahili,
  }) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        pw.Divider(
          color: const PdfColor.fromInt(0xFFCBD5E1),
          thickness: 0.7,
          borderStyle: pw.BorderStyle.dashed,
        ),
        pw.SizedBox(height: 6),
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            pw.Container(
              width: 34,
              height: 34,
              padding: const pw.EdgeInsets.all(2),
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: _slate200, width: 0.6),
                borderRadius:
                    const pw.BorderRadius.all(pw.Radius.circular(4)),
              ),
              child: pw.BarcodeWidget(
                barcode: pw.Barcode.qrCode(),
                data: qrData,
              ),
            ),
            pw.SizedBox(width: 8),
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    isSwahili
                        ? 'Skani kuhakiki hati'
                        : 'Scan to verify document',
                    style: pw.TextStyle(
                      color: _defaultPrimary,
                      fontSize: 8.5,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 1),
                  pw.Text(
                    'ID: $invNumber | ${isSwahili ? "Risiti Iliyothibitishwa Kidijitali" : "Digitally verified receipt"}',
                    style: const pw.TextStyle(
                      color: _slate500,
                      fontSize: 7.5,
                    ),
                  ),
                ],
              ),
            ),
            pw.Text(
              'Generated by Jolinx Business OS',
              style: const pw.TextStyle(
                color: PdfColor.fromInt(0xFF94A3B8),
                fontSize: 7.5,
              ),
            ),
          ],
        ),
      ],
    );
  }

  pw.Widget _buildPdfHandStampedSignatoryBlock({
    String? headerText,
    PdfColor headerColor = _slate500,
    double headerFontSize = 8,
    required pw.MemoryImage? signatureImage,
    required String signatoryName,
    required String signatoryTitle,
    String? footerCaption,
    required PdfColor primaryColor,
    PdfColor lineColor = _slate700,
    bool alignRight = false,
    bool alignCenter = false,
    required String seed,
    double stampHeight = 76,
    double stampMaxWidth = 124,
    double? lineWidth,
    bool showItalicNameWhenNoImage = false,
  }) {
    final hasStamp = signatureImage != null;
    // PDF Y-axis points upward, so negate screen angle for matching visual tilt.
    final pdfAngle = -LogoPickerService.stampRotationRadians(seed);
    final crossAlign = alignCenter
        ? pw.CrossAxisAlignment.center
        : (alignRight ? pw.CrossAxisAlignment.end : pw.CrossAxisAlignment.start);
    final stackAlign = alignCenter
        ? pw.Alignment.topCenter
        : (alignRight ? pw.Alignment.topRight : pw.Alignment.topLeft);
    final effectiveLineWidth =
        lineWidth ?? (alignCenter ? 156.0 : double.infinity);

    return pw.Column(
      mainAxisSize: pw.MainAxisSize.min,
      crossAxisAlignment: crossAlign,
      children: [
        if (headerText != null && headerText.trim().isNotEmpty) ...[
          pw.Text(
            headerText,
            style: pw.TextStyle(
              color: headerColor,
              fontSize: headerFontSize,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: hasStamp ? 4 : 6),
        ],
        pw.Stack(
          overflow: pw.Overflow.visible,
          alignment: stackAlign,
          children: [
            pw.Column(
              mainAxisSize: pw.MainAxisSize.min,
              crossAxisAlignment: crossAlign,
              children: [
                if (hasStamp)
                  pw.SizedBox(
                    height: stampHeight * (alignCenter ? 0.85 : 0.72),
                  )
                else if (showItalicNameWhenNoImage &&
                    signatoryName.trim().isNotEmpty)
                  pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(vertical: 6),
                    child: pw.Text(
                      signatoryName,
                      style: pw.TextStyle(
                        color: _defaultPrimary,
                        fontSize: 13,
                        fontWeight: pw.FontWeight.bold,
                        fontStyle: pw.FontStyle.italic,
                      ),
                    ),
                  )
                else
                  pw.SizedBox(height: 28),
                pw.Container(
                  width: effectiveLineWidth,
                  height: 0.8,
                  color: lineColor,
                ),
                pw.SizedBox(height: 4),
                if (signatoryName.trim().isNotEmpty &&
                    !(showItalicNameWhenNoImage && !hasStamp))
                  pw.Text(
                    signatoryName,
                    style: pw.TextStyle(
                      color: primaryColor,
                      fontSize: 9.5,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                pw.Text(
                  footerCaption ?? signatoryTitle,
                  textAlign: alignCenter
                      ? pw.TextAlign.center
                      : (alignRight
                          ? pw.TextAlign.right
                          : pw.TextAlign.left),
                  style: pw.TextStyle(
                    color: _slate700,
                    fontSize: 8.5,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ],
            ),
            if (hasStamp)
              pw.Positioned(
                top: alignCenter ? -2 : -3,
                left: alignRight ? null : (alignCenter ? 0 : 4),
                right: alignRight ? 4 : (alignCenter ? 0 : null),
                child: pw.Center(
                  child: pw.Transform.rotate(
                    angle: pdfAngle,
                    alignment: pw.Alignment.center,
                    child: pw.Opacity(
                      opacity: 0.86,
                      child: pw.Container(
                        constraints: pw.BoxConstraints(
                          maxHeight: stampHeight,
                          maxWidth: stampMaxWidth,
                        ),
                        child: pw.Image(
                          signatureImage,
                          fit: pw.BoxFit.contain,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }

  // =========================================================================
  // 2. INVOICE - 80MM CONTINUOUS THERMAL ROLL PROFILE
  // =========================================================================

  Future<Uint8List> generateInvoiceThermal80mm({
    required CustomerInvoice invoice,
    Organization? organization,
    bool isSwahili = false,
  }) async {
    final String orgName =
        (organization?.name != null && organization!.name!.trim().isNotEmpty)
            ? organization.name!.trim()
            : 'Biashara Yetu';
    final currency = invoice.currency.isNotEmpty ? invoice.currency : 'TZS';
    final invNumber = invoice.displayNumber(organization?.invoicePrefix);

    final document = pw.Document(
      title: '${invoice.documentTitle} $invNumber',
      author: orgName,
      creator: 'Jolinx Business OS',
    );

    final dateFmt = DateFormat('dd/MM/yyyy HH:mm');
    final numFmt = CurrencyRegistry.numberFormatFor(currency);
    String fmtMoney(double amount) =>
        CurrencyRegistry.formatAmount(amount, currencyCode: currency);
    final paymentDisplay = InvoiceTemplateHelpers.resolveStructuredPayment(
      invoice,
      organization,
      isSwahili: isSwahili,
    );
    final paymentInstructions = paymentDisplay.fallbackInstructions;
    final signatureImage = _decodeLogo(organization?.signatureBase64);
    final isPaid = invoice.status == InvoiceStatus.paid ||
        (invoice.balanceDue <= 0.005 && invoice.amountPaid > 0);

    final verificationBaseUrl = () {
      try {
        return AppConfig.instance.publicVerificationBaseUrl;
      } catch (_) {
        return 'https://api.jolinx.org/v';
      }
    }();
    final qrData = '$verificationBaseUrl/${invoice.effectiveVerificationToken}';

    document.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.roll80,
        margin: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            // Store Title
            pw.Text(
              orgName.toUpperCase(),
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
            ),
            if (organization?.address != null &&
                organization!.address!.isNotEmpty)
              pw.Text(organization.address!,
                  textAlign: pw.TextAlign.center,
                  style: const pw.TextStyle(fontSize: 8)),
            if (organization?.phone != null && organization!.phone!.isNotEmpty)
              pw.Text('Tel: ${organization.phone!}',
                  style: const pw.TextStyle(fontSize: 8)),
            if (organization?.taxId != null && organization!.taxId!.isNotEmpty)
              pw.Text('TIN: ${organization.taxId!}',
                  style: pw.TextStyle(
                      fontSize: 8, fontWeight: pw.FontWeight.bold)),
            if (organization?.vrn != null && organization!.vrn!.isNotEmpty)
              pw.Text('VRN: ${organization.vrn!}',
                  style: pw.TextStyle(
                      fontSize: 8, fontWeight: pw.FontWeight.bold)),

            pw.SizedBox(height: 4),
            _buildThermalDashedLine(),
            pw.SizedBox(height: 4),

            // Document Title & Number
            pw.Text(
              '${invoice.documentTitle} #$invNumber',
              style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
            ),
            pw.Text(
              dateFmt.format(invoice.issueDate.toLocal()),
              style: const pw.TextStyle(fontSize: 8),
            ),
            pw.Text(
              '${isSwahili ? "Mteja" : "Client"}: ${invoice.customerLabel}',
              textAlign: pw.TextAlign.center,
              style:
                  pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold),
            ),
            if (invoice.customerPhone != null &&
                invoice.customerPhone!.trim().isNotEmpty)
              pw.Text(
                'Tel: ${invoice.customerPhone!.trim()}',
                style: const pw.TextStyle(fontSize: 7.5),
              ),
            if (invoice.customerAddress != null &&
                invoice.customerAddress!.trim().isNotEmpty)
              pw.Text(
                invoice.customerAddress!.trim(),
                textAlign: pw.TextAlign.center,
                style: const pw.TextStyle(fontSize: 7.5),
              ),
            if (invoice.customerTin != null &&
                invoice.customerTin!.trim().isNotEmpty)
              pw.Text(
                'TIN: ${invoice.customerTin!.trim()}',
                style: pw.TextStyle(
                  fontSize: 7.5,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            if (invoice.customerVrn != null &&
                invoice.customerVrn!.trim().isNotEmpty)
              pw.Text(
                'VRN: ${invoice.customerVrn!.trim()}',
                style: pw.TextStyle(
                  fontSize: 7.5,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),

            pw.SizedBox(height: 4),
            _buildThermalDashedLine(),
            pw.SizedBox(height: 4),

            // Line Items
            for (final line in invoice.lines) ...[
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Expanded(
                    child: pw.Text(
                      InvoiceTemplateHelpers.splitLineDescription(
                        line.description,
                      ).title,
                      style: pw.TextStyle(
                          fontSize: 8, fontWeight: pw.FontWeight.bold),
                      maxLines: 2,
                    ),
                  ),
                  pw.Text(
                    numFmt.format(line.lineTotal),
                    style: pw.TextStyle(
                        fontSize: 8, fontWeight: pw.FontWeight.bold),
                  ),
                ],
              ),
              if (InvoiceTemplateHelpers.splitLineDescription(
                    line.description,
                  ).subtitle !=
                  null)
                pw.Align(
                  alignment: pw.Alignment.centerLeft,
                  child: pw.Text(
                    InvoiceTemplateHelpers.splitLineDescription(
                      line.description,
                    ).subtitle!,
                    style: const pw.TextStyle(fontSize: 7, color: _slate500),
                  ),
                ),
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text(
                    '${numFmt.format(line.quantity)} ${line.unitOfMeasure} @ ${numFmt.format(line.unitPrice)}',
                    style: const pw.TextStyle(fontSize: 7.5, color: _slate500),
                  ),
                  if (line.discountAmount > 0)
                    pw.Text(
                      'Disc: -${numFmt.format(line.discountAmount)}',
                      style: const pw.TextStyle(fontSize: 7, color: _red700),
                    ),
                ],
              ),
              pw.SizedBox(height: 3),
            ],

            pw.SizedBox(height: 4),
            _buildThermalDashedLine(),
            pw.SizedBox(height: 4),

            // Totals
            _buildThermalRow('Subtotal:', fmtMoney(invoice.subtotal)),
            if (invoice.discountAmount > 0)
              _buildThermalRow(
                  'Discount:', '-${fmtMoney(invoice.discountAmount)}'),
            if (invoice.taxAmount > 0 || invoice.isTaxInvoice)
              _buildThermalRow('VAT @ 18%:', fmtMoney(invoice.taxAmount)),
            _buildThermalRow('TOTAL:', fmtMoney(invoice.totalAmount),
                isBold: true, fontSize: 10),
            if (invoice.amountPaid > 0)
              _buildThermalRow('Paid:', fmtMoney(invoice.amountPaid)),
            _buildThermalRow('BAL DUE:', fmtMoney(invoice.balanceDue),
                isBold: true, fontSize: 9.5),

            if (invoice.payments.isNotEmpty) ...[
              pw.SizedBox(height: 4),
              _buildThermalDashedLine(),
              pw.SizedBox(height: 3),
              pw.Text(
                isSwahili ? 'STAKABADHI ZA MALIPO:' : 'PAYMENTS RECORDED:',
                style: pw.TextStyle(
                  fontSize: 7.5,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              for (final p in invoice.payments)
                pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(vertical: 1),
                  child: pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Expanded(
                        child: pw.Text(
                          '${p.method}${p.reference != null ? " (${p.reference})" : ""}',
                          style: const pw.TextStyle(fontSize: 7),
                          maxLines: 1,
                        ),
                      ),
                      pw.Text(
                        fmtMoney(p.amount),
                        style: pw.TextStyle(
                          fontSize: 7,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
            ],

            if (isPaid) ...[
              pw.SizedBox(height: 4),
              _buildThermalDashedLine(),
              pw.SizedBox(height: 3),
              pw.Text(
                paymentDisplay.settlementConfirmationMessage(
                  invoice,
                  isSwahili: isSwahili,
                  separator: ' | ',
                ),
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(
                  fontSize: 6.5,
                  fontWeight: pw.FontWeight.bold,
                  color: _green700,
                ),
              ),
            ] else if (paymentInstructions.isNotEmpty) ...[
              pw.SizedBox(height: 4),
              _buildThermalDashedLine(),
              pw.SizedBox(height: 3),
              pw.Text(
                isSwahili ? 'MAELEKEZO YA KULIPA:' : 'PAYMENT INFO:',
                style: pw.TextStyle(
                  fontSize: 7.5,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.Text(
                paymentInstructions,
                textAlign: pw.TextAlign.center,
                style: const pw.TextStyle(fontSize: 6.5, color: _slate700),
              ),
            ],

            if (signatureImage != null) ...[
              pw.SizedBox(height: 6),
              _buildPdfHandStampedSignatoryBlock(
                signatureImage: signatureImage,
                signatoryName: '',
                signatoryTitle: isSwahili
                    ? 'Sahihi na Muhuri'
                    : 'Authorized Signature & Stamp',
                primaryColor: _defaultPrimary,
                lineColor: _slate700,
                alignCenter: true,
                lineWidth: 110,
                seed: invNumber,
                stampHeight: 54,
                stampMaxWidth: 86,
              ),
            ],

            pw.SizedBox(height: 6),
            _buildThermalDashedLine(),
            pw.SizedBox(height: 6),

            // QR Code
            pw.Container(
              width: 50,
              height: 50,
              child: pw.BarcodeWidget(
                barcode: pw.Barcode.qrCode(),
                data: qrData,
              ),
            ),
            pw.SizedBox(height: 2),
            pw.Text(
              isSwahili ? 'Skani kuhakiki ankara' : 'Scan to verify invoice',
              style: const pw.TextStyle(fontSize: 6.5, color: _slate500),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              isSwahili
                  ? 'Asante kwa Biashara Yako!'
                  : 'Thank you for your business!',
              style: const pw.TextStyle(fontSize: 8),
            ),
            pw.Text(
              'Powered by Jolinx OS',
              style: const pw.TextStyle(fontSize: 7, color: _slate500),
            ),
          ],
        ),
      ),
    );

    return document.save();
  }

  // =========================================================================
  // 3. DELIVERY NOTE - A4 CORPORATE STANDARD PROFILE
  // =========================================================================

  Future<Uint8List> generateDeliveryNoteA4({
    required DeliveryNote note,
    Organization? organization,
    String? primaryHex,
    String? secondaryHex,
    bool isSwahili = false,
  }) async {
    final primaryColor = _parseHex(primaryHex, _defaultPrimary);
    final String orgName =
        (organization?.name != null && organization!.name!.isNotEmpty)
            ? organization.name!
            : 'Biashara Yetu';

    final logoImage = _decodeLogo(organization?.logoBase64);
    final signatureImage = _decodeLogo(organization?.signatureBase64);

    final words =
        orgName.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    final initials = words.isEmpty
        ? 'JB'
        : words.length == 1
            ? (words.first.length >= 2
                ? words.first.substring(0, 2).toUpperCase()
                : words.first.toUpperCase())
            : '${words[0][0]}${words[1][0]}'.toUpperCase();

    final document = pw.Document(
      title: 'DELIVERY NOTE ${note.number}',
      author: orgName,
      creator: 'Jolinx Business OS',
    );

    final dateFmt = DateFormat('dd MMM yyyy');
    final numFmt = NumberFormat('#,##0.##');

    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (context) => [
          // Header Accent Bar
          pw.Container(
            height: 4,
            decoration: pw.BoxDecoration(
              color: primaryColor,
              borderRadius: const pw.BorderRadius.all(pw.Radius.circular(2)),
            ),
          ),
          pw.SizedBox(height: 16),

          // Header: Company Logo & Details (Left) + Document Metadata Badge (Right)
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Expanded(
                child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    if (logoImage != null)
                      pw.Container(
                        constraints: const pw.BoxConstraints(
                          maxWidth: 130,
                          maxHeight: 60,
                        ),
                        margin: const pw.EdgeInsets.only(right: 12),
                        child: pw.Image(logoImage, fit: pw.BoxFit.contain),
                      )
                    else
                      pw.Container(
                        width: 44,
                        height: 44,
                        margin: const pw.EdgeInsets.only(right: 12),
                        alignment: pw.Alignment.center,
                        decoration: pw.BoxDecoration(
                          color: primaryColor,
                          borderRadius:
                              const pw.BorderRadius.all(pw.Radius.circular(6)),
                        ),
                        child: pw.Text(
                          initials,
                          style: pw.TextStyle(
                            color: PdfColors.white,
                            fontSize: 14,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ),
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            orgName,
                            style: pw.TextStyle(
                              color: primaryColor,
                              fontSize: 16,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                          if (organization?.address?.isNotEmpty == true)
                            pw.Text(organization!.address!,
                                style: const pw.TextStyle(
                                    color: _slate500, fontSize: 8.5)),
                          if (organization?.phone?.isNotEmpty == true)
                            pw.Text('Tel: ${organization!.phone!}',
                                style: const pw.TextStyle(
                                    color: _slate500, fontSize: 8.5)),
                          if (organization?.taxId?.isNotEmpty == true)
                            pw.Text('TIN: ${organization!.taxId!}',
                                style: pw.TextStyle(
                                    color: _slate700,
                                    fontSize: 8.5,
                                    fontWeight: pw.FontWeight.bold)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              pw.SizedBox(width: 16),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: pw.BoxDecoration(
                      color: primaryColor,
                      borderRadius:
                          const pw.BorderRadius.all(pw.Radius.circular(4)),
                    ),
                    child: pw.Text(
                      isSwahili ? 'HATI YA MZIGO' : 'DELIVERY NOTE',
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 12,
                        fontWeight: pw.FontWeight.bold,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    note.number,
                    style: pw.TextStyle(
                      color: _slate700,
                      fontSize: 13,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Text(
                    '${isSwahili ? "Tarehe" : "Date"}: ${dateFmt.format(note.issueDate.toLocal())}',
                    style: const pw.TextStyle(color: _slate500, fontSize: 8.5),
                  ),
                  if (note.invoiceNumber != null &&
                      note.invoiceNumber!.isNotEmpty)
                    pw.Container(
                      margin: const pw.EdgeInsets.only(top: 3),
                      padding: const pw.EdgeInsets.symmetric(
                          horizontal: 6, vertical: 1.5),
                      decoration: const pw.BoxDecoration(
                        color: _slate100,
                        borderRadius:
                            pw.BorderRadius.all(pw.Radius.circular(3)),
                      ),
                      child: pw.Text(
                        '${isSwahili ? "Ankara" : "Invoice"}: #${note.invoiceNumber}',
                        style: pw.TextStyle(
                          color: primaryColor,
                          fontSize: 8,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 14),

          // Dual Side-by-Side Logistics Panels
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // Consignee / Deliver To
              pw.Expanded(
                child: pw.Container(
                  padding: const pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(
                    color: _slate50,
                    borderRadius:
                        const pw.BorderRadius.all(pw.Radius.circular(6)),
                    border: pw.Border.all(color: _slate200, width: 0.5),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        isSwahili
                            ? 'MPOKEA MZIGO / RECIPIENT'
                            : 'DELIVER TO / CONSIGNEE',
                        style: pw.TextStyle(
                          color: _slate500,
                          fontSize: 7.5,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.SizedBox(height: 3),
                      pw.Text(
                        note.customerName,
                        style: pw.TextStyle(
                          color: primaryColor,
                          fontSize: 11,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      if (note.customerPhone != null &&
                          note.customerPhone!.isNotEmpty)
                        pw.Text('Tel: ${note.customerPhone}',
                            style: const pw.TextStyle(
                                color: _slate700, fontSize: 8.5)),
                      if (note.deliveryAddress != null &&
                          note.deliveryAddress!.isNotEmpty)
                        pw.Text(
                          'Destination: ${note.deliveryAddress}',
                          style: const pw.TextStyle(
                              color: _slate500, fontSize: 8.5),
                        ),
                    ],
                  ),
                ),
              ),
              pw.SizedBox(width: 12),
              // Transport & Dispatch Logistics
              pw.Expanded(
                child: pw.Container(
                  padding: const pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(
                    color: _slate50,
                    borderRadius:
                        const pw.BorderRadius.all(pw.Radius.circular(6)),
                    border: pw.Border.all(color: _slate200, width: 0.5),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text(
                            isSwahili
                                ? 'USAFIRISHAJI / LOGISTICS'
                                : 'TRANSPORT & DISPATCH',
                            style: pw.TextStyle(
                              color: _slate500,
                              fontSize: 7.5,
                              fontWeight: pw.FontWeight.bold,
                            ),
                          ),
                          pw.Container(
                            padding: const pw.EdgeInsets.symmetric(
                                horizontal: 6, vertical: 1.5),
                            decoration: const pw.BoxDecoration(
                              color: _slate100,
                              borderRadius:
                                  pw.BorderRadius.all(pw.Radius.circular(3)),
                            ),
                            child: pw.Text(
                              note.status.name.toUpperCase(),
                              style: pw.TextStyle(
                                fontSize: 7.5,
                                fontWeight: pw.FontWeight.bold,
                                color: primaryColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      pw.SizedBox(height: 3),
                      if (note.vehicleNumber != null &&
                          note.vehicleNumber!.isNotEmpty)
                        pw.Text(
                          'Vehicle Reg: ${note.vehicleNumber}',
                          style: pw.TextStyle(
                            color: _slate700,
                            fontSize: 8.5,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      if (note.driverName != null &&
                          note.driverName!.isNotEmpty)
                        pw.Text(
                          'Driver: ${note.driverName}${note.driverPhone != null && note.driverPhone!.isNotEmpty ? " (${note.driverPhone})" : ""}',
                          style: const pw.TextStyle(
                              color: _slate700, fontSize: 8.5),
                        ),
                      if (note.carrierName != null &&
                          note.carrierName!.isNotEmpty)
                        pw.Text('Carrier: ${note.carrierName}',
                            style: const pw.TextStyle(
                                color: _slate500, fontSize: 8.5)),
                    ],
                  ),
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 14),

          // Items Dispatch & Verification Table
          pw.TableHelper.fromTextArray(
            headers: [
              isSwahili ? 'Na.' : 'No.',
              isSwahili ? 'Maelezo ya Bidhaa' : 'Item Description',
              isSwahili ? 'SKU / Msimbo' : 'SKU / Code',
              isSwahili ? 'Kipimo' : 'UoM',
              isSwahili ? 'Iliyoagizwa' : 'Qty Ordered',
              isSwahili ? 'Inayosafirishwa' : 'Qty Delivered',
              isSwahili ? 'Hali' : 'Status',
            ],
            data: [
              for (var i = 0; i < note.items.length; i++)
                [
                  '${i + 1}',
                  note.items[i].productName,
                  (note.items[i].sku != null &&
                          note.items[i].sku!.trim().isNotEmpty)
                      ? note.items[i].sku!.trim()
                      : '-',
                  note.items[i].unitOfMeasure,
                  numFmt.format(note.items[i].quantityOrdered),
                  numFmt.format(note.items[i].quantityToDeliver),
                  note.items[i].quantityToDeliver >=
                              note.items[i].quantityOrdered &&
                          note.items[i].quantityOrdered > 0
                      ? (isSwahili ? 'Kamilifu' : 'Complete')
                      : (isSwahili ? 'Sehemu' : 'Partial'),
                ],
            ],
            border: null,
            headerStyle: pw.TextStyle(
              color: PdfColors.white,
              fontSize: 8,
              fontWeight: pw.FontWeight.bold,
            ),
            headerDecoration: pw.BoxDecoration(color: primaryColor),
            headerHeight: 22,
            cellHeight: 22,
            cellStyle: const pw.TextStyle(color: _slate700, fontSize: 8),
            cellAlignments: {
              0: pw.Alignment.center,
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.center,
              3: pw.Alignment.center,
              4: pw.Alignment.centerRight,
              5: pw.Alignment.centerRight,
              6: pw.Alignment.center,
            },
            rowDecoration: const pw.BoxDecoration(
              border: pw.Border(
                  bottom: pw.BorderSide(color: _slate200, width: 0.5)),
            ),
          ),
          pw.SizedBox(height: 8),

          // Table Summary Strip (Total Items & Total Units)
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: const pw.BoxDecoration(
              color: _slate50,
              borderRadius: pw.BorderRadius.all(pw.Radius.circular(4)),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  '${isSwahili ? "Jumla ya Bidhaa" : "Total Line Items"}: ${note.items.length}',
                  style: const pw.TextStyle(color: _slate500, fontSize: 8),
                ),
                pw.Text(
                  '${isSwahili ? "Jumla Iliyosafirishwa" : "Total Units Delivered"}: ${numFmt.format(note.totalQuantity)}',
                  style: pw.TextStyle(
                    color: primaryColor,
                    fontSize: 8.5,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 12),

          // Special Instructions / Notes (if present)
          if (note.notes != null && note.notes!.trim().isNotEmpty) ...[
            pw.Container(
              padding:
                  const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: pw.BoxDecoration(
                color: _slate50,
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
                border: pw.Border.all(color: _slate200, width: 0.5),
              ),
              child: pw.Row(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    '${isSwahili ? "Maelekezo" : "Notes"}: ',
                    style: pw.TextStyle(
                      color: _slate700,
                      fontSize: 8,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Expanded(
                    child: pw.Text(
                      note.notes!.trim(),
                      style: const pw.TextStyle(color: _slate500, fontSize: 8),
                    ),
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 14),
          ],

          // Dual Formal Sign-off & Legal Acceptance Columns
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // Dispatched By Box
              pw.Expanded(
                child: pw.Container(
                  padding: const pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: _slate200, width: 0.5),
                    borderRadius:
                        const pw.BorderRadius.all(pw.Radius.circular(6)),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        isSwahili
                            ? 'ALIEANDAA / ALIESAFIRISHA'
                            : 'DISPATCHED BY (WAREHOUSE / DRIVER)',
                        style: pw.TextStyle(
                          color: _slate500,
                          fontSize: 7.5,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.SizedBox(height: 6),
                      pw.Text(
                        'Name: ${note.driverName ?? "________________"}',
                        style:
                            const pw.TextStyle(color: _slate700, fontSize: 8),
                      ),
                      pw.SizedBox(height: signatureImage != null ? 6 : 16),
                      pw.Stack(
                        overflow: pw.Overflow.visible,
                        children: [
                          pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.start,
                            children: [
                              if (signatureImage != null)
                                pw.SizedBox(height: 42),
                              pw.Row(
                                children: [
                                  pw.Text('Sign: ____________',
                                      style: const pw.TextStyle(
                                          color: _slate500, fontSize: 8)),
                                  pw.Spacer(),
                                  pw.Text('Date: ____________',
                                      style: const pw.TextStyle(
                                          color: _slate500, fontSize: 8)),
                                ],
                              ),
                            ],
                          ),
                          if (signatureImage != null)
                            pw.Positioned(
                              top: -4,
                              left: 16,
                              child: pw.Transform.rotate(
                                angle: -LogoPickerService.stampRotationRadians(
                                  note.number,
                                ),
                                alignment: pw.Alignment.center,
                                child: pw.Opacity(
                                  opacity: 0.86,
                                  child: pw.Container(
                                    constraints: const pw.BoxConstraints(
                                      maxHeight: 62,
                                      maxWidth: 100,
                                    ),
                                    child: pw.Image(
                                      signatureImage,
                                      fit: pw.BoxFit.contain,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              pw.SizedBox(width: 14),
              // Received In Good Condition By Box
              pw.Expanded(
                child: pw.Container(
                  padding: const pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: _slate200, width: 0.5),
                    borderRadius:
                        const pw.BorderRadius.all(pw.Radius.circular(6)),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        isSwahili
                            ? 'MPOKEA MZIGO / CONSIGNEE'
                            : 'RECEIVED IN GOOD CONDITION',
                        style: pw.TextStyle(
                          color: _slate500,
                          fontSize: 7.5,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.SizedBox(height: 3),
                      pw.Text(
                        isSwahili
                            ? 'Nathibitisha kupokea bidhaa hapo juu zikiwa salama.'
                            : 'I confirm receipt of above goods in sound order.',
                        style:
                            const pw.TextStyle(color: _slate500, fontSize: 7),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        'Receiver: ${note.recipientName ?? "________________"}',
                        style:
                            const pw.TextStyle(color: _slate700, fontSize: 8),
                      ),
                      pw.SizedBox(height: 8),
                      pw.Row(
                        children: [
                          pw.Text('Sign: ____________',
                              style: const pw.TextStyle(
                                  color: _slate500, fontSize: 8)),
                          pw.Spacer(),
                          pw.Container(
                            padding: const pw.EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: pw.BoxDecoration(
                              border:
                                  pw.Border.all(color: _slate200, width: 0.5),
                              borderRadius: const pw.BorderRadius.all(
                                  pw.Radius.circular(4)),
                            ),
                            child: pw.Text(
                              isSwahili
                                  ? 'Muhuri wa Kampuni'
                                  : 'Official Stamp',
                              style: const pw.TextStyle(
                                  color: _slate500, fontSize: 6.5),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 12),

          // Document Verification Footer
          pw.Center(
            child: pw.Text(
              'Jolinx Business OS • ${note.number} • ${isSwahili ? "Hati hii ni ushahidi halali wa makabidhiano ya mzigo." : "This delivery note serves as formal proof of goods dispatch & receipt."}',
              style: const pw.TextStyle(color: _slate500, fontSize: 6.5),
            ),
          ),
        ],
      ),
    );

    return document.save();
  }

  // =========================================================================
  // 4. DELIVERY NOTE - 80MM THERMAL PROFILE
  // =========================================================================

  Future<Uint8List> generateDeliveryNoteThermal80mm({
    required DeliveryNote note,
    Organization? organization,
    bool isSwahili = false,
  }) async {
    final String orgName =
        (organization?.name != null && organization!.name!.isNotEmpty)
            ? organization.name!
            : 'Biashara Yetu';

    final document = pw.Document(
      title: 'DELIVERY NOTE ${note.number}',
      author: orgName,
      creator: 'Jolinx Business OS',
    );

    final dateFmt = DateFormat('dd/MM/yyyy HH:mm');
    final numFmt = NumberFormat('#,##0.##');

    document.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.roll80,
        margin: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            pw.Text(
              orgName.toUpperCase(),
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 4),
            _buildThermalDashedLine(),
            pw.SizedBox(height: 4),
            pw.Text(
              '${isSwahili ? "HATI YA MZIGO" : "DELIVERY NOTE"} ${note.number}',
              style:
                  pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold),
            ),
            pw.Text(
              dateFmt.format(note.issueDate.toLocal()),
              style: const pw.TextStyle(fontSize: 8),
            ),
            if (note.invoiceNumber != null && note.invoiceNumber!.isNotEmpty)
              pw.Text(
                '${isSwahili ? "Ankara" : "Invoice"}: #${note.invoiceNumber}',
                style: const pw.TextStyle(fontSize: 8),
              ),
            pw.Text(
              '${isSwahili ? "Mteja" : "Client"}: ${note.customerName}',
              style:
                  pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold),
            ),
            if (note.vehicleNumber != null && note.vehicleNumber!.isNotEmpty)
              pw.Text(
                'Vehicle: ${note.vehicleNumber}',
                style: const pw.TextStyle(fontSize: 7.5),
              ),
            if (note.driverName != null && note.driverName!.isNotEmpty)
              pw.Text(
                'Driver: ${note.driverName}',
                style: const pw.TextStyle(fontSize: 7.5),
              ),
            pw.SizedBox(height: 4),
            _buildThermalDashedLine(),
            pw.SizedBox(height: 4),
            for (final item in note.items) ...[
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          item.productName,
                          style: pw.TextStyle(
                              fontSize: 8, fontWeight: pw.FontWeight.bold),
                        ),
                        if (item.sku != null && item.sku!.isNotEmpty)
                          pw.Text(
                            'SKU: ${item.sku}',
                            style: const pw.TextStyle(fontSize: 7),
                          ),
                      ],
                    ),
                  ),
                  pw.Text(
                    '${numFmt.format(item.quantityToDeliver)} ${item.unitOfMeasure}',
                    style: pw.TextStyle(
                        fontSize: 8, fontWeight: pw.FontWeight.bold),
                  ),
                ],
              ),
              pw.SizedBox(height: 3),
            ],
            pw.SizedBox(height: 4),
            _buildThermalDashedLine(),
            pw.SizedBox(height: 4),
            _buildThermalRow('Total Qty:', numFmt.format(note.totalQuantity),
                isBold: true),
            pw.SizedBox(height: 12),
            pw.Text(
              isSwahili
                  ? 'Sahihi ya Mpokeaji: ________________'
                  : 'Recipient Signature: ________________',
              style: const pw.TextStyle(fontSize: 8),
            ),
          ],
        ),
      ),
    );

    return document.save();
  }

  // =========================================================================
  // HELPER METHODS
  // =========================================================================

  static pw.Widget _buildTotalRow(
    String label,
    String value, {
    bool isBold = false,
    double fontSize = 9,
    PdfColor? valueColor,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(
              color: _slate500,
              fontSize: fontSize,
              fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
          pw.Text(
            value,
            style: pw.TextStyle(
              color: valueColor ?? _slate700,
              fontSize: fontSize,
              fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildThermalRow(
    String label,
    String value, {
    bool isBold = false,
    double fontSize = 8.5,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 1.5),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(
              fontSize: fontSize,
              fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
          pw.Text(
            value,
            style: pw.TextStyle(
              fontSize: fontSize,
              fontWeight: isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  static pw.Widget _buildPdfPaymentHistoryTable({
    required CustomerInvoice invoice,
    required NumberFormat numFmt,
    required String currency,
    required bool isSwahili,
  }) {
    if (invoice.payments.isEmpty) return pw.SizedBox.shrink();
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          isSwahili ? 'HISTORIA YA MALIPO' : 'PAYMENT HISTORY / RECEIPTS',
          style: pw.TextStyle(
            color: _slate500,
            fontSize: 7.5,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
        pw.SizedBox(height: 3),
        pw.TableHelper.fromTextArray(
          headers: [
            isSwahili ? 'Tarehe' : 'Date',
            isSwahili ? 'Njia' : 'Method',
            isSwahili ? 'Rejea' : 'Reference',
            isSwahili ? 'Kiasi ($currency)' : 'Amount ($currency)',
          ],
          data: [
            for (final pmt in invoice.payments)
              [
                InvoiceTemplateHelpers.formatPaymentTimestamp(pmt.paidAtUtc),
                pmt.method,
                (pmt.reference != null && pmt.reference!.trim().isNotEmpty)
                    ? pmt.reference!.trim()
                    : '—',
                InvoiceTemplateHelpers.formatTwoDecimals(pmt.amount),
              ],
          ],
          border: const pw.TableBorder(
            top: pw.BorderSide(color: _slate200, width: 0.5),
            bottom: pw.BorderSide(color: _slate200, width: 0.6),
            left: pw.BorderSide(color: _slate200, width: 0.5),
            right: pw.BorderSide(color: _slate200, width: 0.5),
            horizontalInside: pw.BorderSide(color: _slate200, width: 0.5),
          ),
          headerStyle: pw.TextStyle(
            color: _defaultPrimary,
            fontSize: 7.5,
            fontWeight: pw.FontWeight.bold,
          ),
          headerDecoration: const pw.BoxDecoration(color: _slate100),
          headerHeight: 18,
          cellHeight: 18,
          cellStyle: const pw.TextStyle(color: _slate700, fontSize: 7.5),
          columnWidths: {
            0: const pw.FlexColumnWidth(2.6),
            1: const pw.FlexColumnWidth(2.2),
            2: const pw.FlexColumnWidth(2.0),
            3: const pw.FlexColumnWidth(2.5),
          },
          cellAlignments: {
            0: pw.Alignment.centerLeft,
            1: pw.Alignment.centerLeft,
            2: pw.Alignment.centerLeft,
            3: pw.Alignment.centerRight,
          },
        ),
      ],
    );
  }

  static pw.Widget _buildThermalDashedLine() {
    return pw.Text(
      '------------------------------------------------',
      maxLines: 1,
      style: const pw.TextStyle(fontSize: 7, color: _slate500),
    );
  }
}
