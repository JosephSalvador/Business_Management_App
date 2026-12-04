import '../../../core/network/api_client.dart';
import '../../../core/network/api_routes.dart';
import '../../../core/storage/offline_cache_dao.dart';
import '../../../shared/format/currency_registry.dart';

class ExchangeRateResolution {
  const ExchangeRateResolution({
    required this.rate,
    required this.source,
    this.updatedAtUtc,
  });

  final double rate;

  /// One of: `identity`, `remembered`, `live`, `cache`, `fallback`.
  final String source;
  final DateTime? updatedAtUtc;
}

/// Offline-first FX rate resolver following East African convention:
/// `1 [fromCurrency] = X [toCurrency]`, e.g. `1 USD = 2,650 TZS`.
class ExchangeRateService {
  ExchangeRateService({
    required ApiClient apiClient,
    OfflineCacheDao? cache,
  })  : _apiClient = apiClient,
        _cache = cache;

  final ApiClient _apiClient;
  final OfflineCacheDao? _cache;

  static const Duration _cacheTtl = Duration(hours: 12);

  /// Baseline units per 1 USD used strictly as an offline emergency fallback
  /// when neither a remembered pair rate nor cached server rates exist.
  static const Map<String, double> _baselinePerUsd = {
    'USD': 1.0,
    'TZS': 2650.0,
    'KES': 129.0,
    'UGX': 3700.0,
    'RWF': 1380.0,
    'BIF': 2900.0,
    'EUR': 0.92,
    'GBP': 0.79,
    'ZAR': 18.2,
    'AED': 3.6725,
    'CNY': 7.25,
  };

  /// Resolves `1 [fromCurrency] = X [toCurrency]`.
  /// Priority:
  /// 1. Same currency -> 1.0
  /// 2. Remembered pair override (unless [preferMarketRate] is true)
  /// 3. Fresh cached backend rates (< 12h)
  /// 4. Live backend `GET /api/v1/currencies/rates?base=<toCurrency>`
  /// 5. Stale cached backend rates
  /// 6. Built-in East African baseline cross-rate
  Future<ExchangeRateResolution> resolveRate({
    required String fromCurrency,
    required String toCurrency,
    bool preferMarketRate = false,
  }) async {
    final from = CurrencyRegistry.normalizeCode(fromCurrency);
    final to = CurrencyRegistry.normalizeCode(toCurrency);
    if (from == to) {
      return const ExchangeRateResolution(rate: 1.0, source: 'identity');
    }

    if (!preferMarketRate) {
      final remembered = await getRememberedRate(from, to);
      if (remembered != null && remembered > 0) {
        return ExchangeRateResolution(rate: remembered, source: 'remembered');
      }
    }

    final cachedTable = await _loadCachedTable(to);
    if (cachedTable != null &&
        !preferMarketRate &&
        cachedTable.isFresh &&
        cachedTable.rates[from] != null &&
        cachedTable.rates[from]! > 0) {
      return ExchangeRateResolution(
        rate: cachedTable.rates[from]!,
        source: 'cache',
        updatedAtUtc: cachedTable.updatedAtUtc,
      );
    }

    final liveTable = await refreshRates(to);
    if (liveTable != null &&
        liveTable.rates[from] != null &&
        liveTable.rates[from]! > 0) {
      return ExchangeRateResolution(
        rate: liveTable.rates[from]!,
        source: liveTable.source,
        updatedAtUtc: liveTable.updatedAtUtc,
      );
    }

    if (cachedTable != null &&
        cachedTable.rates[from] != null &&
        cachedTable.rates[from]! > 0) {
      return ExchangeRateResolution(
        rate: cachedTable.rates[from]!,
        source: 'cache',
        updatedAtUtc: cachedTable.updatedAtUtc,
      );
    }

    return ExchangeRateResolution(
      rate: baselineRate(from, to),
      source: 'fallback',
    );
  }

  /// Convenience wrapper returning just the numeric rate.
  Future<double> getRate({
    required String fromCurrency,
    required String toCurrency,
    bool preferMarketRate = false,
  }) async {
    final res = await resolveRate(
      fromCurrency: fromCurrency,
      toCurrency: toCurrency,
      preferMarketRate: preferMarketRate,
    );
    return res.rate;
  }

  /// Persists the user's agreed/manual rate for `(fromCurrency, toCurrency)`
  /// locally so future offline invoices reuse it immediately.
  Future<void> rememberPairRate({
    required String fromCurrency,
    required String toCurrency,
    required double rate,
  }) async {
    if (_cache == null || !rate.isFinite || rate <= 0) return;
    final from = CurrencyRegistry.normalizeCode(fromCurrency);
    final to = CurrencyRegistry.normalizeCode(toCurrency);
    if (from == to) return;

    await _cache.save(_pairCacheKey(from, to), {
      'rate': rate,
      'updatedAtUtc': DateTime.now().toUtc().toIso8601String(),
    });
  }

  Future<double?> getRememberedRate(
      String fromCurrency, String toCurrency) async {
    if (_cache == null) return null;
    final from = CurrencyRegistry.normalizeCode(fromCurrency);
    final to = CurrencyRegistry.normalizeCode(toCurrency);
    if (from == to) return 1.0;

    final doc = await _cache.load(_pairCacheKey(from, to));
    final rawRate = doc?['rate'];
    if (rawRate is num && rawRate.isFinite && rawRate > 0) {
      return rawRate.toDouble();
    }
    return null;
  }

  /// Silently fetches and caches the latest rates for [baseCurrency] from the
  /// backend proxy (`GET /api/v1/currencies/rates?base=<baseCurrency>`).
  Future<CachedRateTable?> refreshRates(String baseCurrency) async {
    final base = CurrencyRegistry.normalizeCode(baseCurrency);
    try {
      final response = await _apiClient.get<dynamic>(
        ApiRoutes.v1('/currencies/rates'),
        query: <String, dynamic>{'base': base},
      );
      if (response.statusCode == 200 && response.data is Map) {
        final data = Map<String, dynamic>.from(response.data as Map);
        final rawRates = data['rates'];
        if (rawRates is Map) {
          final parsed = <String, double>{base: 1.0};
          for (final entry in rawRates.entries) {
            final key = entry.key.toString().trim().toUpperCase();
            final val = entry.value;
            if (key.length == 3 && val is num && val.isFinite && val > 0) {
              parsed[key] = val.toDouble();
            }
          }
          final updatedAt = data['updatedAtUtc'] != null
              ? DateTime.tryParse(data['updatedAtUtc'].toString())?.toUtc() ??
                  DateTime.now().toUtc()
              : DateTime.now().toUtc();
          final source = data['source']?.toString() ?? 'live';
          final table = CachedRateTable(
            baseCurrency: base,
            rates: parsed,
            updatedAtUtc: updatedAt,
            source: source,
          );
          if (_cache != null) {
            await _cache.save(_tableCacheKey(base), {
              'baseCurrency': base,
              'rates': parsed,
              'updatedAtUtc': DateTime.now().toUtc().toIso8601String(),
              'source': source,
            });
          }
          return table;
        }
      }
    } catch (_) {
      // Offline or unreachable — callers fall back to local cache/baseline.
    }
    return null;
  }

  Future<CachedRateTable?> _loadCachedTable(String baseCurrency) async {
    if (_cache == null) return null;
    final doc = await _cache.load(_tableCacheKey(baseCurrency));
    if (doc == null) return null;
    final rawRates = doc['rates'];
    if (rawRates is! Map) return null;

    final rates = <String, double>{};
    for (final entry in rawRates.entries) {
      final val = entry.value;
      if (val is num && val.isFinite && val > 0) {
        rates[entry.key.toString().toUpperCase()] = val.toDouble();
      }
    }
    final updatedAt = doc['updatedAtUtc'] != null
        ? DateTime.tryParse(doc['updatedAtUtc'].toString())?.toUtc()
        : null;
    return CachedRateTable(
      baseCurrency: baseCurrency,
      rates: rates,
      updatedAtUtc: updatedAt,
      source: 'cache',
    );
  }

  static double baselineRate(String fromCurrency, String toCurrency) {
    final from = CurrencyRegistry.normalizeCode(fromCurrency);
    final to = CurrencyRegistry.normalizeCode(toCurrency);
    if (from == to) return 1.0;

    final fromPerUsd = _baselinePerUsd[from];
    final toPerUsd = _baselinePerUsd[to];
    if (fromPerUsd != null && toPerUsd != null && fromPerUsd > 0) {
      return double.parse((toPerUsd / fromPerUsd).toStringAsFixed(6));
    }
    return 1.0;
  }

  static String formatRateDisplay(double rate) {
    if (rate >= 100) {
      return rate % 1 == 0 ? rate.toStringAsFixed(0) : rate.toStringAsFixed(2);
    }
    if (rate >= 1) {
      return rate.toStringAsFixed(4).replaceFirst(RegExp(r'\.?0+$'), '');
    }
    return rate.toStringAsFixed(6).replaceFirst(RegExp(r'\.?0+$'), '');
  }

  static String _pairCacheKey(String from, String to) => 'fx_pair_${from}_$to';
  static String _tableCacheKey(String base) => 'fx_table_$base';
}

class CachedRateTable {
  const CachedRateTable({
    required this.baseCurrency,
    required this.rates,
    required this.updatedAtUtc,
    required this.source,
  });

  final String baseCurrency;
  final Map<String, double> rates;
  final DateTime? updatedAtUtc;
  final String source;

  bool get isFresh {
    if (updatedAtUtc == null) return false;
    return DateTime.now().toUtc().difference(updatedAtUtc!) <
        ExchangeRateService._cacheTtl;
  }
}
