import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../shared/design_system/app_colors.dart';
import '../../../../shared/format/money.dart';

/// A paired time-bucket data point used to compare two cashflow streams
/// (e.g. Billed vs Collected for Invoice-Only, or POS Counter vs Invoice Paid
/// when both modules are enabled).
class CashflowBarPoint {
  const CashflowBarPoint({
    required this.label,
    required this.primaryAmount,
    required this.secondaryAmount,
  });

  /// ISO date (`YYYY-MM-DD`) or short bucket label.
  final String label;
  final double primaryAmount;
  final double secondaryAmount;
}

class CashflowComparisonChart extends StatelessWidget {
  const CashflowComparisonChart({
    required this.points,
    required this.primaryLabel,
    required this.secondaryLabel,
    required this.currency,
    required this.emptyText,
    this.primaryColor = const Color(0xFF99F6E4),
    this.secondaryColor = const Color(0xFF0D9488),
    super.key,
  });

  final List<CashflowBarPoint> points;
  final String primaryLabel;
  final String secondaryLabel;
  final String currency;
  final String emptyText;
  final Color primaryColor;
  final Color secondaryColor;

  bool get _hasData =>
      points.any((p) => p.primaryAmount > 0 || p.secondaryAmount > 0);

  @override
  Widget build(BuildContext context) {
    final textSecondary = AppColors.resolveTextSecondary(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 16,
          runSpacing: 6,
          children: [
            _LegendItem(color: primaryColor, label: primaryLabel),
            _LegendItem(color: secondaryColor, label: secondaryLabel),
          ],
        ),
        const SizedBox(height: 12),
        if (!_hasData)
          SizedBox(
            height: 150,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.bar_chart_rounded,
                    size: 40,
                    color: textSecondary.withValues(alpha: 0.45),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    emptyText,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color: textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          _buildChart(context),
      ],
    );
  }

  Widget _buildChart(BuildContext context) {
    final maxY = points.fold<double>(
      0,
      (acc, p) => math.max(acc, math.max(p.primaryAmount, p.secondaryAmount)),
    );
    final yInterval = _niceInterval(maxY);
    final labelColor = AppColors.resolveTextTertiary(context);
    final gridColor = AppColors.resolveBorder(context).withValues(alpha: 0.55);

    return SizedBox(
      height: 190,
      child: BarChart(
        BarChartData(
          maxY: maxY > 0 ? maxY * 1.25 : 100,
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: yInterval,
            getDrawingHorizontalLine: (_) => FlLine(
              color: gridColor,
              strokeWidth: 1,
            ),
          ),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            topTitles:
                const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles:
                const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 44,
                interval: yInterval,
                getTitlesWidget: (value, _) {
                  if (value == 0) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Text(
                      _compact(value),
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                        color: labelColor,
                      ),
                    ),
                  );
                },
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 26,
                getTitlesWidget: (value, _) {
                  final idx = value.toInt();
                  if (idx < 0 || idx >= points.length) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      _formatLabel(points[idx].label),
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: labelColor,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => const Color(0xFF0F172A),
              tooltipBorderRadius: BorderRadius.circular(8),
              getTooltipItem: (group, groupIndex, rod, rodIndex) {
                final pt = points[groupIndex];
                final series = rodIndex == 0 ? primaryLabel : secondaryLabel;
                return BarTooltipItem(
                  '${_formatFullLabel(pt.label)}\n$series: ${formatMoney(rod.toY, symbol: currency)}',
                  const TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                );
              },
            ),
          ),
          barGroups: List.generate(points.length, (i) {
            final pt = points[i];
            final barWidth = points.length <= 7 ? 10.0 : 7.0;
            return BarChartGroupData(
              x: i,
              barsSpace: 3,
              barRods: [
                BarChartRodData(
                  toY: pt.primaryAmount,
                  width: barWidth,
                  color: primaryColor,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(4),
                  ),
                ),
                BarChartRodData(
                  toY: pt.secondaryAmount,
                  width: barWidth,
                  color: secondaryColor,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(4),
                  ),
                ),
              ],
            );
          }),
        ),
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  static String _formatLabel(String raw) {
    try {
      final dt = DateTime.parse(raw);
      return DateFormat('E').format(dt);
    } catch (_) {
      return raw;
    }
  }

  static String _formatFullLabel(String raw) {
    try {
      final dt = DateTime.parse(raw);
      return DateFormat('dd MMM').format(dt);
    } catch (_) {
      return raw;
    }
  }

  static double _niceInterval(double maxY) {
    if (maxY <= 0) return 1000;
    final raw = maxY / 4;
    if (raw >= 1000000) return (raw / 1000000).ceil() * 1000000.0;
    if (raw >= 100000) return (raw / 100000).ceil() * 100000.0;
    if (raw >= 10000) return (raw / 10000).ceil() * 10000.0;
    if (raw >= 1000) return (raw / 1000).ceil() * 1000.0;
    return math.max(100, raw.ceilToDouble());
  }

  static String _compact(double value) {
    if (value >= 1000000) {
      final m = value / 1000000;
      return '${m == m.roundToDouble() ? m.toInt() : m.toStringAsFixed(1)}M';
    }
    if (value >= 1000) {
      final k = value / 1000;
      return '${k == k.roundToDouble() ? k.toInt() : k.toStringAsFixed(1)}K';
    }
    return value.toInt().toString();
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: AppColors.resolveTextSecondary(context),
          ),
        ),
      ],
    );
  }
}
