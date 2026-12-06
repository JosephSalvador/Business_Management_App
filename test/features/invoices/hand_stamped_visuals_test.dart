import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jolinx_app/core/platform/logo_picker_service.dart';
import 'package:jolinx_app/features/invoices/domain/delivery_note.dart';
import 'package:jolinx_app/features/invoices/domain/document_template.dart';
import 'package:jolinx_app/features/invoices/domain/invoice.dart';
import 'package:jolinx_app/features/invoices/presentation/services/local_pdf_document_generator.dart';
import 'package:jolinx_app/features/invoices/presentation/widgets/hand_stamped_signatory_block.dart';
import 'package:jolinx_app/features/invoices/presentation/widgets/invoice_a4_preview_card.dart';
import 'package:jolinx_app/features/settings/data/organization_repository.dart';

Future<String> _createSamplePaperStampBase64() async {
  const size = 120.0;
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, size, size));

  // White paper background
  canvas.drawRect(
    const Rect.fromLTWH(0, 0, size, size),
    Paint()..color = const Color(0xFFF9FAFB),
  );

  // Centered blue rubber stamp ring (leaves wide paper margins around it)
  final stampPaint = Paint()
    ..color = const Color(0xFF1B4F9C)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 4;
  canvas.drawCircle(const Offset(60, 60), 26, stampPaint);
  canvas.drawLine(const Offset(40, 60), const Offset(80, 60), stampPaint);

  final picture = recorder.endRecording();
  final image = await picture.toImage(size.toInt(), size.toInt());
  try {
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    return base64Encode(byteData!.buffer.asUint8List());
  } finally {
    image.dispose();
  }
}

void main() {
  group('LogoPickerService stamp processing & tilt', () {
    test('stampRotationRadians produces deterministic natural tilt', () {
      final a1 = LogoPickerService.stampRotationRadians('INV-2026-0001');
      final a2 = LogoPickerService.stampRotationRadians('INV-2026-0001');
      final b = LogoPickerService.stampRotationRadians('INV-2026-0099');

      expect(a1, equals(a2));
      expect(a1, lessThan(-0.08));
      expect(a1, greaterThan(-0.20));
      expect(b, lessThan(-0.08));
      expect(b, greaterThan(-0.20));
    });

    test(
        'processStampRgbaPixels removes paper background, trims margins, and boosts ink',
        () {
      const width = 40;
      const height = 40;
      final rgba = Uint8List(width * height * 4);

      // Fill entire canvas with off-white paper (246, 246, 246, 255)
      for (var i = 0; i < width * height; i++) {
        final idx = i * 4;
        rgba[idx] = 246;
        rgba[idx + 1] = 246;
        rgba[idx + 2] = 246;
        rgba[idx + 3] = 255;
      }

      // Paint a 10x10 faded grey stamp mark in the center (x: 15..24, y: 15..24)
      for (var y = 15; y < 25; y++) {
        for (var x = 15; x < 25; x++) {
          final idx = (y * width + x) * 4;
          rgba[idx] = 70;
          rgba[idx + 1] = 75;
          rgba[idx + 2] = 85;
          rgba[idx + 3] = 255;
        }
      }

      final cleaned = LogoPickerService.processStampRgbaPixels(
        rgba: rgba,
        width: width,
        height: height,
        inkTone: StampInkTone.indigo,
      );

      expect(cleaned.trimmed, isTrue);
      expect(cleaned.width, lessThan(width));
      expect(cleaned.height, lessThan(height));

      // Corner pixel in trimmed buffer (from padding) should be transparent
      expect(cleaned.rgba[3], equals(0));

      // Center pixel should be solid indigo (#1B4F9C)
      final cx = cleaned.width ~/ 2;
      final cy = cleaned.height ~/ 2;
      final centerIdx = (cy * cleaned.width + cx) * 4;
      expect(cleaned.rgba[centerIdx], equals(0x1B));
      expect(cleaned.rgba[centerIdx + 1], equals(0x4F));
      expect(cleaned.rgba[centerIdx + 2], equals(0x9C));
      expect(cleaned.rgba[centerIdx + 3], greaterThan(180));
    });

    test(
        'processStampRgbaPixels completely removes unevenly shadowed blue-cast paper background',
        () {
      const width = 84;
      const height = 84;
      final rgba = Uint8List(width * height * 4);

      // Simulate unevenly lit phone paper photo: bright glare top-left (~240)
      // down to shadowed grey-blue paper corner bottom-right (~165, 175, 195).
      for (var y = 0; y < height; y++) {
        for (var x = 0; x < width; x++) {
          final idx = (y * width + x) * 4;
          final t = (x + y) / ((width - 1) + (height - 1));
          rgba[idx] = (242 - t * 76).round().clamp(0, 255);
          rgba[idx + 1] = (244 - t * 68).round().clamp(0, 255);
          rgba[idx + 2] = (248 - t * 52).round().clamp(0, 255);
          rgba[idx + 3] = 255;
        }
      }

      // Blue circular ink block in center (x: 28..55, y: 28..55)
      for (var y = 28; y < 56; y++) {
        for (var x = 28; x < 56; x++) {
          final idx = (y * width + x) * 4;
          rgba[idx] = 35;
          rgba[idx + 1] = 62;
          rgba[idx + 2] = 152;
          rgba[idx + 3] = 255;
        }
      }

      final cleaned = LogoPickerService.processStampRgbaPixels(
        rgba: rgba,
        width: width,
        height: height,
        inkTone: StampInkTone.indigo,
      );

      expect(cleaned.trimmed, isTrue);
      // Tight crop around the 28x28 ink region (zero wide paper square left!)
      expect(cleaned.width, lessThan(40));
      expect(cleaned.height, lessThan(40));

      // All 4 corners of cropped stamp must be pure alpha = 0 transparent
      final tl = 3;
      final tr = (cleaned.width - 1) * 4 + 3;
      final bl = ((cleaned.height - 1) * cleaned.width) * 4 + 3;
      final br = ((cleaned.height * cleaned.width) - 1) * 4 + 3;
      expect(cleaned.rgba[tl], equals(0));
      expect(cleaned.rgba[tr], equals(0));
      expect(cleaned.rgba[bl], equals(0));
      expect(cleaned.rgba[br], equals(0));

      // Center blue ink must stay strong & solid
      final cx = cleaned.width ~/ 2;
      final cy = cleaned.height ~/ 2;
      expect(cleaned.rgba[(cy * cleaned.width + cx) * 4 + 3], greaterThan(220));
    });

    test('processUploadedStampBase64 cleans PNG image end-to-end', () async {
      final rawBase64 = await _createSamplePaperStampBase64();
      final cleanedBase64 = await LogoPickerService.processUploadedStampBase64(
        rawBase64,
        inkTone: StampInkTone.indigo,
      );

      expect(cleanedBase64, isNotNull);
      expect(cleanedBase64, isNotEmpty);

      final bytes = LogoPickerService.decodeLogoBytes(cleanedBase64);
      expect(bytes, isNotNull);

      final codec = await ui.instantiateImageCodec(bytes!);
      final frame = await codec.getNextFrame();
      try {
        // Trimmed tightly around radius-26 circle (< 120x120 original canvas)
        expect(frame.image.width, lessThan(100));
        expect(frame.image.height, lessThan(100));

        final data =
            await frame.image.toByteData(format: ui.ImageByteFormat.rawRgba);
        // Top-left corner pixel is transparent instead of white paper
        expect(data!.getUint8(3), equals(0));
      } finally {
        frame.image.dispose();
        codec.dispose();
      }
    });
  });

  group('HandStampedSignatoryBlock & A4 Template Parity', () {
    testWidgets('renders uploaded stamp with Stack Clip.none and no overflow',
        (tester) async {
      final stampBytes = await tester.runAsync(() async {
        final stampBase64 = await _createSamplePaperStampBase64();
        final cleanedBase64 = await LogoPickerService.processUploadedStampBase64(
          stampBase64,
          inkTone: StampInkTone.indigo,
        );
        return LogoPickerService.decodeLogoBytes(cleanedBase64)!;
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 240,
                child: HandStampedSignatoryBlock(
                  headerText: 'FOR: ACME LTD',
                  signatureBytes: stampBytes!,
                  signatoryName: 'Amina Juma',
                  signatoryTitle: 'Authorized Signatory',
                  primaryColor: const Color(0xFF0F2942),
                  seed: 'INV-2026-0042',
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('FOR: ACME LTD'), findsOneWidget);
      expect(find.text('Amina Juma'), findsOneWidget);
      expect(find.text('Authorized Signatory'), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
    });

    testWidgets(
        'renders InvoiceA4PreviewCard across all 4 layout styles with uploaded stamp',
        (tester) async {
      final cleanedStamp = await tester.runAsync(() async {
        final rawStamp = await _createSamplePaperStampBase64();
        return LogoPickerService.processUploadedStampBase64(rawStamp);
      });

      final org = Organization(
        name: 'ACME LTD',
        address: 'P.O. Box 1234, Dar es Salaam',
        phone: '+255 712 000 111',
        taxId: '101-202-303',
        currency: 'TZS',
        signatureBase64: cleanedStamp,
        authorizedSignatoryName: 'John M. Doe',
        authorizedSignatoryTitle: 'Authorized Signatory',
      );

      final invoice = CustomerInvoice(
        id: 'inv-stamp-01',
        invoiceNumber: 'INV-202612-0001',
        customerName: 'Kilimanjaro Traders',
        issueDate: DateTime.utc(2026, 12, 6),
        status: InvoiceStatus.unpaid,
        subtotal: 500000,
        totalAmount: 500000,
        lines: const [
          CustomerInvoiceLine(
            id: 'line-1',
            description: 'Industrial Water Pump',
            quantity: 2,
            unitPrice: 250000,
            taxAmount: 0,
            lineTotal: 500000,
          ),
        ],
      );

      for (final style in InvoiceLayoutStyle.values) {
        final config = TenantDocumentConfiguration(
          id: 'cfg-${style.name}',
          tenantId: 'ten-1',
          documentType: DocumentType.invoice,
          activeTemplateId: style.id,
          themePrimaryHex: '#0F2942',
          themeSecondaryHex: '#0D9488',
          showLogo: false,
        );

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: SizedBox(
                    width: 420,
                    child: InvoiceA4PreviewCard(
                      invoice: invoice,
                      organization: org,
                      isSwahili: false,
                      templateConfig: config,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(HandStampedSignatoryBlock), findsOneWidget);
      }
    });

    test(
        'LocalPdfDocumentGenerator builds A4 PDFs with uploaded stamp for all templates and delivery note',
        () async {
      final rawStamp = await _createSamplePaperStampBase64();
      final cleanedStamp =
          await LogoPickerService.processUploadedStampBase64(rawStamp);

      final org = Organization(
        name: 'ACME LTD',
        address: 'Dar es Salaam',
        currency: 'TZS',
        signatureBase64: cleanedStamp,
        authorizedSignatoryTitle: 'Authorized Signatory',
      );

      final invoice = CustomerInvoice(
        id: 'inv-pdf-01',
        invoiceNumber: 'INV-202612-0002',
        customerName: 'Zanzibar Supplies Ltd',
        issueDate: DateTime.utc(2026, 12, 6),
        status: InvoiceStatus.paid,
        subtotal: 300000,
        totalAmount: 300000,
        amountPaid: 300000,
        balanceDue: 0,
        lines: const [
          CustomerInvoiceLine(
            id: 'l-1',
            description: 'Solar Inverter 5kVA',
            quantity: 1,
            unitPrice: 300000,
            taxAmount: 0,
            lineTotal: 300000,
          ),
        ],
      );

      final generator = LocalPdfDocumentGenerator();
      for (final style in InvoiceLayoutStyle.values) {
        final config = TenantDocumentConfiguration(
          id: 'cfg-${style.name}',
          tenantId: 'ten-1',
          documentType: DocumentType.invoice,
          activeTemplateId: style.id,
          themePrimaryHex: '#0F2942',
          themeSecondaryHex: '#0D9488',
          showLogo: false,
        );

        final bytes = await generator.generateInvoiceA4(
          invoice: invoice,
          organization: org,
          templateConfig: config,
        );
        expect(bytes, isNotEmpty);
        expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      }

      final note = DeliveryNote(
        id: 'dn-pdf-01',
        number: 'DN-202612-0001',
        customerName: 'Zanzibar Supplies Ltd',
        issueDate: DateTime.utc(2026, 12, 6),
        status: DeliveryNoteStatus.dispatched,
        driverName: 'Juma Hassan',
        items: const [
          DeliveryNoteItem(
            id: 'dni-1',
            productName: 'Solar Inverter 5kVA',
            quantityOrdered: 1,
            quantityToDeliver: 1,
          ),
        ],
      );

      final dnBytes = await generator.generateDeliveryNoteA4(
        note: note,
        organization: org,
      );
      expect(dnBytes, isNotEmpty);
      expect(String.fromCharCodes(dnBytes.take(5)), '%PDF-');
    });

    testWidgets(
        'InvoiceA4PreviewCard renders Unpaid bank instructions & Paid settlement confirmation with centered stamp across all 4 styles',
        (tester) async {
      final cleanedStamp = await tester.runAsync(() async {
        final rawStamp = await _createSamplePaperStampBase64();
        return LogoPickerService.processUploadedStampBase64(rawStamp);
      });

      final org = Organization(
        name: 'ESCO VET AND SOLUTION',
        address: 'P.O. Box 21957, Dar es Salaam, Tanzania',
        phone: '+255 700 000 000',
        email: 'info@escovet.co.tz',
        taxId: '100-000-000',
        currency: 'USD',
        bankName: 'CRDB Bank',
        bankAccountName: 'Jolly',
        bankAccountNumber: '102025252525',
        signatureBase64: cleanedStamp,
      );

      final unpaidInvoice = CustomerInvoice(
        id: 'inv-unpaid-mock',
        invoiceNumber: 'TIF-2026-000003',
        customerName: 'ACME Ltd',
        customerAttention: 'Juma',
        customerAddress: 'Dar es Salaam, Tanzania',
        currency: 'USD',
        paymentTerms: 'Net 14',
        issueDate: DateTime.utc(2026, 12, 6),
        dueDate: DateTime.utc(2026, 12, 20),
        status: InvoiceStatus.unpaid,
        subtotal: 6300,
        totalAmount: 6300,
        amountPaid: 0,
        balanceDue: 6300,
        lines: const [
          CustomerInvoiceLine(
            id: 'l-1',
            description: 'Consultation Services\nAdvisory & technical assessment',
            unitOfMeasure: 'Service',
            quantity: 1,
            unitPrice: 6000,
            taxAmount: 0,
            lineTotal: 6000,
          ),
        ],
      );

      final paidInvoice = CustomerInvoice(
        id: 'inv-paid-mock',
        invoiceNumber: 'TIF-2026-000003',
        customerName: 'ACME Ltd',
        customerAttention: 'Juma',
        customerAddress: 'Dar es Salaam, Tanzania',
        currency: 'USD',
        paymentTerms: 'Net 14',
        issueDate: DateTime.utc(2026, 12, 6),
        dueDate: DateTime.utc(2026, 12, 20),
        status: InvoiceStatus.paid,
        subtotal: 6300,
        totalAmount: 6300,
        amountPaid: 6300,
        balanceDue: 0,
        payments: [
          CustomerInvoicePayment(
            id: 'pmt-1',
            amount: 6300,
            method: 'Bank Transfer (CRDB)',
            paidAtUtc: DateTime.utc(2026, 12, 6, 8, 10),
          ),
        ],
        lines: unpaidInvoice.lines,
      );

      for (final style in InvoiceLayoutStyle.values) {
        final config = TenantDocumentConfiguration(
          id: 'cfg-unpaid-${style.name}',
          tenantId: 'ten-1',
          documentType: DocumentType.invoice,
          activeTemplateId: style.id,
          themePrimaryHex: '#0F172A',
          themeSecondaryHex: '#0D9488',
          showLogo: true,
        );

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: SizedBox(
                    width: 420,
                    child: InvoiceA4PreviewCard(
                      invoice: unpaidInvoice,
                      organization: org,
                      isSwahili: false,
                      templateConfig: config,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('Consultation Services'), findsOneWidget);
        expect(find.text('Advisory & technical assessment'), findsOneWidget);
        expect(
          find.text('PAYMENT INSTRUCTIONS (BANK TRANSFER)'),
          findsOneWidget,
        );
        expect(find.text('Authorized Signature & Stamp'), findsOneWidget);
        expect(find.text('Scan to verify document'), findsOneWidget);
        expect(find.text('Generated by Jolinx Business OS'), findsOneWidget);

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              home: Scaffold(
                body: SingleChildScrollView(
                  child: SizedBox(
                    width: 420,
                    child: InvoiceA4PreviewCard(
                      invoice: paidInvoice,
                      organization: org,
                      isSwahili: false,
                      templateConfig: config,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('PAYMENT HISTORY / RECEIPTS'), findsOneWidget);
        expect(find.text('Settlement Confirmation'), findsOneWidget);
        expect(
          find.text('PAYMENT INSTRUCTIONS (BANK TRANSFER)'),
          findsNothing,
        );
      }
    });
  });
}
