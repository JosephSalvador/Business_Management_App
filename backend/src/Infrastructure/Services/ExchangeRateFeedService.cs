using System.Text.Json;
using BusinessOS.Application.Ports;
using Microsoft.Extensions.Caching.Memory;
using Microsoft.Extensions.Logging;

namespace BusinessOS.Infrastructure.Services;

/// <summary>
/// Fetches daily foreign-exchange rates from open.er-api.com and caches them in memory
/// for 12 hours, converting API rates (1 Base = r Currency) into the East African invoice
/// convention (1 Currency = X Base). Falls back gracefully to stale cache or baseline rates
/// when offline or when the upstream feed is unreachable.
/// </summary>
public sealed class ExchangeRateFeedService : IExchangeRateFeedService
{
    private static readonly TimeSpan CacheTtl = TimeSpan.FromHours(12);
    private static readonly TimeSpan RequestTimeout = TimeSpan.FromSeconds(4);

    // Baseline units per 1 USD used only as an offline emergency fallback.
    private static readonly IReadOnlyDictionary<string, decimal> BaselinePerUsd =
        new Dictionary<string, decimal>(StringComparer.OrdinalIgnoreCase)
        {
            ["USD"] = 1m,
            ["TZS"] = 2650m,
            ["KES"] = 129m,
            ["UGX"] = 3700m,
            ["RWF"] = 1380m,
            ["BIF"] = 2900m,
            ["EUR"] = 0.92m,
            ["GBP"] = 0.79m,
            ["ZAR"] = 18.2m,
            ["AED"] = 3.6725m,
            ["CNY"] = 7.25m,
        };

    private readonly IHttpClientFactory _httpClientFactory;
    private readonly IMemoryCache _cache;
    private readonly ILogger<ExchangeRateFeedService> _logger;

    public ExchangeRateFeedService(
        IHttpClientFactory httpClientFactory,
        IMemoryCache cache,
        ILogger<ExchangeRateFeedService> logger)
    {
        _httpClientFactory = httpClientFactory;
        _cache = cache;
        _logger = logger;
    }

    public async Task<ExchangeRateSnapshot> GetRatesAsync(
        string baseCurrency,
        CancellationToken cancellationToken = default)
    {
        var normalizedBase = string.IsNullOrWhiteSpace(baseCurrency)
            ? "TZS"
            : baseCurrency.Trim().ToUpperInvariant();

        var freshKey = $"fx_rates_fresh:{normalizedBase}";
        if (_cache.TryGetValue(freshKey, out ExchangeRateSnapshot? cached) && cached is not null)
        {
            return cached with { Source = "cache" };
        }

        try
        {
            using var cts = CancellationTokenSource.CreateLinkedTokenSource(cancellationToken);
            cts.CancelAfter(RequestTimeout);

            var client = _httpClientFactory.CreateClient(nameof(ExchangeRateFeedService));
            using var response = await client.GetAsync(
                $"https://open.er-api.com/v6/latest/{Uri.EscapeDataString(normalizedBase)}",
                cts.Token);

            if (response.IsSuccessStatusCode)
            {
                await using var stream = await response.Content.ReadAsStreamAsync(cts.Token);
                using var doc = await JsonDocument.ParseAsync(stream, cancellationToken: cts.Token);
                if (doc.RootElement.TryGetProperty("rates", out var ratesProp) &&
                    ratesProp.ValueKind == JsonValueKind.Object)
                {
                    var converted = new Dictionary<string, decimal>(StringComparer.OrdinalIgnoreCase)
                    {
                        [normalizedBase] = 1m,
                    };

                    foreach (var entry in ratesProp.EnumerateObject())
                    {
                        if (entry.Value.ValueKind == JsonValueKind.Number &&
                            entry.Value.TryGetDecimal(out var perBase) &&
                            perBase > 0m)
                        {
                            var code = entry.Name.Trim().ToUpperInvariant();
                            if (code.Length == 3)
                            {
                                converted[code] = code == normalizedBase
                                    ? 1m
                                    : decimal.Round(1m / perBase, 6);
                            }
                        }
                    }

                    if (converted.Count > 1)
                    {
                        var liveSnapshot = new ExchangeRateSnapshot(
                            normalizedBase,
                            converted,
                            "live",
                            DateTime.UtcNow);
                        _cache.Set(freshKey, liveSnapshot, CacheTtl);
                        _cache.Set($"fx_rates_stale:{normalizedBase}", liveSnapshot, TimeSpan.FromDays(14));
                        return liveSnapshot;
                    }
                }
            }
        }
        catch (Exception ex) when (ex is not OperationCanceledException || !cancellationToken.IsCancellationRequested)
        {
            _logger.LogWarning(ex, "FX rate feed unavailable for base {BaseCurrency}; falling back to cached/baseline rates.", normalizedBase);
        }

        if (_cache.TryGetValue($"fx_rates_stale:{normalizedBase}", out ExchangeRateSnapshot? stale) &&
            stale is not null)
        {
            return stale with { Source = "stale_cache" };
        }

        return BuildBaselineSnapshot(normalizedBase);
    }

    private static ExchangeRateSnapshot BuildBaselineSnapshot(string baseCurrency)
    {
        var basePerUsd = BaselinePerUsd.TryGetValue(baseCurrency, out var value) ? value : 1m;
        var rates = new Dictionary<string, decimal>(StringComparer.OrdinalIgnoreCase)
        {
            [baseCurrency] = 1m,
        };

        foreach (var (code, perUsd) in BaselinePerUsd)
        {
            if (perUsd > 0m)
            {
                rates[code] = string.Equals(code, baseCurrency, StringComparison.OrdinalIgnoreCase)
                    ? 1m
                    : decimal.Round(basePerUsd / perUsd, 6);
            }
        }

        return new ExchangeRateSnapshot(baseCurrency, rates, "fallback", DateTime.UtcNow);
    }
}
