import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/core_providers.dart';
import '../../sales/data/sales_providers.dart';
import '../application/customers_controller.dart';
import 'customer_repository.dart';
import 'offline_customer_debt_service.dart';

export '../application/customers_controller.dart'
    show CustomersState, CustomersLoading, CustomersLoaded, CustomersFailure;
export 'offline_customer_debt_service.dart';

final customerRepositoryProvider = Provider<CustomerRepository>(
  (ref) {
    final cache = ref.watch(offlineCacheDaoProvider);
    final queue = ref.watch(syncQueueDaoProvider);
    final identity = ref.watch(deviceIdentityProvider);
    return CustomerRepository(
      apiClient: ref.watch(apiClientProvider),
      cache: cache,
      queue: queue,
      tenantIdOf: () async => ref.read(sessionContextProvider).$1,
      branchIdOf: () => ref.read(posBranchIdProvider)(),
      deviceIdOf: () => identity.get(),
    );
  },
);

final offlineCustomerDebtServiceProvider =
    Provider<OfflineCustomerDebtService>((ref) {
  final cache = ref.watch(offlineCacheDaoProvider);
  final queue = ref.watch(syncQueueDaoProvider);
  final receipts = ref.watch(localReceiptDaoProvider);
  final identity = ref.watch(deviceIdentityProvider);
  return OfflineCustomerDebtService(
    queue: queue,
    cache: cache,
    receipts: receipts,
    tenantIdOf: () async => ref.read(sessionContextProvider).$1,
    branchIdOf: () => ref.read(posBranchIdProvider)(),
    deviceIdOf: () => identity.get(),
    userIdOf: () async => ref.read(sessionContextProvider).$2,
  );
});

final customersControllerProvider =
    NotifierProvider<CustomersController, CustomersState>(
  CustomersController.new,
);
