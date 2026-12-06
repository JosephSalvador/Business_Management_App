import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../app/router.dart';
import '../../../../shared/design_system/app_colors.dart';
import '../../../../shared/format/money.dart';
import '../../../capabilities/domain/capabilities.dart';
import '../../../invoices/domain/invoice.dart';
import '../../../invoices/presentation/widgets/invoice_branding_sheet.dart';
import '../../../settings/data/organization_repository.dart';
import 'cashflow_comparison_chart.dart';
import 'revenue_line_chart.dart' show SalesTrendPoint;

enum DashboardWorkspaceMode {
  invoiceOnly,
  posOnly,
  unified,
}

DashboardWorkspaceMode resolveDashboardWorkspaceMode(
  Set<WorkspaceModule> enabled,
) {
  final hasPos = enabled.contains(WorkspaceModule.pos);
  final hasInvoicing = enabled.contains(WorkspaceModule.invoicing);
  if (hasInvoicing && !hasPos) return DashboardWorkspaceMode.invoiceOnly;
  if (hasInvoicing && hasPos) return DashboardWorkspaceMode.unified;
  return DashboardWorkspaceMode.posOnly;
}

class InvoiceDashboardMetrics {
  const InvoiceDashboardMetrics({
    required this.collectedBase,
    required this.unpaidBase,
    required this.overdueBase,
    required this.billedBase,
    required this.openCount,
    required this.overdueCount,
    required this.billedCount,
    required this.proformaCount,
    required this.followUpInvoices,
    required this.recentInvoices,
    required this.dailyBuckets,
  });

  final double collectedBase;
  final double unpaidBase;
  final double overdueBase;
  final double billedBase;
  final int openCount;
  final int overdueCount;
  final int billedCount;
  final int proformaCount;
  final List<CustomerInvoiceSummary> followUpInvoices;
  final List<CustomerInvoiceSummary> recentInvoices;

  /// Keyed by `YYYY-MM-DD` -> `(billedBase, collectedBase)`.
  final Map<String, (double billed, double collected)> dailyBuckets;

  List<CashflowBarPoint> buildBilledVsCollectedPoints({
    required int selectedPeriod,
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final today = DateTime(current.year, current.month, current.day);
    final days = selectedPeriod == 0 ? 1 : 7;

    if (selectedPeriod >= 2) {
      // Group last 4 weeks into 4 compact bars (W1..W4) so 30d stays readable.
      final totalDays = selectedPeriod == 2 ? 28 : _daysInMonthSoFar(today);
      final bucketSize = (totalDays / 4).ceil().clamp(1, 31);
      final points = <CashflowBarPoint>[];
      var cursor = today.subtract(Duration(days: totalDays - 1));
      while (!cursor.isAfter(today)) {
        final end = cursor.add(Duration(days: bucketSize - 1));
        final cappedEnd = end.isAfter(today) ? today : end;
        var billedSum = 0.0;
        var paidSum = 0.0;
        var d = cursor;
        while (!d.isAfter(cappedEnd)) {
          final key = _dateKey(d);
          final entry = dailyBuckets[key];
          if (entry != null) {
            billedSum += entry.$1;
            paidSum += entry.$2;
          }
          d = d.add(const Duration(days: 1));
        }
        points.add(
          CashflowBarPoint(
            label: DateFormat('d/M').format(cursor),
            primaryAmount: billedSum,
            secondaryAmount: paidSum,
          ),
        );
        cursor = cappedEnd.add(const Duration(days: 1));
      }
      return points;
    }

    return List.generate(days, (i) {
      final day = today.subtract(Duration(days: days - 1 - i));
      final key = _dateKey(day);
      final entry = dailyBuckets[key];
      return CashflowBarPoint(
        label: key,
        primaryAmount: entry?.$1 ?? 0,
        secondaryAmount: entry?.$2 ?? 0,
      );
    });
  }

  List<CashflowBarPoint> buildPosVsInvoicePoints({
    required List<SalesTrendPoint> posTrend,
    required int selectedPeriod,
    DateTime? now,
  }) {
    final posByDate = <String, double>{
      for (final p in posTrend) p.label: p.revenue,
    };
    final current = now ?? DateTime.now();
    final today = DateTime(current.year, current.month, current.day);
    final days = selectedPeriod == 0 ? 1 : 7;

    if (selectedPeriod >= 2) {
      final totalDays = selectedPeriod == 2 ? 28 : _daysInMonthSoFar(today);
      final bucketSize = (totalDays / 4).ceil().clamp(1, 31);
      final points = <CashflowBarPoint>[];
      var cursor = today.subtract(Duration(days: totalDays - 1));
      while (!cursor.isAfter(today)) {
        final end = cursor.add(Duration(days: bucketSize - 1));
        final cappedEnd = end.isAfter(today) ? today : end;
        var posSum = 0.0;
        var invPaidSum = 0.0;
        var d = cursor;
        while (!d.isAfter(cappedEnd)) {
          final key = _dateKey(d);
          posSum += posByDate[key] ?? 0;
          invPaidSum += dailyBuckets[key]?.$2 ?? 0;
          d = d.add(const Duration(days: 1));
        }
        points.add(
          CashflowBarPoint(
            label: DateFormat('d/M').format(cursor),
            primaryAmount: posSum,
            secondaryAmount: invPaidSum,
          ),
        );
        cursor = cappedEnd.add(const Duration(days: 1));
      }
      return points;
    }

    return List.generate(days, (i) {
      final day = today.subtract(Duration(days: days - 1 - i));
      final key = _dateKey(day);
      return CashflowBarPoint(
        label: key,
        primaryAmount: posByDate[key] ?? 0,
        secondaryAmount: dailyBuckets[key]?.$2 ?? 0,
      );
    });
  }

  static int _daysInMonthSoFar(DateTime today) => today.day.clamp(1, 31);
}

InvoiceDashboardMetrics computeInvoiceDashboardMetrics({
  required List<CustomerInvoiceSummary> invoices,
  required int selectedPeriod,
  DateTime? now,
}) {
  final current = now ?? DateTime.now();
  final today = DateTime(current.year, current.month, current.day);
  final DateTime windowStart = switch (selectedPeriod) {
    0 => today,
    1 => today.subtract(const Duration(days: 6)),
    2 => today.subtract(const Duration(days: 29)),
    _ => DateTime(today.year, today.month, 1),
  };

  var collected = 0.0;
  var billed = 0.0;
  var billedCount = 0;
  var proformaCount = 0;
  var unpaid = 0.0;
  var openCount = 0;
  var overdue = 0.0;
  var overdueCount = 0;

  final followUp = <CustomerInvoiceSummary>[];
  final buckets = <String, (double, double)>{};

  for (final inv in invoices) {
    if (inv.status == InvoiceStatus.voided) continue;

    final localIssue = inv.issueDate.toLocal();
    final issueDay =
        DateTime(localIssue.year, localIssue.month, localIssue.day);
    final inWindow = !issueDay.isBefore(windowStart);

    if (inv.isProforma) {
      if (inWindow) proformaCount++;
    } else {
      if (inWindow) {
        billed += inv.baseTotalAmount;
        billedCount++;
        collected += inv.baseAmountPaid;
      }

      if (inv.status.isOpen && inv.balanceDue > 0) {
        unpaid += inv.baseBalanceDue;
        openCount++;
        followUp.add(inv);

        final due = inv.dueDate?.toLocal();
        final isPastDue = due != null &&
            DateTime(due.year, due.month, due.day).isBefore(today);
        if (isPastDue) {
          overdue += inv.baseBalanceDue;
          overdueCount++;
        }
      }

      final key = _dateKey(issueDay);
      final prev = buckets[key] ?? (0.0, 0.0);
      buckets[key] = (
        prev.$1 + inv.baseTotalAmount,
        prev.$2 + inv.baseAmountPaid,
      );
    }
  }

  followUp.sort((a, b) {
    final aDue = a.dueDate?.toLocal();
    final bDue = b.dueDate?.toLocal();
    final aOver = aDue != null &&
        DateTime(aDue.year, aDue.month, aDue.day).isBefore(today);
    final bOver = bDue != null &&
        DateTime(bDue.year, bDue.month, bDue.day).isBefore(today);
    if (aOver != bOver) return aOver ? -1 : 1;
    final aSort = aDue ?? a.issueDate;
    final bSort = bDue ?? b.issueDate;
    return aSort.compareTo(bSort);
  });

  final recent = invoices
      .where((i) => i.status != InvoiceStatus.voided)
      .toList(growable: false)
    ..sort((a, b) => b.issueDate.compareTo(a.issueDate));

  return InvoiceDashboardMetrics(
    collectedBase: collected,
    unpaidBase: unpaid,
    overdueBase: overdue,
    billedBase: billed,
    openCount: openCount,
    overdueCount: overdueCount,
    billedCount: billedCount,
    proformaCount: proformaCount,
    followUpInvoices: followUp.take(4).toList(growable: false),
    recentInvoices: recent.take(5).toList(growable: false),
    dailyBuckets: buckets,
  );
}

String _dateKey(DateTime day) {
  final m = day.month.toString().padLeft(2, '0');
  final d = day.day.toString().padLeft(2, '0');
  return '${day.year}-$m-$d';
}

class InvoiceSetupBanner extends StatelessWidget {
  const InvoiceSetupBanner({
    required this.organization,
    required this.isSwahili,
    super.key,
  });

  final Organization organization;
  final bool isSwahili;

  static bool needsSetup(Organization? org) {
    if (org == null) return false;
    final hasLogo = org.logoBase64 != null && org.logoBase64!.trim().isNotEmpty;
    final hasPay = org.paymentAccounts.isNotEmpty ||
        (org.bankName?.trim().isNotEmpty ?? false) ||
        (org.mobileMoneyDetails?.trim().isNotEmpty ?? false);
    return !hasLogo || !hasPay;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2D220B) : const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? const Color(0xFFB45309) : const Color(0xFFFDE68A),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: const Color(0xFFF59E0B).withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.verified_outlined,
              size: 18,
              color: Color(0xFFD97706),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isSwahili
                      ? 'Fanya ankara zako zionekane za kitaalamu'
                      : 'Make your invoices look trustworthy',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: isDark
                        ? const Color(0xFFFDE68A)
                        : const Color(0xFF92400E),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isSwahili
                      ? 'Weka Nembo & Lipa Namba/Benki mara moja zitokee kwenye kila PDF.'
                      : 'Add your Business Logo & Bank / Lipa Namba details once.',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: isDark
                        ? const Color(0xFFFCD34D)
                        : const Color(0xFFB45309),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: () => showInvoiceBrandingSheet(context),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF0D9488),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              minimumSize: const Size(0, 36),
            ),
            child: Text(
              isSwahili ? 'Weka Sasa' : 'Logo & Bank',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class InvoiceFollowUpCard extends StatelessWidget {
  const InvoiceFollowUpCard({
    required this.invoices,
    required this.invoicePrefix,
    required this.baseCurrency,
    required this.isSwahili,
    super.key,
  });

  final List<CustomerInvoiceSummary> invoices;
  final String? invoicePrefix;
  final String baseCurrency;
  final bool isSwahili;

  @override
  Widget build(BuildContext context) {
    final textPrimary = AppColors.resolveTextPrimary(context);
    final textSecondary = AppColors.resolveTextSecondary(context);

    if (invoices.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.check_circle_outline_rounded,
                  color: AppColors.success,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isSwahili
                          ? 'Hakuna deni linalohitaji ufuatiliaji'
                          : 'All caught up on collections',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: textPrimary,
                      ),
                    ),
                    Text(
                      isSwahili
                          ? 'Hakuna ankara iliyochelewa au inayodaiwa sasa.'
                          : 'No unpaid or overdue invoices need chasing right now.',
                      style: TextStyle(fontSize: 12, color: textSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    return Card(
      child: Column(
        children: [
          for (var i = 0; i < invoices.length; i++) ...[
            _FollowUpTile(
              invoice: invoices[i],
              invoicePrefix: invoicePrefix,
              today: today,
              isSwahili: isSwahili,
            ),
            if (i < invoices.length - 1) const Divider(height: 1, indent: 56),
          ],
        ],
      ),
    );
  }
}

class _FollowUpTile extends StatelessWidget {
  const _FollowUpTile({
    required this.invoice,
    required this.invoicePrefix,
    required this.today,
    required this.isSwahili,
  });

  final CustomerInvoiceSummary invoice;
  final String? invoicePrefix;
  final DateTime today;
  final bool isSwahili;

  @override
  Widget build(BuildContext context) {
    final due = invoice.dueDate?.toLocal();
    final dueDay = due != null ? DateTime(due.year, due.month, due.day) : null;
    final diffDays = dueDay != null ? today.difference(dueDay).inDays : null;
    final isOverdue = diffDays != null && diffDays > 0;

    final String statusText;
    final Color statusColor;
    if (isOverdue) {
      statusText =
          isSwahili ? 'Imechelewa siku $diffDays' : 'Overdue by $diffDays d';
      statusColor = AppColors.error;
    } else if (invoice.status == InvoiceStatus.partiallyPaid) {
      statusText = isSwahili ? 'Amelipa nusu' : 'Partial';
      statusColor = AppColors.warning;
    } else if (diffDays != null && diffDays == 0) {
      statusText = isSwahili ? 'Mwisho leo' : 'Due today';
      statusColor = AppColors.warning;
    } else {
      statusText = isSwahili ? 'Haijalipwa' : 'Unpaid';
      statusColor = AppColors.warning;
    }

    return ListTile(
      onTap: () => context.push(Routes.invoiceDetail(invoice.id)),
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: statusColor.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        alignment: Alignment.center,
        child: Icon(
          isOverdue ? Icons.warning_amber_rounded : Icons.schedule_rounded,
          color: statusColor,
          size: 19,
        ),
      ),
      title: Text(
        invoice.customerLabel,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          color: AppColors.resolveTextPrimary(context),
        ),
      ),
      subtitle: Text(
        '${invoice.displayNumber(invoicePrefix)} • $statusText',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: statusColor,
        ),
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            formatMoney(invoice.balanceDue, symbol: invoice.currency),
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: AppColors.resolveTextPrimary(context),
            ),
          ),
          Text(
            isSwahili ? 'Ingiza malipo →' : 'Record pay →',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: Color(0xFF0D9488),
            ),
          ),
        ],
      ),
    );
  }
}

class RecentInvoicesCard extends StatelessWidget {
  const RecentInvoicesCard({
    required this.invoices,
    required this.invoicePrefix,
    required this.isSwahili,
    super.key,
  });

  final List<CustomerInvoiceSummary> invoices;
  final String? invoicePrefix;
  final bool isSwahili;

  @override
  Widget build(BuildContext context) {
    if (invoices.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            children: [
              Icon(
                Icons.receipt_long_outlined,
                size: 38,
                color: AppColors.resolveTextTertiary(context),
              ),
              const SizedBox(height: 10),
              Text(
                isSwahili
                    ? 'Hujatengeneza ankara bado'
                    : 'No invoices created yet',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.resolveTextPrimary(context),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                isSwahili
                    ? 'Tengeneza ankara yako ya kwanza au proforma chini.'
                    : 'Create your first invoice or proforma quote in seconds.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.resolveTextSecondary(context),
                ),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: () => context.push(Routes.invoiceNew),
                icon: const Icon(Icons.add, size: 18),
                label: Text(
                  isSwahili ? 'Tengeneza Ankara Mpya' : 'Create First Invoice',
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Card(
      child: Column(
        children: [
          for (var i = 0; i < invoices.length; i++) ...[
            _RecentInvoiceTile(
              invoice: invoices[i],
              invoicePrefix: invoicePrefix,
              isSwahili: isSwahili,
            ),
            if (i < invoices.length - 1) const Divider(height: 1, indent: 56),
          ],
        ],
      ),
    );
  }
}

class _RecentInvoiceTile extends StatelessWidget {
  const _RecentInvoiceTile({
    required this.invoice,
    required this.invoicePrefix,
    required this.isSwahili,
  });

  final CustomerInvoiceSummary invoice;
  final String? invoicePrefix;
  final bool isSwahili;

  @override
  Widget build(BuildContext context) {
    final (String pillLabel, Color pillColor) = switch (invoice) {
      _ when invoice.isProforma => (
          'Proforma',
          const Color(0xFF2563EB),
        ),
      _ when invoice.status == InvoiceStatus.paid => (
          isSwahili ? 'Imelipwa' : 'Paid',
          AppColors.success,
        ),
      _ when invoice.isOverdue => (
          isSwahili ? 'Imechelewa' : 'Overdue',
          AppColors.error,
        ),
      _ when invoice.status == InvoiceStatus.partiallyPaid => (
          isSwahili ? 'Nusu' : 'Partial',
          AppColors.warning,
        ),
      _ => (
          isSwahili ? 'Haijalipwa' : 'Unpaid',
          AppColors.warning,
        ),
    };

    return ListTile(
      onTap: () => context.push(Routes.invoiceDetail(invoice.id)),
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: pillColor.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        alignment: Alignment.center,
        child: Icon(
          invoice.isProforma
              ? Icons.description_outlined
              : Icons.receipt_long_outlined,
          color: pillColor,
          size: 18,
        ),
      ),
      title: Text(
        '${invoice.displayNumber(invoicePrefix)} • ${invoice.customerLabel}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          color: AppColors.resolveTextPrimary(context),
        ),
      ),
      subtitle: Text(
        DateFormat('dd MMM yyyy').format(invoice.issueDate.toLocal()),
        style: TextStyle(
          fontSize: 12,
          color: AppColors.resolveTextTertiary(context),
        ),
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            formatMoney(invoice.totalAmount, symbol: invoice.currency),
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: AppColors.resolveTextPrimary(context),
            ),
          ),
          const SizedBox(height: 2),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: pillColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              pillLabel,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                color: pillColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
