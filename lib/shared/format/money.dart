import 'package:intl/intl.dart';

import 'currency_registry.dart';

export 'currency_registry.dart';

final NumberFormat _grouped = NumberFormat.decimalPattern();
final NumberFormat _twoDecimals = NumberFormat('#,##0.00');

/// Rounds [value] according to [currencyCode]'s ISO-4217 decimal precision.
double roundToCurrency(double value, String currencyCode) =>
    CurrencyRegistry.round(value, currencyCode);

/// Formats an amount using explicit ISO currency rules from [CurrencyRegistry].
String formatCurrencyAmount(
  double amount, {
  required String currencyCode,
  bool? alwaysDecimals,
}) =>
    CurrencyRegistry.formatAmount(
      amount,
      currencyCode: currencyCode,
      alwaysDecimals: alwaysDecimals,
    );

/// Formats an amount for display, e.g. 2500 → "TSh 2,500" and 2500.5 →
/// "TSh 2,500.50". [symbol] defaults to the Tanzanian shilling sign.
///
/// When [symbol] matches a known ISO-4217 currency code (e.g. `USD`, `KES`,
/// `EUR`, `TZS`, `UGX`, `RWF`), [CurrencyRegistry] decimal rules are applied
/// automatically unless [alwaysDecimals] explicitly forces two decimals.
String formatMoney(
  double amount, {
  String symbol = 'TSh',
  bool alwaysDecimals = false,
}) {
  final trimmed = symbol.trim();
  if (trimmed.isNotEmpty && CurrencyRegistry.isKnownCode(trimmed)) {
    final code = CurrencyRegistry.normalizeCode(trimmed);
    final formatted = CurrencyRegistry.formatNumber(
      amount,
      code,
      alwaysDecimals: alwaysDecimals ? true : null,
    );
    return '$code $formatted';
  }

  final formatted = alwaysDecimals
      ? _twoDecimals.format(amount)
      : (amount * 100).truncate() % 100 == 0
          ? _grouped.format(amount.round())
          : _twoDecimals.format(amount);
  return trimmed.isEmpty ? formatted : '$trimmed $formatted';
}

/// Formats a bare amount with no currency symbol: "2,500" or "2,500.50".
/// Used inside compact rows and chips where the currency prefix is already shown.
String formatPriceValue(
  double value, {
  bool alwaysDecimals = false,
  String? currencyCode,
}) {
  if (currencyCode != null && currencyCode.trim().isNotEmpty) {
    return CurrencyRegistry.formatNumber(
      value,
      currencyCode,
      alwaysDecimals: alwaysDecimals ? true : null,
    );
  }
  return alwaysDecimals
      ? _twoDecimals.format(value)
      : (value * 100).truncate() % 100 == 0
          ? _grouped.format(value.round())
          : _twoDecimals.format(value);
}
