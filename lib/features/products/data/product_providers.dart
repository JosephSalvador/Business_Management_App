import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/catalog_controller.dart';
import '../application/products_controller.dart';
import 'product_repository.dart';

import '../../../core/di/core_providers.dart';
import '../../sales/data/sales_providers.dart';

final productRepositoryProvider = Provider<ProductRepository>(
  (ref) {
    final cache = ref.watch(offlineCacheDaoProvider);
    final queue = ref.watch(syncQueueDaoProvider);
    final catalogDao = ref.watch(cachedCatalogDaoProvider);
    final identity = ref.watch(deviceIdentityProvider);
    return ProductRepository(
      apiClient: ref.watch(apiClientProvider),
      cache: cache,
      queue: queue,
      catalogDao: catalogDao,
      tenantIdOf: () async => ref.read(sessionContextProvider).$1,
      branchIdOf: () => ref.read(posBranchIdProvider)(),
      deviceIdOf: () => identity.get(),
    );
  },
);

final catalogControllerProvider =
    NotifierProvider<CatalogController, CatalogState>(
  CatalogController.new,
);

final productsControllerProvider =
    NotifierProvider<ProductsController, ProductsState>(
  ProductsController.new,
);
