import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/app_config.dart';
import '../network/api_client.dart';
import '../platform/device_info.dart';
import '../session/app_lock.dart';
import '../storage/cached_catalog_dao.dart';
import '../storage/db_key_store.dart';
import '../storage/local_database.dart';
import '../storage/local_receipt_dao.dart';
import '../storage/offline_cache_dao.dart';
import '../storage/session_journal.dart';
import '../storage/sync_queue_dao.dart';
import '../../features/authentication/data/biometric_auth_gate.dart';
import '../../features/authentication/data/offline_credential_store.dart';
import '../../features/authentication/data/secure_token_store.dart';
import '../../features/sales/data/branch_cache.dart';
import '../sync/local_sales_service.dart';

final appConfigProvider = Provider<AppConfig>((ref) => AppConfig.instance);

final tokenStoreProvider = Provider<TokenStore>((ref) => SecureTokenStore());

final localDatabaseProvider = Provider<LocalDatabase>(
  (ref) => throw UnimplementedError(
      'localDatabaseProvider must be overridden at bootstrap'),
);

final dbKeyStoreProvider = Provider<DbKeyStore>((ref) => DbKeyStore());

final deviceIdentityProvider =
    Provider<DeviceIdentity>((ref) => DeviceIdentity());

class ActiveTenantId extends Notifier<String?> {
  @override
  String? build() => null;

  void set(String? tenantId) {
    final trimmed = tenantId?.trim();
    state = (trimmed == null || trimmed.isEmpty) ? null : trimmed;
  }
}

/// Active authenticated tenant identifier used to isolate tenant-scoped local
/// caches, queues, and SQLite queries on multi-account devices.
final activeTenantIdProvider =
    NotifierProvider<ActiveTenantId, String?>(ActiveTenantId.new);

final sessionJournalProvider = Provider<SessionJournal>(
  (ref) => SessionJournal(ref.watch(localDatabaseProvider)),
);

final localReceiptDaoProvider = Provider<LocalReceiptDao>(
  (ref) => LocalReceiptDao(
    ref.watch(localDatabaseProvider),
    tenantIdOf: () => ref.read(activeTenantIdProvider),
  ),
);

final localSalesServiceProvider = Provider<LocalSalesService>(
  (ref) => LocalSalesService(
    database: ref.watch(localDatabaseProvider),
    tenantIdOf: () => ref.read(activeTenantIdProvider),
  ),
);

final offlineCacheDaoProvider = Provider<OfflineCacheDao>(
  (ref) => OfflineCacheDao(
    ref.watch(localDatabaseProvider),
    tenantIdOf: () => ref.read(activeTenantIdProvider),
  ),
);

final syncQueueDaoProvider = Provider<SyncQueueDao>(
  (ref) => SyncQueueDao(
    ref.watch(localDatabaseProvider),
    tenantIdOf: () => ref.read(activeTenantIdProvider),
  ),
);

final cachedCatalogDaoProvider = Provider<CachedCatalogDao>(
  (ref) => CachedCatalogDao(
    ref.watch(localDatabaseProvider),
    tenantIdOf: () => ref.read(activeTenantIdProvider),
  ),
);

/// Abstract: overridden by [auth_providers.dart] with the authenticated client.
final apiClientProvider = Provider<ApiClient>(
  (ref) =>
      throw UnimplementedError('apiClientProvider must be overridden by auth'),
);

final offlineCredentialStoreProvider = Provider<OfflineCredentialStore>(
  (ref) => OfflineCredentialStore(),
);

final biometricAuthGateProvider = Provider<BiometricAuthGate>(
  (ref) => BiometricAuthGate(),
);

final branchCacheProvider = Provider<BranchCache>(
  (ref) => BranchCache(),
);

/// Idle/background auto-lock policy (theft mitigation). Overridable in tests.
final appLockPolicyProvider = Provider<AppLockPolicy>(
  (ref) => const AppLockPolicy(enabled: false),
);
