import 'dart:math' as math;

import 'package:intl/intl.dart';

/// Metadata and display formatting rules for an ISO-4217 currency.
class CurrencyInfo {
  const CurrencyInfo({
    required this.code,
    required this.symbol,
    required this.nameEn,
    required this.nameSw,
    this.decimalDigits = 2,
    this.showDecimalsWhenWhole = true,
  });

  final String code;
  final String symbol;
  final String nameEn;
  final String nameSw;
  final int decimalDigits;
  final bool showDecimalsWhenWhole;
}

/// Centralized ISO-4217 currency registry for East African and global trade.
class CurrencyRegistry {
  CurrencyRegistry._();

  static const List<CurrencyInfo> presets = [
    CurrencyInfo(
      code: 'TZS',
      symbol: 'TSh',
      nameEn: 'Tanzanian Shilling',
      nameSw: 'Shilingi ya Tanzania',
      decimalDigits: 2,
      showDecimalsWhenWhole: false,
    ),
    CurrencyInfo(
      code: 'USD',
      symbol: r'$',
      nameEn: 'US Dollar',
      nameSw: 'Dola ya Marekani',
      decimalDigits: 2,
      showDecimalsWhenWhole: true,
    ),
    CurrencyInfo(
      code: 'KES',
      symbol: 'KES',
      nameEn: 'Kenyan Shilling',
      nameSw: 'Shilingi ya Kenya',
      decimalDigits: 2,
      showDecimalsWhenWhole: true,
    ),
    CurrencyInfo(
      code: 'UGX',
      symbol: 'UGX',
      nameEn: 'Ugandan Shilling',
      nameSw: 'Shilingi ya Uganda',
      decimalDigits: 2,
      showDecimalsWhenWhole: false,
    ),
    CurrencyInfo(
      code: 'RWF',
      symbol: 'RWF',
      nameEn: 'Rwandan Franc',
      nameSw: 'Faranga ya Rwanda',
      decimalDigits: 0,
      showDecimalsWhenWhole: false,
    ),
    CurrencyInfo(
      code: 'BIF',
      symbol: 'BIF',
      nameEn: 'Burundian Franc',
      nameSw: 'Faranga ya Burundi',
      decimalDigits: 0,
      showDecimalsWhenWhole: false,
    ),
    CurrencyInfo(
      code: 'EUR',
      symbol: '€',
      nameEn: 'Euro',
      nameSw: 'Yuro',
      decimalDigits: 2,
      showDecimalsWhenWhole: true,
    ),
    CurrencyInfo(
      code: 'GBP',
      symbol: '£',
      nameEn: 'British Pound',
      nameSw: 'Pauni ya Uingereza',
      decimalDigits: 2,
      showDecimalsWhenWhole: true,
    ),
    CurrencyInfo(
      code: 'ZAR',
      symbol: 'R',
      nameEn: 'South African Rand',
      nameSw: 'Randi ya Afrika Kusini',
      decimalDigits: 2,
      showDecimalsWhenWhole: true,
    ),
    CurrencyInfo(
      code: 'AED',
      symbol: 'AED',
      nameEn: 'UAE Dirham',
      nameSw: 'Dirham ya UAE',
      decimalDigits: 2,
      showDecimalsWhenWhole: true,
    ),
    CurrencyInfo(
      code: 'CNY',
      symbol: '¥',
      nameEn: 'Chinese Yuan',
      nameSw: 'Yuan ya China',
      decimalDigits: 2,
      showDecimalsWhenWhole: true,
    ),
  ];

  static final Map<String, CurrencyInfo> byCode = {
    for (final info in presets) info.code: info,
  };

  static final NumberFormat _zeroDecimals = NumberFormat('#,##0');
  static final NumberFormat _twoDecimals = NumberFormat('#,##0.00');
  static final NumberFormat _optionalTwoDecimals = NumberFormat('#,##0.##');

  static String normalizeCode(String? code, {String fallback = 'TZS'}) {
    final cleaned = code?.trim().toUpperCase() ?? '';
    return cleaned.isEmpty ? fallback : cleaned;
  }

  static bool isKnownCode(String code) =>
      byCode.containsKey(normalizeCode(code, fallback: ''));

  static CurrencyInfo find(String code) {
    final normalized = normalizeCode(code);
    return byCode[normalized] ??
        CurrencyInfo(
          code: normalized,
          symbol: normalized,
          nameEn: normalized,
          nameSw: normalized,
          decimalDigits: 2,
          showDecimalsWhenWhole: true,
        );
  }

  static double round(double value, String currencyCode) {
    final info = find(currencyCode);
    if (info.decimalDigits <= 0) {
      return value.roundToDouble();
    }
    final factor = math.pow(10, info.decimalDigits).toDouble();
    return (value * factor).round() / factor;
  }

  static NumberFormat numberFormatFor(
    String currencyCode, {
    bool? alwaysDecimals,
  }) {
    final info = find(currencyCode);
    if (alwaysDecimals == true) {
      return info.decimalDigits == 0 ? _zeroDecimals : _twoDecimals;
    }
    if (info.decimalDigits == 0) {
      return _zeroDecimals;
    }
    return info.showDecimalsWhenWhole ? _twoDecimals : _optionalTwoDecimals;
  }

  static String formatNumber(
    double amount,
    String currencyCode, {
    bool? alwaysDecimals,
  }) {
    final info = find(currencyCode);
    final rounded = round(amount, info.code);
    if (info.decimalDigits == 0) {
      return _zeroDecimals.format(rounded.round());
    }
    final forceDecimals = alwaysDecimals ?? info.showDecimalsWhenWhole;
    if (forceDecimals) {
      return _twoDecimals.format(rounded);
    }
    final isWhole = (rounded * 100).round() % 100 == 0;
    return isWhole
        ? _zeroDecimals.format(rounded.round())
        : _twoDecimals.format(rounded);
  }

  static String formatAmount(
    double amount, {
    required String currencyCode,
    bool? alwaysDecimals,
  }) {
    final normalized = normalizeCode(currencyCode);
    final formatted = formatNumber(
      amount,
      normalized,
      alwaysDecimals: alwaysDecimals,
    );
    return '$normalized $formatted';
  }

  /// Formats a numeric value cleanly for editable text fields (e.g. `100.00`
  /// for USD, `25000` for TZS when whole).
  static String formatInputValue(double amount, String currencyCode) {
    final info = find(currencyCode);
    final rounded = round(amount, info.code);
    if (info.decimalDigits == 0) {
      return rounded.round().toString();
    }
    if (info.showDecimalsWhenWhole) {
      return rounded.toStringAsFixed(info.decimalDigits);
    }
    final isWhole = (rounded * 100).round() % 100 == 0;
    return isWhole
        ? rounded.round().toString()
        : rounded.toStringAsFixed(info.decimalDigits);
  }
}
