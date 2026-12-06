import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jolinx_app/app/providers.dart';
import 'package:jolinx_app/app/theme/app_theme.dart';
import 'package:jolinx_app/core/network/connectivity_monitor.dart';
import 'package:jolinx_app/features/authentication/application/auth_controller.dart';
import 'package:jolinx_app/features/capabilities/domain/capabilities.dart';
import 'package:jolinx_app/features/dashboard/application/dashboard_controller.dart';
import 'package:jolinx_app/features/dashboard/data/dashboard_repository.dart';
import 'package:jolinx_app/features/dashboard/presentation/pages/dashboard_page.dart';
import 'package:jolinx_app/features/dashboard/presentation/widgets/cashflow_comparison_chart.dart';
import 'package:jolinx_app/features/dashboard/presentation/widgets/invoice_dashboard_sections.dart';
import 'package:jolinx_app/features/dashboard/presentation/widgets/revenue_line_chart.dart';
import 'package:jolinx_app/features/invoices/application/invoices_controller.dart';
import 'package:jolinx_app/features/invoices/domain/invoice.dart';
import 'package:jolinx_app/features/settings/application/settings_controller.dart';
import 'package:jolinx_app/features/settings/data/organization_repository.dart';
import 'package:jolinx_app/l10n/generated/app_localizations.dart';

class _FakeAuthController extends AuthController {
  @override
  AuthState build() => const AuthUnauthenticated();
}

class _FakeDashboardController extends DashboardController {
  _FakeDashboardController(this.initialLoaded);
  final DashboardLoaded initialLoaded;

  @override
  DashboardState build() => initialLoaded;

  @override
  Future<void> refresh({int trendDays = 30}) async {}

  @override
  Future<void> load({int trendDays = 30}) async {}
}

class _FakeInvoicesController extends InvoicesController {
  _FakeInvoicesController(this.items);
  final List<CustomerInvoiceSummary> items;

  @override
  InvoicesState build() =>
      InvoicesLoaded(items: items, total: items.length, page: 1);

  @override
  Future<void> load({
    String? search,
    InvoiceStatus? status,
    bool clearStatus = false,
    bool silent = false,
  }) async {}
}

class _FakeSettingsController extends SettingsController {
  _FakeSettingsController(this.org);
  final Organization org;

  @override
  SettingsState build() => SettingsLoaded(organization: org);

  @override
  Future<void> load({bool silent = false}) async {}
}

DashboardLoaded _samplePosState(DateTime now) {
  final todayStr = now.toIso8601String().substring(0, 10);
  return DashboardLoaded(
    summary: const DashboardSummary(
      branchName: 'Dar es Salaam',
      revenueToday: 350000,
      totalProducts: 42,
    ),
    lowStock: const [
      {'id': 'p1', 'productName': 'Cooking Oil 5L', 'quantityOnHand': 2},
    ],
    recentActivity: [
      {
        'id': 'a1',
        'type': 'sale',
        'description': 'Sale #101',
        'amount': 350000,
        'createdAt': now.toIso8601String(),
      },
    ],
    trendData: [
      SalesTrendPoint(label: todayStr, saleCount: 4, revenue: 350000),
    ],
    topProducts: const [
      {'productName': 'Sugar 1kg', 'totalQuantity': 12, 'totalRevenue': 60000},
    ],
  );
}

List<CustomerInvoiceSummary> _sampleInvoices(DateTime now) {
  final today = DateTime(now.year, now.month, now.day, 10);
  return [
    CustomerInvoiceSummary(
      id: 'inv-overdue',
      number: 'INV-202612-0001',
      customerId: 'c1',
      customerName: 'Juma Enterprises',
      status: InvoiceStatus.unpaid,
      issueDate: today.subtract(const Duration(days: 10)),
      dueDate: today.subtract(const Duration(days: 3)),
      totalAmount: 500000,
      amountPaid: 0,
      balanceDue: 500000,
    ),
    CustomerInvoiceSummary(
      id: 'inv-partial',
      number: 'INV-202612-0002',
      customerId: 'c2',
      customerName: 'Amina Traders',
      status: InvoiceStatus.partiallyPaid,
      issueDate: today.subtract(const Duration(days: 1)),
      dueDate: today.add(const Duration(days: 5)),
      totalAmount: 100,
      amountPaid: 40,
      balanceDue: 60,
      currency: 'USD',
      exchangeRate: 2650,
      baseCurrency: 'TZS',
      baseTotalAmount: 265000,
    ),
    CustomerInvoiceSummary(
      id: 'inv-paid',
      number: 'INV-202612-0003',
      customerId: 'c3',
      customerName: 'Swahili Tech',
      status: InvoiceStatus.paid,
      issueDate: today,
      dueDate: today.add(const Duration(days: 7)),
      totalAmount: 300000,
      amountPaid: 300000,
      balanceDue: 0,
    ),
    CustomerInvoiceSummary(
      id: 'pro-1',
      number: 'PRO-202612-0001',
      documentTitle: 'PROFORMA INVOICE',
      customerId: 'c4',
      customerName: 'Safari Tours',
      status: InvoiceStatus.unpaid,
      issueDate: today,
      dueDate: today.add(const Duration(days: 14)),
      totalAmount: 900000,
      amountPaid: 0,
      balanceDue: 900000,
    ),
    CustomerInvoiceSummary(
      id: 'inv-void',
      number: 'INV-202612-0004',
      customerId: 'c5',
      customerName: 'Voided Corp',
      status: InvoiceStatus.voided,
      issueDate: today,
      dueDate: today,
      totalAmount: 999999,
      amountPaid: 0,
      balanceDue: 999999,
    ),
  ];
}

Widget _hostDashboard({
  required Set<WorkspaceModule> modules,
  required List<CustomerInvoiceSummary> invoices,
  required DashboardLoaded posState,
  Organization organization =
      const Organization(name: 'Acme Services', currency: 'TZS'),
}) {
  return ProviderScope(
    overrides: [
      authControllerProvider.overrideWith(_FakeAuthController.new),
      dashboardControllerProvider
          .overrideWith(() => _FakeDashboardController(posState)),
      invoicesControllerProvider
          .overrideWith(() => _FakeInvoicesController(invoices)),
      settingsControllerProvider
          .overrideWith(() => _FakeSettingsController(organization)),
      enabledModulesProvider.overrideWithValue(modules),
      connectionQualityProvider.overrideWithValue(ConnectionQuality.online),
    ],
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      locale: const Locale('en'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      home: const DashboardPage(),
    ),
  );
}

void main() {
  group('DashboardWorkspaceMode & Invoice Metrics', () {
    test('resolves invoiceOnly, posOnly, and unified accurately', () {
      expect(
        resolveDashboardWorkspaceMode({WorkspaceModule.invoicing}),
        DashboardWorkspaceMode.invoiceOnly,
      );
      expect(
        resolveDashboardWorkspaceMode(
            {WorkspaceModule.pos, WorkspaceModule.inventory}),
        DashboardWorkspaceMode.posOnly,
      );
      expect(
        resolveDashboardWorkspaceMode({
          WorkspaceModule.pos,
          WorkspaceModule.invoicing,
        }),
        DashboardWorkspaceMode.unified,
      );
      expect(
        resolveDashboardWorkspaceMode(const {}),
        DashboardWorkspaceMode.posOnly,
      );
    });

    test(
        'computes base-currency billed, collected, unpaid, overdue, and proforma counts',
        () {
      final now = DateTime(2026, 12, 6, 10);
      final metrics = computeInvoiceDashboardMetrics(
        invoices: _sampleInvoices(now),
        selectedPeriod: 1, // 7 days
        now: now,
      );

      // In 7d window: inv-partial (265,000 billed, 106,000 paid) + inv-paid (300,000 billed, 300,000 paid)
      // Voided and proforma excluded from billed/receivables.
      expect(metrics.billedBase, 565000);
      expect(metrics.collectedBase, 406000);
      expect(metrics.billedCount, 2);
      expect(metrics.proformaCount, 1);

      // Open receivables across all dates: inv-overdue (500,000) + inv-partial (159,000)
      expect(metrics.unpaidBase, 659000);
      expect(metrics.openCount, 2);
      expect(metrics.overdueBase, 500000);
      expect(metrics.overdueCount, 1);

      // Overdue invoice sorts first in followUpInvoices
      expect(metrics.followUpInvoices.first.id, 'inv-overdue');
      expect(metrics.followUpInvoices.length, 2);
      expect(metrics.recentInvoices.length, 4);
    });
  });

  group('DashboardPage Adaptive Views', () {
    testWidgets(
        'Invoice-Only mode shows invoice KPIs, setup banner, chart, and follow-up queue without stock clutter',
        (tester) async {
      tester.view.physicalSize = const Size(430, 920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final now = DateTime.now();
      await tester.pumpWidget(
        _hostDashboard(
          modules: const {WorkspaceModule.invoicing, WorkspaceModule.crm},
          invoices: _sampleInvoices(now),
          posState: _samplePosState(now),
        ),
      );
      await tester.pumpAndSettle();

      // Invoice-Only canopy & setup banner
      expect(find.text('Invoices, Proformas & Client Collections'),
          findsOneWidget);
      expect(find.text('Make your invoices look trustworthy'), findsOneWidget);

      // 4 Invoice KPI cards
      expect(find.text('Collected (Paid)'), findsOneWidget);
      expect(find.text('Owed to You'), findsOneWidget);
      expect(find.text('Overdue Now'), findsOneWidget);
      expect(find.text('Total Billed'), findsOneWidget);

      // Quick actions tailored to invoicing (no Sell now or Stock)
      expect(find.text('New Invoice'), findsOneWidget);
      expect(find.text('All Invoices'), findsOneWidget);
      expect(find.text('Sell now'), findsNothing);
      expect(find.text('Stock'), findsNothing);

      // Chart & Follow-up sections
      expect(find.text('Billed vs Collected'), findsOneWidget);
      expect(find.byType(CashflowComparisonChart), findsOneWidget);
      expect(find.text('Needs Follow-Up (Unpaid & Overdue)'), findsOneWidget);
      expect(find.text('Recent Invoices & Proformas'), findsOneWidget);
      expect(find.text('Juma Enterprises'), findsOneWidget);
    });

    testWidgets(
        'POS-Only mode preserves store revenue, products, and stock alerts',
        (tester) async {
      tester.view.physicalSize = const Size(430, 920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final now = DateTime.now();
      await tester.pumpWidget(
        _hostDashboard(
          modules: const {WorkspaceModule.pos, WorkspaceModule.inventory},
          invoices: const [],
          posState: _samplePosState(now),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Sell now'), findsOneWidget);
      expect(find.text('Stock'), findsOneWidget);
      expect(find.byType(RevenueLineChart), findsOneWidget);
      expect(find.text('Top Products'), findsOneWidget);
      expect(find.text('Low Stock'), findsOneWidget);
      expect(find.text('Billed vs Collected'), findsNothing);
    });

    testWidgets(
        'Unified (Both POS + Invoicing) shows combined KPIs, cashflow mix chart, and both queues',
        (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final now = DateTime.now();
      await tester.pumpWidget(
        _hostDashboard(
          modules: const {
            WorkspaceModule.pos,
            WorkspaceModule.invoicing,
            WorkspaceModule.inventory,
          },
          invoices: _sampleInvoices(now),
          posState: _samplePosState(now),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Counter POS + B2B Invoices in one workspace'),
          findsOneWidget);
      expect(find.text('Total Collected'), findsOneWidget);
      expect(find.text('POS Counter Sales'), findsOneWidget);
      expect(find.text('Invoice Owed (AR)'), findsOneWidget);
      expect(find.text('Sell now'), findsOneWidget);
      expect(find.text('New Invoice'), findsOneWidget);
      expect(find.text('Cashflow Mix: POS vs Invoices'), findsOneWidget);
      expect(find.byType(CashflowComparisonChart), findsOneWidget);
      expect(find.text('Needs Follow-Up (Unpaid & Overdue)'), findsOneWidget);
      expect(find.text('Low Stock'), findsOneWidget);
    });
  });
}
