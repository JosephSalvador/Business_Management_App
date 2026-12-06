import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jolinx_app/app/providers.dart';
import 'package:jolinx_app/app/theme/app_theme.dart';
import 'package:jolinx_app/core/network/api_client.dart';
import 'package:jolinx_app/core/storage/offline_cache_dao.dart';
import 'package:jolinx_app/features/customers/application/customers_controller.dart';
import 'package:jolinx_app/features/invoices/application/document_template_controller.dart';
import 'package:jolinx_app/features/invoices/application/invoices_controller.dart';
import 'package:jolinx_app/features/invoices/data/exchange_rate_service.dart';
import 'package:jolinx_app/features/invoices/data/invoice_providers.dart';
import 'package:jolinx_app/features/invoices/domain/invoice.dart';
import 'package:jolinx_app/features/invoices/presentation/pages/create_invoice_page.dart';
import 'package:jolinx_app/features/invoices/presentation/widgets/invoice_a4_preview_card.dart';
import 'package:jolinx_app/features/products/application/products_controller.dart';
import 'package:jolinx_app/features/products/data/product_repository.dart';
import 'package:jolinx_app/features/products/domain/catalog.dart';
import 'package:jolinx_app/features/products/domain/product.dart';
import 'package:jolinx_app/features/settings/application/settings_controller.dart';
import 'package:jolinx_app/features/settings/data/organization_repository.dart';
import 'package:jolinx_app/l10n/generated/app_localizations.dart';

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
  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? query,
    Map<String, dynamic> extra = const {},
    CancelToken? cancelToken,
  }) async {
    throw DioException(requestOptions: RequestOptions(path: path));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeCustomersController extends CustomersController {
  @override
  CustomersState build() => const CustomersLoaded(
        items: [
          {
            'id': 'cust-1',
            'name': 'Juma Enterprises',
            'phone': '+255712000111',
            'address': 'Kariakoo, Dar es Salaam',
          },
          {
            'id': 'cust-2',
            'name': 'Amina Traders',
            'phone': '+255713000222',
            'address': 'Arusha Central',
          },
        ],
        total: 2,
      );

  @override
  Future<void> load({String? search, bool silent = false}) async {}
}

class _FakeProductsController extends ProductsController {
  @override
  ProductsState build() => const ProductsLoaded(
        items: [
          Product(
            id: 'prod-1',
            name: 'Solar Inverter 5kW',
            unitOfMeasureId: 'uom-1',
            productType: ProductType.goods,
            status: ProductStatus.active,
          ),
          Product(
            id: 'prod-2',
            name: 'Installation Service',
            unitOfMeasureId: 'uom-2',
            productType: ProductType.service,
            status: ProductStatus.active,
          ),
        ],
        total: 2,
        prices: {
          'prod-1': 1250000.0,
          'prod-2': 150000.0,
        },
        stockByProduct: {
          'prod-1': 6.0,
          'prod-2': 0.0,
        },
      );

  @override
  Future<void> load({String? search, bool silent = false}) async {}
}

class _FakeSettingsController extends SettingsController {
  @override
  SettingsState build() => const SettingsLoaded(
        organization: Organization(
          name: 'Acme Trading Co',
          address: 'Samora Ave, Dar es Salaam',
          phone: '+255700111222',
          currency: 'TZS',
          bankName: 'CRDB Bank',
          bankAccountNumber: '01528392019',
        ),
      );

  @override
  Future<void> load({bool silent = false}) async {}
}

class _FakeDocumentTemplateController extends DocumentTemplateController {
  @override
  DocumentTemplateState build() => const DocumentTemplateState();

  @override
  Future<void> ensureLoaded() async {}
}

class _FakeInvoicesController extends InvoicesController {
  @override
  InvoicesState build() => const InvoicesLoaded(items: [], total: 0, page: 1);

  @override
  Future<void> load({
    String? search,
    InvoiceStatus? status,
    bool clearStatus = false,
    bool silent = false,
  }) async {}
}

class _FakeProductRepository implements ProductRepository {
  @override
  Future<List<PriceList>> priceLists() async => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Widget _buildTestApp({Size viewport = const Size(430, 900)}) {
  final exchangeService = ExchangeRateService(
    apiClient: _FakeApiClient(),
    cache: _FakeOfflineCacheDao(),
  );

  return ProviderScope(
    overrides: [
      customersControllerProvider.overrideWith(_FakeCustomersController.new),
      productsControllerProvider.overrideWith(_FakeProductsController.new),
      productRepositoryProvider.overrideWithValue(_FakeProductRepository()),
      settingsControllerProvider.overrideWith(_FakeSettingsController.new),
      documentTemplateControllerProvider
          .overrideWith(_FakeDocumentTemplateController.new),
      invoicesControllerProvider.overrideWith(_FakeInvoicesController.new),
      exchangeRateServiceProvider.overrideWithValue(exchangeService),
    ],
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      locale: const Locale('en'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: MediaQuery(
        data: MediaQueryData(size: viewport),
        child: const CreateInvoicePage(),
      ),
    ),
  );
}

void main() {
  testWidgets(
      'CreateInvoicePage 3-stage fintech flow supports custom typing, bottom drawer, currency switch, and finish checklist',
      (tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_buildTestApp());
    await tester.pumpAndSettle();

    // Stage 1: Buyer
    expect(find.text('1. Buyer'), findsOneWidget);
    expect(find.text('2. Items'), findsOneWidget);
    expect(find.text('3. Finish'), findsOneWidget);
    expect(find.text('Acme Trading Co'), findsOneWidget);
    expect(find.text('Who is buying from you?'), findsOneWidget);

    // Next button disabled until buyer name is set
    expect(find.text('Enter buyer name to continue'), findsOneWidget);
    final nextBuyerBtn = find.widgetWithText(FilledButton, 'Next: Add Items →');
    expect(tester.widget<FilledButton>(nextBuyerBtn).onPressed, isNull);

    // Tap quick buyer chip
    await tester.tap(find.text('Juma Enterprises'));
    await tester.pumpAndSettle();
    expect(find.text('✓ Juma Enterprises'), findsOneWidget);
    expect(tester.widget<FilledButton>(nextBuyerBtn).onPressed, isNotNull);

    // Proceed to Stage 2: Items
    await tester.tap(nextBuyerBtn);
    await tester.pumpAndSettle();

    expect(find.text('What are you selling?'), findsOneWidget);
    expect(find.text('Custom'), findsOneWidget);
    expect(find.text('Add Item'), findsOneWidget);
    expect(find.text('Pick Saved'), findsOneWidget);

    // Add Item & Pick Saved must sit below the item card (#1)
    final itemFieldY = tester
        .getTopLeft(
            find.widgetWithText(TextField, 'Item or Service Name *').first)
        .dy;
    final addItemY = tester.getTopLeft(find.text('Add Item')).dy;
    expect(addItemY, greaterThan(itemFieldY));

    // Type a custom item/service name + unit price without selecting from catalog
    await tester.enterText(
      find.widgetWithText(TextField, 'Item or Service Name *'),
      'Custom Consulting Visit',
    );
    await tester.enterText(
      find.widgetWithText(TextField, 'Price for 1 (TZS)'),
      '50000',
    );
    await tester.pumpAndSettle();

    // Increment quantity via '+' icon inside stepper -> 2 * 50,000 = 100,000
    // (Index 0 is 'More' ActionChip avatar; index 1 is line stepper '+' button)
    await tester.tap(find.byIcon(Icons.add).at(1));
    await tester.pumpAndSettle();

    expect(find.text('Total So Far'), findsOneWidget);
    expect(find.textContaining('100,000'), findsWidgets);

    // Tap Pick Saved -> opens modal bottom drawer with saved catalog products
    await tester.ensureVisible(find.text('Pick Saved'));
    await tester.tap(find.text('Pick Saved'));
    await tester.pumpAndSettle();

    expect(find.text('Pick a Saved Product'), findsOneWidget);
    expect(find.text('Solar Inverter 5kW'), findsOneWidget);
    await tester.tap(find.text('Solar Inverter 5kW'));
    await tester.pumpAndSettle();

    // Item #2 added via bottom drawer
    expect(
      find.widgetWithText(TextField, 'Item or Service Name *'),
      findsNWidgets(2),
    );
    expect(find.text('Saved'), findsOneWidget);

    // Verify Add Item remains below the newly added #2 item card
    final secondItemY = tester
        .getTopLeft(
            find.widgetWithText(TextField, 'Item or Service Name *').last)
        .dy;
    await tester.ensureVisible(find.text('Add Item'));
    final addItemAfterSecondY = tester.getTopLeft(find.text('Add Item')).dy;
    expect(addItemAfterSecondY, greaterThan(secondItemY));

    // Switch currency chip to USD
    await tester.ensureVisible(find.text('USD'));
    await tester.tap(find.text('USD'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Exchange rate'), findsOneWidget);

    // Proceed to Stage 3: Finish
    await tester.tap(
      find.byWidgetPredicate(
        (w) =>
            w is FilledButton &&
            w.child is Text &&
            ((w.child as Text).data ?? '').startsWith('Next: Check'),
      ),
    );
    await tester.pumpAndSettle();

    // Stage 3 shows Hero Total, non-skippable completeness checklist, and A4 preview
    expect(find.text('Check Everything & Create'), findsOneWidget);
    expect(find.text('Give Discount (Optional)'), findsOneWidget);
    expect(find.text('Customer Paid Part Now? (Deposit)'), findsOneWidget);
    expect(find.text('Payment Instructions & Note'), findsOneWidget);
    expect(find.byType(InvoiceA4PreviewCard), findsOneWidget);

    // Toggle Deposit checklist panel
    await tester.ensureVisible(find.text('Customer Paid Part Now? (Deposit)'));
    await tester.tap(find.text('Customer Paid Part Now? (Deposit)'));
    await tester.pumpAndSettle();
    expect(find.text('Include Initial Deposit'), findsOneWidget);
  });
}
