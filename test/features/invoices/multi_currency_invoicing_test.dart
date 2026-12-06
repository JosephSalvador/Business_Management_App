import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jolinx_app/core/network/api_client.dart';
import 'package:jolinx_app/core/storage/offline_cache_dao.dart';
import 'package:jolinx_app/features/invoices/data/exchange_rate_service.dart';
import 'package:jolinx_app/features/invoices/domain/invoice.dart';
import 'package:jolinx_app/features/invoices/presentation/services/local_pdf_document_generator.dart';
import 'package:jolinx_app/features/invoices/presentation/widgets/invoice_a4_preview_card.dart';
import 'package:jolinx_app/features/settings/data/organization_repository.dart';
import 'package:jolinx_app/shared/format/money.dart';

class _FakeOfflineCacheDao implements OfflineCacheDao {
  final Map<String, Map<String, dynamic>> _store = {};
  final Map<String, DateTime> _updated = {};

  @override
  Future<void> save(String key, Map<String, dynamic> data) async {
    _store[key] = Map<String, dynamic>.from(data);
    _updated[key] = DateTime.now().toUtc();
  }

  @override
  Future<Map<String, dynamic>?> load(String key) async => _store[key];

  @override
  Future<DateTime?> getLastUpdated(String key) async => _updated[key];

  @override
  Future<void> clear(String key) async {
    _store.remove(key);
    _updated.remove(key);
  }

  @override
  Future<void> clearForTenant(String tenantId) async {
    _store.clear();
    _updated.clear();
  }

  @override
  Future<void> clearAll() async {
    _store.clear();
    _updated.clear();
  }

  @override
  Future<void> clearLegacyUnscoped() async {}
}

class _FakeApiClient implements ApiClient {
  Response<dynamic> Function(String path, Map<String, dynamic>? query)? handler;

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? query,
    Map<String, dynamic> extra = const {},
    CancelToken? cancelToken,
  }) async {
    if (handler == null) {
      throw DioException(requestOptions: RequestOptions(path: path));
    }
    final res = handler!(path, query);
    return Response<T>(
      requestOptions: res.requestOptions,
      statusCode: res.statusCode,
      data: res.data as T?,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('CurrencyRegistry & Money Formatting', () {
    test('formats USD/KES/EUR with 2 decimals and TZS/UGX/RWF cleanly', () {
      expect(formatMoney(100, symbol: 'USD'), 'USD 100.00');
      expect(formatMoney(10.5, symbol: 'USD'), 'USD 10.50');
      expect(formatMoney(250, symbol: 'KES'), 'KES 250.00');
      expect(formatMoney(10000, symbol: 'TZS'), 'TZS 10,000');
      expect(formatMoney(10000.5, symbol: 'TZS'), 'TZS 10,000.50');
      expect(formatMoney(5000, symbol: 'UGX'), 'UGX 5,000');
      expect(formatMoney(5000, symbol: 'RWF'), 'RWF 5,000');
      // Preserves existing TSh behavior
      expect(formatMoney(2500), 'TSh 2,500');
    });

    test('rounds values according to ISO-4217 decimal digits', () {
      expect(roundToCurrency(265000 / 2680, 'USD'), 98.88);
      expect(roundToCurrency(1234.56, 'RWF'), 1235.0);
      expect(roundToCurrency(100.125, 'EUR'), 100.13);
    });

    test('drift-free conversion back and forth via baseUnitPrice', () {
      const baseTzs = 265000.0;
      const usdRate = 2650.0;
      const kesRate = 20.54;

      final inUsd = roundToCurrency(baseTzs / usdRate, 'USD');
      final inKes = roundToCurrency(baseTzs / kesRate, 'KES');
      final backToTzs = roundToCurrency(baseTzs / 1.0, 'TZS');

      expect(inUsd, 100.0);
      expect(inKes, 12901.66);
      expect(backToTzs, 265000.0);
    });
  });

  group('Multi-Currency CustomerInvoice Serialization & KPI Math', () {
    test('serializes exchangeRate, baseCurrency, and baseTotalAmount', () {
      final invoice = CustomerInvoice(
        id: 'inv-usd-1',
        number: 'INV-202612-0001',
        currency: 'USD',
        exchangeRate: 2650.0,
        baseCurrency: 'TZS',
        issueDate: DateTime.utc(2026, 12, 4),
        status: InvoiceStatus.partiallyPaid,
        subtotal: 100.0,
        totalAmount: 100.0,
        amountPaid: 40.0,
        balanceDue: 60.0,
        isSynced: false,
      );

      expect(invoice.isForeignCurrency, isTrue);
      expect(invoice.baseTotalAmount, 265000.0);
      expect(invoice.baseAmountPaid, 106000.0);
      expect(invoice.baseBalanceDue, 159000.0);

      final restored = CustomerInvoice.fromJson(invoice.toJson());
      expect(restored.currency, 'USD');
      expect(restored.exchangeRate, 2650.0);
      expect(restored.baseCurrency, 'TZS');
      expect(restored.baseTotalAmount, 265000.0);

      final summary = restored.toSummary();
      expect(summary.currency, 'USD');
      expect(summary.exchangeRate, 2650.0);
      expect(summary.baseCurrency, 'TZS');
      expect(summary.baseTotalAmount, 265000.0);
      expect(summary.baseBalanceDue, 159000.0);
    });
  });

  group('ExchangeRateService Offline Cache & Pair Memory', () {
    test('remembers user-agreed pair rate offline and falls back to baseline',
        () async {
      final cache = _FakeOfflineCacheDao();
      final api = _FakeApiClient();
      final service = ExchangeRateService(apiClient: api, cache: cache);

      // Identity pair
      final same = await service.resolveRate(
        fromCurrency: 'TZS',
        toCurrency: 'TZS',
      );
      expect(same.rate, 1.0);
      expect(same.source, 'identity');

      // Baseline fallback when offline & no cache
      final fallback = await service.resolveRate(
        fromCurrency: 'USD',
        toCurrency: 'TZS',
      );
      expect(fallback.rate, 2650.0);
      expect(fallback.source, 'fallback');

      // Live fetch caches rates locally
      api.handler = (path, query) => Response<dynamic>(
            requestOptions: RequestOptions(path: path),
            statusCode: 200,
            data: {
              'baseCurrency': 'TZS',
              'rates': {'TZS': 1.0, 'USD': 2710.0, 'KES': 21.0},
              'source': 'live',
              'updatedAtUtc': DateTime.now().toUtc().toIso8601String(),
            },
          );
      final live = await service.resolveRate(
        fromCurrency: 'USD',
        toCurrency: 'TZS',
      );
      expect(live.rate, 2710.0);
      expect(live.source, 'live');

      // Subsequent offline call reads cached live table
      api.handler = null;
      final cached = await service.resolveRate(
        fromCurrency: 'USD',
        toCurrency: 'TZS',
      );
      expect(cached.rate, 2710.0);
      expect(cached.source, 'cache');

      // Remember manual override beats cached market rate
      await service.rememberPairRate(
        fromCurrency: 'USD',
        toCurrency: 'TZS',
        rate: 2680.0,
      );
      final remembered = await service.resolveRate(
        fromCurrency: 'USD',
        toCurrency: 'TZS',
      );
      expect(remembered.rate, 2680.0);
      expect(remembered.source, 'remembered');

      // preferMarketRate skips remembered rate
      final market = await service.resolveRate(
        fromCurrency: 'USD',
        toCurrency: 'TZS',
        preferMarketRate: true,
      );
      expect(market.rate, 2710.0);
    });
  });

  group('Multi-Currency PDF & Preview Rendering', () {
    test('LocalPdfDocumentGenerator generates valid A4 & 80mm PDFs for USD',
        () async {
      final generator = LocalPdfDocumentGenerator();
      const org = Organization(name: 'Safari Export Ltd', currency: 'TZS');
      final invoice = CustomerInvoice(
        id: 'inv-usd-pdf',
        number: 'INV-202612-0010',
        currency: 'USD',
        exchangeRate: 2650.0,
        baseCurrency: 'TZS',
        customerName: 'Global Buyer LLC',
        issueDate: DateTime.utc(2026, 12, 4),
        status: InvoiceStatus.unpaid,
        subtotal: 100.0,
        totalAmount: 100.0,
        balanceDue: 100.0,
        lines: const [
          InvoiceLine(
            id: 'l1',
            description: 'Arabica Coffee Export Grade',
            quantity: 10,
            unitPrice: 10.0,
            lineTotal: 100.0,
            taxAmount: 0,
          ),
        ],
      );

      final a4Bytes = await generator.generateInvoiceA4(
        invoice: invoice,
        organization: org,
      );
      expect(a4Bytes, isNotEmpty);
      expect(a4Bytes.sublist(0, 4), [0x25, 0x50, 0x44, 0x46]);

      final thermalBytes = await generator.generateInvoiceThermal80mm(
        invoice: invoice,
        organization: org,
      );
      expect(thermalBytes, isNotEmpty);
      expect(thermalBytes.sublist(0, 4), [0x25, 0x50, 0x44, 0x46]);
    });

    testWidgets(
        'InvoiceA4PreviewCard displays invoice.currency (USD) even when org base currency is TZS',
        (tester) async {
      const org = Organization(name: 'Tanzania Exporter', currency: 'TZS');
      final invoice = CustomerInvoice(
        id: 'inv-usd-preview',
        number: 'INV-202612-0011',
        currency: 'USD',
        exchangeRate: 2650.0,
        baseCurrency: 'TZS',
        customerName: 'Nairobi Imports Ltd',
        issueDate: DateTime.utc(2026, 12, 4),
        status: InvoiceStatus.unpaid,
        subtotal: 100.0,
        totalAmount: 100.0,
        balanceDue: 100.0,
        lines: const [
          InvoiceLine(
            id: 'l1',
            description: 'Cashew Kernels 25kg',
            quantity: 2,
            unitPrice: 50.0,
            lineTotal: 100.0,
            taxAmount: 0,
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: InvoiceA4PreviewCard(
                  invoice: invoice,
                  organization: org,
                  isSwahili: false,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.textContaining('USD 100.00'), findsWidgets);
      expect(find.textContaining('TZS 100'), findsNothing);
    });
  });
}
