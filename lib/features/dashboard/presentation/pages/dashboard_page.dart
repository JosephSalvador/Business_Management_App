import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../app/providers.dart';
import '../../../../l10n/generated/app_localizations.dart';
import '../../../../l10n/loc.dart';
import '../../../authentication/application/auth_controller.dart';
import '../../../../core/network/connectivity_monitor.dart';
import '../../../../shared/design_system/app_colors.dart';
import '../../../../shared/design_system/responsive.dart';
import '../../../../shared/format/money.dart';
import '../../application/dashboard_controller.dart';
import '../../data/dashboard_repository.dart' show DashboardSummary;
import '../widgets/cashflow_comparison_chart.dart';
import '../widgets/invoice_dashboard_sections.dart';
import '../widgets/revenue_line_chart.dart';
import '../../../../app/router.dart';
import '../../../capabilities/domain/capabilities.dart';
import '../../../invoices/application/invoices_controller.dart';
import '../../../invoices/domain/invoice.dart';
import '../../../notifications/presentation/widgets/notification_bell_button.dart';
import '../../../settings/application/settings_controller.dart';
import '../../../settings/data/organization_repository.dart';

class DashboardPage extends ConsumerStatefulWidget {
  const DashboardPage({super.key});

  @override
  ConsumerState<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends ConsumerState<DashboardPage> {
  int _selectedPeriod = 1;

  @override
  void initState() {
    super.initState();
    Future.microtask(() => _loadForPeriod());
  }

  int _trendDaysForPeriod() {
    switch (_selectedPeriod) {
      case 0:
        return 1;
      case 1:
        return 7;
      case 2:
        return 30;
      case 3:
        return 30;
      default:
        return 30;
    }
  }

  void _loadForPeriod() {
    ref
        .read(dashboardControllerProvider.notifier)
        .refresh(trendDays: _trendDaysForPeriod());
    final enabled = ref.read(enabledModulesProvider);
    if (enabled.contains(WorkspaceModule.invoicing)) {
      ref.read(invoicesControllerProvider.notifier).load(silent: true);
      ref.read(settingsControllerProvider.notifier).load(silent: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(dashboardControllerProvider);
    final auth = ref.watch(authControllerProvider);
    final connection = ref.watch(connectionQualityProvider);
    final enabledModules = ref.watch(enabledModulesProvider);
    final mode = resolveDashboardWorkspaceMode(enabledModules);
    final invoicesState = ref.watch(invoicesControllerProvider);
    final settingsState = ref.watch(settingsControllerProvider);

    final invoices = invoicesState is InvoicesLoaded
        ? invoicesState.items
        : const <CustomerInvoiceSummary>[];
    final Organization? organization =
        settingsState is SettingsLoaded ? settingsState.organization : null;

    final userName = auth is AuthAuthenticated
        ? auth.session.user.fullName.split(' ').first
        : '';
    final isImpersonation =
        auth is AuthAuthenticated && auth.session.user.isImpersonation;

    final effectiveLoaded = switch (state) {
      DashboardLoaded() => state,
      DashboardFailure() when mode == DashboardWorkspaceMode.invoiceOnly =>
        const DashboardLoaded(
          summary: DashboardSummary(
            branchName: '',
            revenueToday: 0,
            totalProducts: 0,
          ),
          lowStock: [],
          recentActivity: [],
          trendData: [],
          topProducts: [],
          isFromCache: true,
        ),
      DashboardLoading()
          when mode == DashboardWorkspaceMode.invoiceOnly &&
              invoicesState is InvoicesLoaded =>
        const DashboardLoaded(
          summary: DashboardSummary(
            branchName: '',
            revenueToday: 0,
            totalProducts: 0,
          ),
          lowStock: [],
          recentActivity: [],
          trendData: [],
          topProducts: [],
        ),
      _ => null,
    };

    return Scaffold(
      body: effectiveLoaded == null
          ? (state is DashboardFailure
              ? _ErrorView(
                  message: state.message,
                  onRetry: _loadForPeriod,
                )
              : const Center(child: CircularProgressIndicator()))
          : RefreshIndicator(
              onRefresh: () async => _loadForPeriod(),
              child: _DashboardBody(
                state: effectiveLoaded,
                mode: mode,
                invoices: invoices,
                organization: organization,
                selectedPeriod: _selectedPeriod,
                onPeriodChanged: (i) {
                  setState(() => _selectedPeriod = i);
                  _loadForPeriod();
                },
                userName: userName,
                connectionQuality: connection,
                isImpersonation: isImpersonation,
              ),
            ),
    );
  }
}

// ── Dashboard Body ────────────────────────────────────────────────

class _DashboardBody extends StatelessWidget {
  const _DashboardBody({
    required this.state,
    required this.mode,
    required this.invoices,
    required this.organization,
    required this.selectedPeriod,
    required this.onPeriodChanged,
    required this.userName,
    required this.connectionQuality,
    this.isImpersonation = false,
  });

  final DashboardLoaded state;
  final DashboardWorkspaceMode mode;
  final List<CustomerInvoiceSummary> invoices;
  final Organization? organization;
  final int selectedPeriod;
  final ValueChanged<int> onPeriodChanged;
  final String userName;
  final ConnectionQuality connectionQuality;
  final bool isImpersonation;

  List<SalesTrendPoint> _filteredTrend() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    if (selectedPeriod == 0) {
      return state.trendData;
    }
    return state.trendData.where((p) {
      try {
        final d = DateTime.parse(p.label);
        final day = DateTime(d.year, d.month, d.day);
        switch (selectedPeriod) {
          case 1:
            return day.isAfter(today.subtract(const Duration(days: 8)));
          case 2:
            return day.isAfter(today.subtract(const Duration(days: 31)));
          case 3:
            return day.month == now.month && day.year == now.year;
        }
      } catch (_) {}
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final loc = context.loc;
    final isSw = Localizations.localeOf(context).languageCode == 'sw';
    final isDesktop = Responsive.isDesktop(context);
    final padding = Responsive.getPagePadding(context);
    final trend = _filteredTrend();
    final revenue = trend.fold<double>(0, (s, p) => s + p.revenue);
    final transactions = trend.fold<int>(0, (s, p) => s + p.saleCount);
    final baseCurrency = (organization?.currency != null &&
            organization!.currency!.trim().isNotEmpty)
        ? organization!.currency!.trim().toUpperCase()
        : 'TZS';
    final invoicePrefix = organization?.invoicePrefix;
    final invoiceMetrics = mode == DashboardWorkspaceMode.posOnly
        ? null
        : computeInvoiceDashboardMetrics(
            invoices: invoices,
            selectedPeriod: selectedPeriod,
          );

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        if (isImpersonation) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFF59E0B)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.shield_outlined,
                      size: 18, color: Color(0xFFB45309)),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Hali ya Usaidizi (Support Mode) — Umeingia kama Msimamizi wa Jolinx kusaidia duka hili.',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF92400E),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        if (state.isFromCache) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.resolveCardBackground(context),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color:
                      AppColors.resolveOutline(context).withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.cloud_off_rounded,
                    size: 16,
                    color: AppColors.warning,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      loc.dashboardCachedBanner,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.resolveTextSecondary(context),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
        _GreetingHeader(
          userName: userName,
          connectionQuality: connectionQuality,
          mode: mode,
        ),
        Padding(
          padding: padding.copyWith(top: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _PeriodSelector(
                selected: selectedPeriod,
                onChanged: onPeriodChanged,
              ),
              if (mode == DashboardWorkspaceMode.invoiceOnly &&
                  InvoiceSetupBanner.needsSetup(organization)) ...[
                const SizedBox(height: 14),
                InvoiceSetupBanner(
                  organization: organization!,
                  isSwahili: isSw,
                ),
              ],
              const SizedBox(height: 16),
              _buildModeKpis(
                context: context,
                loc: loc,
                isSw: isSw,
                isDesktop: isDesktop,
                revenue: revenue,
                transactions: transactions,
                baseCurrency: baseCurrency,
                invoiceMetrics: invoiceMetrics,
              ),
              const SizedBox(height: 24),
              _SectionHeader(title: loc.dashboardQuickActions),
              const SizedBox(height: 12),
              _QuickActions(loc: loc, mode: mode),
              const SizedBox(height: 24),
              if (mode == DashboardWorkspaceMode.invoiceOnly) ...[
                _SectionHeader(
                  title:
                      isSw ? 'Uliyotoza vs Iliyolipwa' : 'Billed vs Collected',
                  trailing: Text(
                    _periodLabel(loc),
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.resolveTextTertiary(context),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: CashflowComparisonChart(
                      points: invoiceMetrics!.buildBilledVsCollectedPoints(
                        selectedPeriod: selectedPeriod,
                      ),
                      primaryLabel: isSw ? 'Uliyotoza' : 'Billed',
                      secondaryLabel: isSw ? 'Iliyolipwa' : 'Collected',
                      currency: baseCurrency,
                      emptyText: isSw
                          ? 'Hakuna ankara katika kipindi hiki'
                          : 'No invoices in this period yet',
                      primaryColor: const Color(0xFF99F6E4),
                      secondaryColor: const Color(0xFF0D9488),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                _buildInvoiceListsSection(
                  context: context,
                  isSw: isSw,
                  isDesktop: isDesktop,
                  metrics: invoiceMetrics,
                  invoicePrefix: invoicePrefix,
                  baseCurrency: baseCurrency,
                ),
                const SizedBox(height: 32),
              ] else if (mode == DashboardWorkspaceMode.unified) ...[
                _SectionHeader(
                  title: isSw
                      ? 'Mtiririko: POS vs Malipo ya Ankara'
                      : 'Cashflow Mix: POS vs Invoices',
                  trailing: Text(
                    _periodLabel(loc),
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.resolveTextTertiary(context),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: CashflowComparisonChart(
                      points: invoiceMetrics!.buildPosVsInvoicePoints(
                        posTrend: trend,
                        selectedPeriod: selectedPeriod,
                      ),
                      primaryLabel: isSw ? 'POS Kaunta' : 'POS Counter',
                      secondaryLabel:
                          isSw ? 'Ankara Zilizolipwa' : 'Invoice Paid',
                      currency: baseCurrency,
                      emptyText: isSw
                          ? 'Hakuna mauzo au malipo ya ankara bado'
                          : 'No POS sales or invoice payments yet',
                      primaryColor: const Color(0xFF1565C0),
                      secondaryColor: const Color(0xFF0D9488),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                _buildInvoiceListsSection(
                  context: context,
                  isSw: isSw,
                  isDesktop: isDesktop,
                  metrics: invoiceMetrics,
                  invoicePrefix: invoicePrefix,
                  baseCurrency: baseCurrency,
                ),
                const SizedBox(height: 24),
                if (state.lowStock.isNotEmpty) ...[
                  _SectionHeader(
                    title: loc.dashboardLowStockAlert,
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.errorContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${state.lowStock.length}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.error,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _LowStockCards(items: state.lowStock, loc: loc),
                  const SizedBox(height: 24),
                ],
                if (state.topProducts.isNotEmpty) ...[
                  _SectionHeader(title: loc.dashboardTopProducts),
                  const SizedBox(height: 12),
                  _TopProductsList(products: state.topProducts, loc: loc),
                  const SizedBox(height: 24),
                ],
                if (state.recentActivity.isNotEmpty) ...[
                  _SectionHeader(title: loc.dashboardRecentActivity),
                  const SizedBox(height: 12),
                  _ActivityFeed(items: state.recentActivity, loc: loc),
                  const SizedBox(height: 24),
                ],
                const SizedBox(height: 16),
              ] else ...[
                _SectionHeader(
                  title: loc.dashboardRevenueTrend,
                  trailing: Text(
                    _periodLabel(loc),
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.resolveTextTertiary(context),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: RevenueLineChart(dataPoints: trend),
                  ),
                ),
                const SizedBox(height: 24),
                if (state.topProducts.isNotEmpty) ...[
                  _SectionHeader(title: loc.dashboardTopProducts),
                  const SizedBox(height: 12),
                  _TopProductsList(products: state.topProducts, loc: loc),
                  const SizedBox(height: 24),
                ],
                if (state.lowStock.isNotEmpty) ...[
                  _SectionHeader(
                    title: loc.dashboardLowStockAlert,
                    trailing: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.errorContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${state.lowStock.length}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.error,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _LowStockCards(items: state.lowStock, loc: loc),
                  const SizedBox(height: 24),
                ],
                if (state.recentActivity.isNotEmpty) ...[
                  _SectionHeader(title: loc.dashboardRecentActivity),
                  const SizedBox(height: 12),
                  _ActivityFeed(items: state.recentActivity, loc: loc),
                  const SizedBox(height: 24),
                ],
                if (state.lowStock.isEmpty && state.recentActivity.isEmpty)
                  _EmptyDashboard(loc: loc),
                const SizedBox(height: 32),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildModeKpis({
    required BuildContext context,
    required AppLocalizations loc,
    required bool isSw,
    required bool isDesktop,
    required double revenue,
    required int transactions,
    required String baseCurrency,
    required InvoiceDashboardMetrics? invoiceMetrics,
  }) {
    if (mode == DashboardWorkspaceMode.posOnly) {
      if (isDesktop) {
        return Row(
          children: [
            Expanded(
              child: _KpiCard(
                label: loc.dashboardRevenueLabel,
                value: formatMoney(revenue),
                icon: Icons.attach_money_rounded,
                color: const Color(0xFF1565C0),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _KpiCard(
                label: loc.dashboardTransactionsLabel,
                value: '$transactions',
                icon: Icons.receipt_long_rounded,
                color: const Color(0xFF00B894),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _KpiCard(
                label: loc.dashboardTotalProducts,
                value: '${state.summary.totalProducts}',
                icon: Icons.inventory_2_outlined,
                color: const Color(0xFFF59E0B),
              ),
            ),
          ],
        );
      }
      return Column(
        children: [
          Row(
            children: [
              Expanded(
                child: _KpiCard(
                  label: loc.dashboardRevenueLabel,
                  value: formatMoney(revenue),
                  icon: Icons.attach_money_rounded,
                  color: const Color(0xFF1565C0),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _KpiCard(
                  label: loc.dashboardTotalProducts,
                  value: '${state.summary.totalProducts}',
                  icon: Icons.inventory_2_outlined,
                  color: const Color(0xFF00B894),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          _KpiCard(
            label: loc.dashboardTransactionsLabel,
            value: '$transactions',
            icon: Icons.receipt_long_rounded,
            color: const Color(0xFFF59E0B),
          ),
        ],
      );
    }

    final m = invoiceMetrics!;
    final List<Widget> cards;
    if (mode == DashboardWorkspaceMode.invoiceOnly) {
      cards = [
        _KpiCard(
          label: isSw ? 'Pesa Iliyoingia (Paid)' : 'Collected (Paid)',
          value: formatMoney(m.collectedBase, symbol: baseCurrency),
          icon: Icons.payments_outlined,
          color: AppColors.success,
          onTap: () => context.push(Routes.invoices),
        ),
        _KpiCard(
          label: isSw ? 'Unayodai (Unpaid)' : 'Owed to You',
          subtitle: isSw
              ? 'Ankara ${m.openCount} za wazi'
              : '${m.openCount} open invoices',
          value: formatMoney(m.unpaidBase, symbol: baseCurrency),
          icon: Icons.hourglass_bottom_rounded,
          color: AppColors.warning,
          onTap: () => context.push(Routes.invoices),
        ),
        _KpiCard(
          label: isSw ? 'Zilizochelewa' : 'Overdue Now',
          subtitle: m.overdueCount > 0
              ? (isSw
                  ? '${m.overdueCount} zimepita muda'
                  : '${m.overdueCount} past due')
              : (isSw ? 'Zote ziko sawa' : 'All on schedule'),
          value: formatMoney(m.overdueBase, symbol: baseCurrency),
          icon: Icons.warning_amber_rounded,
          color: m.overdueCount > 0 ? AppColors.error : AppColors.success,
          onTap: () => context.push(Routes.invoices),
        ),
        _KpiCard(
          label: isSw ? 'Jumla Uliyotoza' : 'Total Billed',
          subtitle: isSw
              ? '${m.billedCount} ankara • ${m.proformaCount} proforma'
              : '${m.billedCount} invoices • ${m.proformaCount} quotes',
          value: formatMoney(m.billedBase, symbol: baseCurrency),
          icon: Icons.receipt_long_rounded,
          color: const Color(0xFF0D9488),
          onTap: () => context.push(Routes.invoices),
        ),
      ];
    } else {
      // Both POS + Invoicing
      final totalCollected = revenue + m.collectedBase;
      cards = [
        _KpiCard(
          label: isSw ? 'Jumla Pesa Iliyoingia' : 'Total Collected',
          subtitle:
              isSw ? 'POS + Ankara zilizolipwa' : 'POS + Invoice payments',
          value: formatMoney(totalCollected, symbol: baseCurrency),
          icon: Icons.account_balance_wallet_outlined,
          color: const Color(0xFF1565C0),
        ),
        _KpiCard(
          label: isSw ? 'Mauzo ya POS' : 'POS Counter Sales',
          subtitle: isSw ? 'Miamala $transactions' : '$transactions sales',
          value: formatMoney(revenue, symbol: baseCurrency),
          icon: Icons.point_of_sale_rounded,
          color: AppColors.success,
          onTap: () => context.go('/home?tab=2'),
        ),
        _KpiCard(
          label: isSw ? 'Madeni ya Ankara' : 'Invoice Owed (AR)',
          subtitle: m.overdueCount > 0
              ? (isSw
                  ? '${m.openCount} wazi • ${m.overdueCount} zimechelewa'
                  : '${m.openCount} open • ${m.overdueCount} overdue')
              : (isSw ? '${m.openCount} ankara wazi' : '${m.openCount} open'),
          value: formatMoney(m.unpaidBase, symbol: baseCurrency),
          icon: Icons.hourglass_bottom_rounded,
          color: m.overdueCount > 0 ? AppColors.error : AppColors.warning,
          onTap: () => context.push(Routes.invoices),
        ),
        _KpiCard(
          label: loc.dashboardTotalProducts,
          subtitle: state.lowStock.isNotEmpty
              ? (isSw
                  ? '${state.lowStock.length} zinakaribia kwisha'
                  : '${state.lowStock.length} low stock')
              : null,
          value: '${state.summary.totalProducts}',
          icon: Icons.inventory_2_outlined,
          color: const Color(0xFFF59E0B),
          onTap: () => context.go('/home?tab=1'),
        ),
      ];
    }

    if (isDesktop) {
      return Row(
        children: [
          for (var i = 0; i < cards.length; i++) ...[
            if (i > 0) const SizedBox(width: 12),
            Expanded(child: cards[i]),
          ],
        ],
      );
    }

    return Column(
      children: [
        Row(
          children: [
            Expanded(child: cards[0]),
            const SizedBox(width: 10),
            Expanded(child: cards[1]),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: cards[2]),
            const SizedBox(width: 10),
            Expanded(child: cards[3]),
          ],
        ),
      ],
    );
  }

  Widget _buildInvoiceListsSection({
    required BuildContext context,
    required bool isSw,
    required bool isDesktop,
    required InvoiceDashboardMetrics metrics,
    required String? invoicePrefix,
    required String baseCurrency,
  }) {
    final followUpSection = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          title: isSw
              ? 'Zinahitaji Ufuatiliaji (Zinadaiwa)'
              : 'Needs Follow-Up (Unpaid & Overdue)',
          trailing: TextButton(
            onPressed: () => context.push(Routes.invoices),
            child: Text(isSw ? 'Zote →' : 'View all →'),
          ),
        ),
        const SizedBox(height: 8),
        InvoiceFollowUpCard(
          invoices: metrics.followUpInvoices,
          invoicePrefix: invoicePrefix,
          baseCurrency: baseCurrency,
          isSwahili: isSw,
        ),
      ],
    );

    final recentSection = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          title: isSw
              ? 'Ankara & Proforma za Hivi Karibuni'
              : 'Recent Invoices & Proformas',
          trailing: TextButton(
            onPressed: () => context.push(Routes.invoices),
            child: Text(isSw ? 'Zote →' : 'View all →'),
          ),
        ),
        const SizedBox(height: 8),
        RecentInvoicesCard(
          invoices: metrics.recentInvoices,
          invoicePrefix: invoicePrefix,
          isSwahili: isSw,
        ),
      ],
    );

    if (isDesktop) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: followUpSection),
          const SizedBox(width: 16),
          Expanded(child: recentSection),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        followUpSection,
        const SizedBox(height: 24),
        recentSection,
      ],
    );
  }

  String _periodLabel(AppLocalizations loc) {
    switch (selectedPeriod) {
      case 0:
        return loc.dashboardPeriodToday;
      case 1:
        return loc.dashboardDays7;
      case 2:
        return loc.dashboardDays30;
      case 3:
        return loc.dashboardPeriodThisMonth;
      default:
        return '';
    }
  }
}

// ── Branded Curved Canopy Header ─────────────────────────────────

class _GreetingHeader extends ConsumerWidget {
  const _GreetingHeader({
    required this.userName,
    required this.connectionQuality,
    required this.mode,
  });
  final String userName;
  final ConnectionQuality connectionQuality;
  final DashboardWorkspaceMode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loc = context.loc;
    final isSw = Localizations.localeOf(context).languageCode == 'sw';
    final hour = DateTime.now().hour;
    final greeting = hour < 12
        ? loc.dashboardGreetingMorning
        : hour < 17
            ? loc.dashboardGreetingAfternoon
            : loc.dashboardGreetingEvening;
    final name = userName.isNotEmpty ? ', $userName' : '';
    final isOnline = connectionQuality == ConnectionQuality.online;

    final List<Color> canopyColors = switch (mode) {
      DashboardWorkspaceMode.invoiceOnly => const [
          Color(0xFF0F766E),
          Color(0xFF0D9488),
          Color(0xFF14B8A6),
        ],
      DashboardWorkspaceMode.unified => const [
          Color(0xFF1E3A8A),
          Color(0xFF1565C0),
          Color(0xFF0D9488),
        ],
      DashboardWorkspaceMode.posOnly => const [
          Color(0xFF0D47A1),
          Color(0xFF1565C0),
          Color(0xFF1976D2),
        ],
    };

    final String tagline = switch (mode) {
      DashboardWorkspaceMode.invoiceOnly => isSw
          ? 'Ankara, Proforma & Makusanyo ya Wateja'
          : 'Invoices, Proformas & Client Collections',
      DashboardWorkspaceMode.unified => isSw
          ? 'Kaunta ya POS + Ankara za Biashara sehemu moja'
          : 'Counter POS + B2B Invoices in one workspace',
      DashboardWorkspaceMode.posOnly =>
        'Simamia biashara yako yote sehemu moja',
    };

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: canopyColors,
        ),
        borderRadius: const BorderRadius.only(
          bottomLeft: Radius.circular(32),
          bottomRight: Radius.circular(32),
        ),
        boxShadow: [
          BoxShadow(
            color: canopyColors.first.withValues(alpha: 0.22),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top Bar: Avatar, JOLINX title & Notification bell with connection dot
          Row(
            children: [
              // Avatar with online status ring
              Stack(
                alignment: Alignment.bottomRight,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.2),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.4),
                        width: 1.5,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      userName.isNotEmpty ? userName[0].toUpperCase() : 'J',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 18,
                      ),
                    ),
                  ),
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color:
                          isOnline ? const Color(0xFF00E676) : AppColors.error,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 10),
              // Brand Wordmark
              const Expanded(
                child: Text(
                  'JOLINX',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.2,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // Subscription Tier Pill
              const Flexible(
                flex: 0,
                child: _SubscriptionStatusPill(),
              ),
              const SizedBox(width: 8),
              // Top Right Actions
              Container(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const NotificationBellButton(),
              ),
            ],
          ),
          const SizedBox(height: 18),
          // Greeting & User Name
          Text(
            '$greeting$name',
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              letterSpacing: -0.3,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          // Brand Tagline
          Text(
            tagline,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w400,
              color: Colors.white.withValues(alpha: 0.88),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Subscription Tier Status Pill ─────────────────────────────────

class _SubscriptionStatusPill extends ConsumerWidget {
  const _SubscriptionStatusPill();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entitlement = ref.watch(subscriptionEntitlementControllerProvider);
    final enabledModules = ref.watch(enabledModulesProvider);
    final hasPos = enabledModules.contains(WorkspaceModule.pos);
    final hasInvoicing = enabledModules.contains(WorkspaceModule.invoicing);
    final isSw = Localizations.localeOf(context).languageCode == 'sw';

    String label;
    IconData icon;
    Color bg;
    Color fg;

    if (entitlement == null || entitlement.isTrial) {
      final days = entitlement != null
          ? entitlement.trialEndsAt.difference(DateTime.now()).inDays
          : 14;
      final effectiveDays = days < 0 ? 0 : days;
      label = isSw ? 'Trial ($effectiveDays siku)' : 'Trial ($effectiveDays d)';
      icon = Icons.stars_rounded;
      bg = const Color(0xFFF59E0B).withValues(alpha: 0.25);
      fg = const Color(0xFFFDE68A);
    } else if (entitlement.isActive) {
      if (hasInvoicing && !hasPos) {
        label = isSw ? 'Ankara Pekee' : 'Invoice Pro';
        icon = Icons.receipt_long_rounded;
        bg = const Color(0xFF0D9488).withValues(alpha: 0.35);
        fg = const Color(0xFF99F6E4);
      } else {
        label = isSw ? 'Pro Imelipiwa' : 'Pro Active';
        icon = Icons.verified_rounded;
        bg = const Color(0xFF10B981).withValues(alpha: 0.25);
        fg = const Color(0xFFA7F3D0);
      }
    } else {
      label = isSw ? 'Kifurushi cha Bure' : 'Free Backstop';
      icon = Icons.shield_outlined;
      bg = Colors.white.withValues(alpha: 0.15);
      fg = Colors.white;
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => context.push(Routes.billing),
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: fg.withValues(alpha: 0.4), width: 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: fg),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  color: fg,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Period Selector ──────────────────────────────────────────────

class _PeriodSelector extends StatelessWidget {
  const _PeriodSelector({required this.selected, required this.onChanged});
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final loc = context.loc;
    final labels = [
      loc.dashboardPeriodDay,
      loc.dashboardPeriodWeek,
      loc.dashboardPeriodMonth,
      loc.dashboardPeriodYear,
    ];
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(10),
      ),
      padding: const EdgeInsets.all(4),
      child: Row(
        children: List.generate(labels.length, (i) {
          final isSelected = selected == i;
          return Expanded(
            child: GestureDetector(
              onTap: () => onChanged(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                ),
                alignment: Alignment.center,
                child: Text(
                  labels[i],
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: isSelected
                        ? AppColors.onPrimary
                        : AppColors.resolveTextSecondary(context),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

// ── KPI Card ─────────────────────────────────────────────────────

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.subtitle,
    this.onTap,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final String? subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: isDark
                ? AppColors.resolveCardBackground(context)
                : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppColors.resolveOutline(context).withValues(alpha: 0.35),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    alignment: Alignment.center,
                    child: Icon(icon, color: color, size: 18),
                  ),
                  const Spacer(),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: AppColors.resolveTextTertiary(context),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                value,
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: AppColors.resolveTextPrimary(context),
                  letterSpacing: -0.4,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 3),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.resolveTextSecondary(context),
                  fontWeight: FontWeight.w600,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (subtitle != null && subtitle!.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.resolveTextTertiary(context),
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

// ── Section Header ──────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.resolveTextPrimary(context),
            ),
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 8),
          trailing!,
        ],
      ],
    );
  }
}

// ── Quick Actions ────────────────────────────────────────────────

class _QuickActions extends ConsumerWidget {
  const _QuickActions({required this.loc, required this.mode});
  final AppLocalizations loc;
  final DashboardWorkspaceMode mode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isSw = Localizations.localeOf(context).languageCode == 'sw';

    final actions = switch (mode) {
      DashboardWorkspaceMode.invoiceOnly => <_ActionData>[
          _ActionData(
            Icons.post_add_rounded,
            isSw ? 'Ankara Mpya' : 'New Invoice',
            const Color(0xFF0D9488),
            () => context.push(Routes.invoiceNew),
          ),
          _ActionData(
            Icons.receipt_long_outlined,
            isSw ? 'Orodha ya Ankara' : 'All Invoices',
            const Color(0xFF6366F1),
            () => context.push(Routes.invoices),
          ),
          _ActionData(
            Icons.person_add_alt_1_rounded,
            loc.dashboardAddCustomer,
            const Color(0xFF00B894),
            () => context.push('/customers/new'),
          ),
          _ActionData(
            Icons.account_balance_wallet_outlined,
            loc.dashboardAddExpense,
            const Color(0xFFF59E0B),
            () => context.push('/expenses/new'),
          ),
        ],
      DashboardWorkspaceMode.posOnly => <_ActionData>[
          _ActionData(
            Icons.point_of_sale_rounded,
            loc.dashboardSellNow,
            const Color(0xFF1565C0),
            () => context.push(Routes.pos),
          ),
          _ActionData(
            Icons.person_add_alt_1_rounded,
            loc.dashboardAddCustomer,
            const Color(0xFF00B894),
            () => context.push('/customers/new'),
          ),
          _ActionData(
            Icons.receipt_long_rounded,
            loc.dashboardAddExpense,
            const Color(0xFFF59E0B),
            () => context.push('/expenses/new'),
          ),
          _ActionData(
            Icons.inventory_2_rounded,
            loc.dashboardViewStock,
            const Color(0xFF6C5CE7),
            () => context.go('/home?tab=1'),
          ),
        ],
      DashboardWorkspaceMode.unified => <_ActionData>[
          _ActionData(
            Icons.point_of_sale_rounded,
            loc.dashboardSellNow,
            const Color(0xFF1565C0),
            () => context.push(Routes.pos),
          ),
          _ActionData(
            Icons.post_add_rounded,
            isSw ? 'Ankara Mpya' : 'New Invoice',
            const Color(0xFF0D9488),
            () => context.push(Routes.invoiceNew),
          ),
          _ActionData(
            Icons.person_add_alt_1_rounded,
            loc.dashboardAddCustomer,
            const Color(0xFF00B894),
            () => context.push('/customers/new'),
          ),
          _ActionData(
            Icons.receipt_long_rounded,
            loc.dashboardAddExpense,
            const Color(0xFFF59E0B),
            () => context.push('/expenses/new'),
          ),
        ],
    };

    return Row(
      children: List.generate(actions.length, (i) {
        final a = actions[i];
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(
              left: i == 0 ? 0 : 5,
              right: i == actions.length - 1 ? 0 : 5,
            ),
            child: _ActionGridTile(data: a),
          ),
        );
      }),
    );
  }
}

class _ActionData {
  const _ActionData(this.icon, this.label, this.color, this.onTap);
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
}

class _ActionGridTile extends StatelessWidget {
  const _ActionGridTile({required this.data});
  final _ActionData data;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: data.onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
          decoration: BoxDecoration(
            color: isDark
                ? AppColors.resolveCardBackground(context)
                : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppColors.resolveOutline(context).withValues(alpha: 0.35),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: data.color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: Icon(data.icon, color: data.color, size: 22),
              ),
              const SizedBox(height: 8),
              Text(
                data.label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.resolveTextPrimary(context),
                ),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Top Products ─────────────────────────────────────────────────

class _TopProductsList extends StatelessWidget {
  const _TopProductsList({required this.products, required this.loc});
  final List<Map<String, dynamic>> products;
  final AppLocalizations loc;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Column(
        children: [
          for (var i = 0; i < products.length; i++) ...[
            _TopProductTile(
              rank: i + 1,
              name: products[i]['productName'] ?? '',
              quantity: (products[i]['totalQuantity'] ?? 0).toDouble(),
              revenue: (products[i]['totalRevenue'] ?? 0).toDouble(),
              loc: loc,
            ),
            if (i < products.length - 1) const Divider(height: 1, indent: 56),
          ],
        ],
      ),
    );
  }
}

class _TopProductTile extends StatelessWidget {
  const _TopProductTile({
    required this.rank,
    required this.name,
    required this.quantity,
    required this.revenue,
    required this.loc,
  });

  final int rank;
  final String name;
  final double quantity;
  final double revenue;
  final AppLocalizations loc;

  @override
  Widget build(BuildContext context) {
    final medalColor = rank == 1
        ? const Color(0xFFFFD700)
        : rank == 2
            ? const Color(0xFFC0C0C0)
            : rank == 3
                ? const Color(0xFFCD7F32)
                : AppColors.resolveTextTertiary(context);

    return ListTile(
      leading: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: medalColor.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(8),
        ),
        alignment: Alignment.center,
        child: Text(
          '$rank',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: medalColor,
          ),
        ),
      ),
      title: Text(
        name,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w500,
          color: AppColors.resolveTextPrimary(context),
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        loc.dashboardUnitsSold(quantity.toInt()),
        style: TextStyle(
          fontSize: 12,
          color: AppColors.resolveTextTertiary(context),
        ),
      ),
      trailing: Text(
        formatMoney(revenue),
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: AppColors.resolveTextPrimary(context),
        ),
      ),
    );
  }
}

// ── Low Stock Cards ──────────────────────────────────────────────

class _LowStockCards extends StatelessWidget {
  const _LowStockCards({required this.items, required this.loc});
  final List<Map<String, dynamic>> items;
  final AppLocalizations loc;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: items.map((item) {
        final name = item['productName'] ?? item['name'] ?? '';
        final qty = (item['onHand'] ?? item['quantity'] ?? 0).toDouble();
        final stockLevel = qty <= 0 ? 0.0 : (qty / 10).clamp(0.0, 1.0);

        final color = qty <= 0
            ? AppColors.error
            : qty <= 3
                ? AppColors.warning
                : AppColors.success;

        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: color.withValues(alpha: 0.3),
              width: 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Icon(
                  qty <= 0
                      ? Icons.inventory_2_rounded
                      : Icons.warning_amber_rounded,
                  color: color,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: AppColors.resolveTextPrimary(context),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(
                        value: stockLevel,
                        minHeight: 4,
                        backgroundColor: color.withValues(alpha: 0.1),
                        valueColor: AlwaysStoppedAnimation<Color>(color),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      qty <= 0
                          ? loc.dashboardOutOfStock
                          : loc.dashboardItemsRemaining(qty.toInt()),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: color,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}

// ── Activity Feed ────────────────────────────────────────────────

class _ActivityFeed extends StatelessWidget {
  const _ActivityFeed({required this.items, required this.loc});
  final List<Map<String, dynamic>> items;
  final AppLocalizations loc;

  @override
  Widget build(BuildContext context) {
    // Filter out internal queries or raw developer command entries
    final cleanItems = items.where((item) {
      final action = (item['action'] ?? '').toString().toLowerCase();
      final entityType = (item['entityType'] ?? '').toString().toLowerCase();
      if (action.endsWith('query') ||
          action.contains('query') ||
          action.startsWith('get') ||
          action.startsWith('list') ||
          entityType == 'command') {
        return false;
      }
      return true;
    }).toList();

    if (cleanItems.isEmpty) {
      return Card(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: Theme.of(context)
                .colorScheme
                .outlineVariant
                .withValues(alpha: 0.6),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
          child: Center(
            child: Text(
              loc.dashboardNoActivity,
              style: TextStyle(
                color: AppColors.resolveTextTertiary(context),
                fontSize: 13,
              ),
            ),
          ),
        ),
      );
    }

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: Theme.of(context)
              .colorScheme
              .outlineVariant
              .withValues(alpha: 0.6),
        ),
      ),
      child: Column(
        children: [
          for (var i = 0; i < cleanItems.length; i++) ...[
            _ActivityTile(item: cleanItems[i], loc: loc),
            if (i < cleanItems.length - 1)
              Divider(
                height: 1,
                indent: 56,
                color: Theme.of(context)
                    .colorScheme
                    .outlineVariant
                    .withValues(alpha: 0.4),
              ),
          ],
        ],
      ),
    );
  }
}

class _ActivityTile extends StatelessWidget {
  const _ActivityTile({required this.item, required this.loc});
  final Map<String, dynamic> item;
  final AppLocalizations loc;

  @override
  Widget build(BuildContext context) {
    final action = (item['action'] ?? '').toString().toLowerCase();
    final entityType = (item['entityType'] ?? '').toString().toLowerCase();
    final entityName = item['entityName'] as String?;
    final amount = item['amount'] as num?;
    final status = item['status'] as String?;
    final occurredAt = item['occurredAt'] as String?;
    final actorEmail = item['actorEmail'] as String?;

    final iconData = _iconForEntityType(entityType);
    final color = _colorForEntityType(entityType, action, status);
    final timeAgo =
        _relativeTime(occurredAt, Localizations.localeOf(context).languageCode);
    final description =
        _friendlyDescription(action, entityType, entityName, context);

    return ListTile(
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        alignment: Alignment.center,
        child: Icon(iconData, color: color, size: 20),
      ),
      title: Text(
        description,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: AppColors.resolveTextPrimary(context),
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: _buildSubtitle(context, amount, status, actorEmail),
      trailing: timeAgo != null
          ? Text(
              timeAgo,
              style: TextStyle(
                fontSize: 11,
                color: AppColors.resolveTextTertiary(context),
              ),
            )
          : null,
    );
  }

  Widget? _buildSubtitle(
      BuildContext context, num? amount, String? status, String? actorEmail) {
    final parts = <String>[];
    if (amount != null && amount > 0) {
      parts.add(formatMoney(amount.toDouble()));
    }
    if (status != null && status.isNotEmpty) {
      parts.add(status);
    }
    if (actorEmail != null && actorEmail.isNotEmpty) {
      final name = actorEmail.split('@').first;
      parts.add(name);
    }
    if (parts.isEmpty) return null;
    return Text(
      parts.join(' • '),
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: status == 'Paid'
            ? const Color(0xFF10B981)
            : status == 'Pending'
                ? AppColors.warning
                : status == 'Voided'
                    ? AppColors.error
                    : AppColors.resolveTextSecondary(context),
      ),
    );
  }

  IconData _iconForEntityType(String entityType) {
    switch (entityType.toLowerCase()) {
      case 'sale':
        return Icons.point_of_sale_rounded;
      case 'product':
        return Icons.inventory_2_rounded;
      case 'customer':
        return Icons.person_rounded;
      case 'expense':
        return Icons.account_balance_wallet_rounded;
      case 'purchase':
        return Icons.local_shipping_rounded;
      case 'stockmovement':
        return Icons.swap_vert_rounded;
      case 'user':
        return Icons.badge_outlined;
      default:
        return Icons.receipt_long_rounded;
    }
  }

  Color _colorForEntityType(String entityType, String action, String? status) {
    if (status == 'Voided' ||
        action.contains('delete') ||
        action.contains('remove')) {
      return AppColors.error;
    }
    switch (entityType.toLowerCase()) {
      case 'sale':
        return const Color(0xFF10B981); // Emerald
      case 'expense':
        return const Color(0xFFF43F5E); // Rose/Red
      case 'purchase':
        return const Color(0xFF8B5CF6); // Purple
      case 'product':
        return const Color(0xFF0EA5E9); // Ocean Blue
      case 'customer':
        return const Color(0xFF3B82F6); // Blue
      case 'stockmovement':
        return const Color(0xFFF59E0B); // Amber
      default:
        return AppColors.primary;
    }
  }

  String _friendlyDescription(String action, String entityType,
      String? entityName, BuildContext context) {
    final isSw = Localizations.localeOf(context)
        .languageCode
        .toLowerCase()
        .startsWith('sw');
    switch (entityType.toLowerCase()) {
      case 'sale':
        return entityName != null && entityName.isNotEmpty
            ? (isSw ? 'Mauzo: $entityName' : 'Sale: $entityName')
            : (isSw ? 'Mauzo Mapya' : 'New Sale');
      case 'expense':
        return entityName != null && entityName.isNotEmpty
            ? (isSw ? 'Gharama: $entityName' : 'Expense: $entityName')
            : (isSw ? 'Gharama Iliyorekodiwa' : 'Recorded Expense');
      case 'purchase':
        return entityName != null && entityName.isNotEmpty
            ? (isSw ? 'Ununuzi: $entityName' : 'Purchase: $entityName')
            : (isSw ? 'Agizo la Ununuzi' : 'Purchase Order');
      case 'product':
        final name = entityName ?? (isSw ? 'Bidhaa' : 'Product');
        if (action.contains('create') || action.contains('add')) {
          return isSw ? 'Bidhaa Mpya: $name' : 'New Product: $name';
        }
        if (action.contains('delete') || action.contains('remove')) {
          return isSw ? 'Bidhaa Imefutwa: $name' : 'Deleted Product: $name';
        }
        return isSw ? 'Bidhaa Imesasishwa: $name' : 'Updated Product: $name';
      case 'customer':
        final name = entityName ?? (isSw ? 'Mteja' : 'Customer');
        if (action.contains('create') || action.contains('add')) {
          return isSw ? 'Mteja Mpya: $name' : 'New Customer: $name';
        }
        return isSw ? 'Mteja Amesasishwa: $name' : 'Updated Customer: $name';
      case 'stockmovement':
        return isSw ? 'Marekebisho ya Stoo' : 'Stock Adjustment';
      case 'user':
        return entityName != null && entityName.isNotEmpty
            ? (isSw ? 'Mtumiaji: $entityName' : 'User: $entityName')
            : (isSw ? 'Mtumiaji Mpya' : 'New User');
      default:
        return entityName ?? (isSw ? 'Shughuli ya Mfumo' : 'System Activity');
    }
  }

  String? _relativeTime(String? isoDate, String locale) {
    if (isoDate == null) return null;
    try {
      final date = DateTime.parse(isoDate).toLocal();
      final diff = DateTime.now().difference(date);
      final isSw = locale.toLowerCase().startsWith('sw');

      if (diff.inSeconds < 45) {
        return isSw ? 'Sasa hivi' : 'Just now';
      }
      if (diff.inMinutes < 60) {
        final m = diff.inMinutes;
        return isSw
            ? (m == 1 ? 'Dakika 1 iliyopita' : 'Dakika $m zilizopita')
            : (m == 1 ? '1 min ago' : '$m mins ago');
      }
      if (diff.inHours < 24) {
        final h = diff.inHours;
        return isSw
            ? (h == 1 ? 'Saa 1 lililopita' : 'Masaa $h yaliyopita')
            : (h == 1 ? '1 hour ago' : '$h hours ago');
      }
      if (diff.inDays == 1) {
        return isSw ? 'Jana' : 'Yesterday';
      }
      if (diff.inDays < 7) {
        final d = diff.inDays;
        return isSw ? 'Siku $d zilizopita' : '$d days ago';
      }
      return DateFormat('d MMM').format(date);
    } catch (_) {
      return null;
    }
  }
}

// ── Empty Dashboard ──────────────────────────────────────────────

class _EmptyDashboard extends StatelessWidget {
  const _EmptyDashboard({required this.loc});
  final AppLocalizations loc;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color: AppColors.primaryContainer,
              borderRadius: BorderRadius.circular(20),
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.dashboard_customize_rounded,
              size: 36,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            loc.dashboardEmptyTitle,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: AppColors.resolveTextPrimary(context),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            loc.dashboardEmptyMessage,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              color: AppColors.resolveTextSecondary(context),
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Error View ──────────────────────────────────────────────────

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final loc = context.loc;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: AppColors.errorContainer,
                borderRadius: BorderRadius.circular(16),
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.error_outline,
                size: 32,
                color: AppColors.error,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: AppColors.resolveTextSecondary(context),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh, size: 18),
              label: Text(loc.dashboardTryAgain),
            ),
          ],
        ),
      ),
    );
  }
}
