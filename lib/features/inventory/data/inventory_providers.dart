import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/core_providers.dart';
import '../../sales/data/sales_providers.dart';
import '../application/stock_controller.dart';
import 'inventory_repository.dart';
import 'offline_inventory_service.dart';

export 'offline_inventory_service.dart';

final inventoryRepositoryProvider = Provider<InventoryRepository>(
  (ref) => InventoryRepository(
    apiClient: ref.watch(apiClientProvider),
    offlineService: ref.watch(offlineInventoryServiceProvider),
  ),
);

final offlineInventoryServiceProvider =
    Provider<OfflineInventoryService>((ref) {
  final catalogDao = ref.watch(cachedCatalogDaoProvider);
  final queue = ref.watch(syncQueueDaoProvider);
  final identity = ref.watch(deviceIdentityProvider);

  return OfflineInventoryService(
    catalogDao: catalogDao,
    queue: queue,
    tenantIdOf: () async => ref.read(sessionContextProvider).$1,
    branchIdOf: () => ref.read(posBranchIdProvider)(),
    deviceIdOf: () => identity.get(),
    userIdOf: () async => ref.read(sessionContextProvider).$2,
  );
});

final stockControllerProvider = NotifierProvider<StockController, StockState>(
  StockController.new,
);
