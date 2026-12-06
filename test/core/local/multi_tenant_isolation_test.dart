import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:jolinx_app/core/config/app_config.dart';
import 'package:jolinx_app/core/di/core_providers.dart'
    show
        activeTenantIdProvider,
        localDatabaseProvider,
        offlineCacheDaoProvider;
import 'package:jolinx_app/core/network/api_client.dart';
import 'package:jolinx_app/core/storage/cached_catalog_dao.dart';
import 'package:jolinx_app/core/storage/local_database.dart';
import 'package:jolinx_app/core/storage/local_receipt_dao.dart';
import 'package:jolinx_app/core/storage/local_sales_dao.dart';
import 'package:jolinx_app/core/storage/offline_cache_dao.dart';
import 'package:jolinx_app/core/storage/sync_queue_dao.dart';
import 'package:jolinx_app/core/sync/local_sales_service.dart';
import 'package:jolinx_app/features/authentication/application/auth_controller.dart';
import 'package:jolinx_app/features/authentication/data/auth_providers.dart';
import 'package:jolinx_app/features/authentication/data/auth_repository.dart';
import 'package:jolinx_app/features/authentication/domain/session.dart';
import 'package:jolinx_app/features/invoices/data/invoice_providers.dart';
import 'package:jolinx_app/features/invoices/domain/invoice.dart';
import 'package:jolinx_app/features/receipts/domain/receipt_preview.dart';
import 'package:jolinx_app/features/sales/data/sales_providers.dart'
    show posBranchIdProvider;

class _ScriptedApiClient implements ApiClient {
  Response<dynamic> Function(String path, Map<String, dynamic>? query)? getHandler;
  Response<dynamic> Function(String path, Object? body)? postHandler;

  @override
  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? query,
    Map<String, dynamic> extra = const {},
    CancelToken? cancelToken,
  }) async {
    if (getHandler == null) {
      throw DioException(requestOptions: RequestOptions(path: path));
    }
    final res = getHandler!(path, query);
    return Response<T>(
      requestOptions: res.requestOptions,
      statusCode: res.statusCode,
      data: res.data as T?,
    );
  }

  @override
  Future<Response<T>> post<T>(
    String path, {
    Object? body,
    Map<String, dynamic>? query,
    Map<String, String>? headers,
    Map<String, dynamic> extra = const {},
    CancelToken? cancelToken,
  }) async {
    if (postHandler == null) {
      throw DioException(requestOptions: RequestOptions(path: path));
    }
    final res = postHandler!(path, body);
    return Response<T>(
      requestOptions: res.requestOptions,
      statusCode: res.statusCode,
      data: res.data as T?,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StubTokenStore implements TokenStore {
  @override
  Future<void> clear() async {}

  @override
  Future<String?> readAccessToken() async => null;

  @override
  Future<String?> readRefreshToken() async => null;

  @override
  Future<void> writeTokens({
    required String accessToken,
    required String refreshToken,
  }) async {}
}

class _FakeAuthRepo implements AuthRepository {
  final ApiClient _client = ApiClient(
    config: AppConfig.forTest(
      apiBaseUrl: Uri.parse('https://api.test.local'),
      environment: AppEnvironment.dev,
    ),
    tokenStore: _StubTokenStore(),
    refresher: (_) => throw UnimplementedError(),
  );

  LoginOutcome? nextLoginOutcome;

  @override
  ApiClient get apiClient => _client;

  @override
  Future<Session?> restore() async => null;

  @override
  Future<LoginOutcome> login({
    required String identifier,
    required String password,
  }) async =>
      nextLoginOutcome!;

  @override
  Future<void> logout() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late LocalDatabase db;
  String? currentTenant;

  setUp(() {
    db = LocalDatabase(NativeDatabase.memory());
    currentTenant = null;
  });

  tearDown(() async => db.close());

  group('Multi-tenant storage isolation', () {
    test('OfflineCacheDao isolates keys per tenant and clears cleanly',
        () async {
      final cache = OfflineCacheDao(db, tenantIdOf: () => currentTenant);

      // Simulate legacy un-scoped entry written before tenant isolation
      await cache.save('invoices_list', {'items': [{'customerName': 'Legacy'}]});

      // Account A caches an invoice list & organization profile
      currentTenant = 'tenant-A';
      await cache.save('invoices_list', {
        'items': [{'id': 'inv-A', 'customerName': 'Customer X'}],
      });
      await cache.save('organization_profile', {'name': 'Tenant A Business'});

      // Account B logs in on the same device
      currentTenant = 'tenant-B';
      expect(await cache.load('invoices_list'), isNull);
      expect(await cache.load('organization_profile'), isNull);

      // Account B writes its own data
      await cache.save('invoices_list', {
        'items': [{'id': 'inv-B', 'customerName': 'Customer Y'}],
      });

      // Switching back to Account A still only sees Account A data
      currentTenant = 'tenant-A';
      final aInvoices = await cache.load('invoices_list');
      expect((aInvoices?['items'] as List).first['customerName'], 'Customer X');

      // Clearing legacy un-scoped keys does not disturb tenant-scoped data
      await cache.clearLegacyUnscoped();
      currentTenant = null;
      expect(await cache.load('invoices_list'), isNull);
      currentTenant = 'tenant-A';
      expect(await cache.load('invoices_list'), isNotNull);

      // Clearing Account A removes Account A data while preserving Account B
      await cache.clearForTenant('tenant-A');
      expect(await cache.load('invoices_list'), isNull);
      currentTenant = 'tenant-B';
      final bInvoices = await cache.load('invoices_list');
      expect((bInvoices?['items'] as List).first['customerName'], 'Customer Y');
    });

    test(
        'InvoiceRepository never leaks Account A invoices to Account B (online or offline)',
        () async {
      final api = _ScriptedApiClient();
      final container = ProviderContainer(
        overrides: [
          localDatabaseProvider.overrideWithValue(db),
          apiClientProvider.overrideWithValue(api),
          posBranchIdProvider.overrideWithValue(() async => 'branch-test'),
        ],
      );
      addTearDown(container.dispose);

      // 1. Account A logs in and creates an invoice for Customer X (server unreachable or slow)
      container.read(activeTenantIdProvider.notifier).set('tenant-A');
      final repo = container.read(invoiceRepositoryProvider);
      await repo.create(
        customerName: 'Customer X',
        lines: [
          InvoiceDraftLine(
            description: 'Consulting Service',
            quantity: 1,
            unitPrice: 50000,
          ),
        ],
      );

      final aList = await repo.list();
      expect(aList.items.map((i) => i.customerName), contains('Customer X'));

      // 2. Account A logs out cleanly -> Account B logs in
      await container.read(offlineCacheDaoProvider).clearForTenant('tenant-A');
      container.read(activeTenantIdProvider.notifier).set(null);

      container.read(activeTenantIdProvider.notifier).set('tenant-B');

      // Online response for Account B returns its own invoice for Customer Y (empty or different)
      api.getHandler = (path, query) => Response(
            requestOptions: RequestOptions(path: path),
            statusCode: 200,
            data: {
              'items': [
                {
                  'id': 'inv-b-1',
                  'number': 'INV-B-001',
                  'customerName': 'Customer Y',
                  'status': 0,
                  'issueDate': '2026-12-06T10:00:00Z',
                  'totalAmount': 25000,
                  'amountPaid': 0,
                  'balanceDue': 25000,
                }
              ],
              'total': 1,
              'page': 1,
            },
          );

      final bOnlineList = await repo.list();
      expect(bOnlineList.items.length, 1);
      expect(bOnlineList.items.first.customerName, 'Customer Y');
      expect(bOnlineList.items.any((i) => i.customerName == 'Customer X'), isFalse);

      // Even if Account A had NOT logged out (session expired -> Account B signed in directly),
      // Account A's unsynced cache is strictly isolated from Account B
      container.read(activeTenantIdProvider.notifier).set('tenant-C');
      api.getHandler = null; // offline for Account C
      final cOfflineList = await repo.list();
      expect(cOfflineList.items, isEmpty);
    });

    test('LocalSalesDao, SyncQueueDao, LocalReceiptDao, CachedCatalogDao isolate by tenantId',
        () async {
      final salesDao = LocalSalesDao(db, tenantIdOf: () => currentTenant);
      final queueDao = SyncQueueDao(db, tenantIdOf: () => currentTenant);
      final receiptDao = LocalReceiptDao(db, tenantIdOf: () => currentTenant);
      final catalogDao = CachedCatalogDao(db, tenantIdOf: () => currentTenant);
      final service = LocalSalesService(
        database: db,
        tenantIdOf: () => currentTenant,
      );

      // Record data under tenant-A
      currentTenant = 'tenant-A';
      await salesDao.recordOfflineSale(
        clientSaleIdOverride: 'sale-a-1',
        tenantId: 'tenant-A',
        branchId: 'branch-a',
        deviceId: 'dev-1',
        userId: 'user-a',
        paymentMethod: PaymentCodes.cash,
        subtotalEstimate: 10000,
        taxEstimate: 0,
        totalEstimate: 10000,
        lines: const [
          OfflineSaleLineInput(
            productId: 'prod-a-1',
            productName: 'Tenant A Item',
            quantity: 1,
            unitPriceSnapshot: 10000,
          ),
        ],
      );
      await queueDao.enqueue(
        operationId: 'op-cust-a',
        tenantId: 'tenant-A',
        branchId: 'branch-a',
        deviceId: 'dev-1',
        operationType: 'customer.create',
        aggregateType: 'customer',
        aggregateId: 'cust-a',
        payload: '{"id":"cust-a","name":"Customer X"}',
      );
      await receiptDao.saveReceipt(
        saleId: 'sale-a-1',
        tenantId: 'tenant-A',
        receiptNumber: 'RCP-A-001',
        receipt: ReceiptPreview(
          saleId: 'sale-a-1',
          saleNumber: 'RCP-A-001',
          saleDate: DateTime.utc(2026, 12, 6),
          isVoided: false,
          hasMetadata: false,
          isReprint: false,
          printCount: 0,
          businessName: 'Tenant A Shop',
          currency: 'TZS',
          qrPayload: '',
          lines: const [],
          payments: const [],
          subtotal: 10000,
          taxAmount: 0,
          discountAmount: 0,
          totalAmount: 10000,
          amountPaid: 10000,
          change: 0,
        ),
      );
      await catalogDao.replaceProductsOnly(
        tenantId: 'tenant-A',
        products: [
          CachedProductsCompanion.insert(
            tenantId: 'tenant-A',
            productId: 'prod-a-1',
            name: 'Tenant A Item',
            status: LocalProductCodes.statusActive,
            sellable: true,
            productType: LocalProductCodes.typeGoods,
            retailPrice: 10000,
            currency: 'TZS',
            fetchedAt: DateTime.utc(2026, 12, 6),
          ),
        ],
      );

      // Switch to tenant-B -> zero visibility into tenant-A data
      currentTenant = 'tenant-B';
      expect(await service.pendingSaleCount(), 0);
      expect(await service.pendingSales(), isEmpty);
      expect(await salesDao.listSales(), isEmpty);
      expect(await salesDao.byClientSaleId('sale-a-1'), isNull);
      expect(await queueDao.listByOperationType('customer.create'), isEmpty);
      expect(await receiptDao.getReceipt('sale-a-1'), isNull);
      expect(await receiptDao.getReceipt('RCP-A-001'), isNull);
      expect(await catalogDao.all(), isEmpty);

      // Switch back to tenant-A -> still sees its own offline data
      currentTenant = 'tenant-A';
      expect(await service.pendingSaleCount(), 1);
      expect((await salesDao.listSales()).length, 1);
      expect((await queueDao.listByOperationType('customer.create')).length, 1);
      expect(await receiptDao.getReceipt('sale-a-1'), isNotNull);
      expect((await catalogDao.all()).length, 1);
    });

    test('AuthController updates activeTenantIdProvider and clears tenant cache on logout',
        () async {
      final authRepo = _FakeAuthRepo();
      final container = ProviderContainer(
        overrides: [
          localDatabaseProvider.overrideWithValue(db),
          authRepositoryProvider.overrideWithValue(authRepo),
        ],
      );
      addTearDown(container.dispose);

      final auth = container.read(authControllerProvider.notifier);
      await Future.microtask(() {});

      Session buildSession(String userId, String tenantId, String email) =>
          Session(
            user: AuthUser(
              id: userId,
              tenantId: tenantId,
              email: email,
              fullName: email,
              phone: '+255700000000',
              isActive: true,
              emailVerified: true,
              permissions: const [],
            ),
            accessTokenExpiresAt:
                DateTime.now().toUtc().add(const Duration(hours: 1)),
          );

      // 1. Account A signs in & writes cached invoice data
      authRepo.nextLoginOutcome = AuthenticatedLogin(
        buildSession('user-a', 'tenant-A', 'a@shop.test'),
      );
      await auth.login(identifier: 'a@shop.test', password: 'Password1!');
      expect(container.read(activeTenantIdProvider), 'tenant-A');

      final cache = container.read(offlineCacheDaoProvider);
      await cache.save('invoices_list', {
        'items': [{'id': 'inv-a', 'customerName': 'Customer X'}],
      });
      expect(await cache.load('invoices_list'), isNotNull);

      // 2. Account A logs out -> activeTenantId cleared & tenant-A cache cleared
      await auth.logout();
      expect(container.read(activeTenantIdProvider), isNull);
      expect(container.read(authControllerProvider), isA<AuthUnauthenticated>());

      // 3. Account B signs in -> activeTenantId is tenant-B & cache is empty
      authRepo.nextLoginOutcome = AuthenticatedLogin(
        buildSession('user-b', 'tenant-B', 'b@shop.test'),
      );
      await auth.login(identifier: 'b@shop.test', password: 'Password1!');
      expect(container.read(activeTenantIdProvider), 'tenant-B');
      expect(await cache.load('invoices_list'), isNull);
    });
  });
}
