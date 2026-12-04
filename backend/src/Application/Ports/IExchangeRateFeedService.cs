namespace BusinessOS.Application.Ports;

public sealed record ExchangeRateSnapshot(
    string BaseCurrency,
    IReadOnlyDictionary<string, decimal> Rates,
    string Source,
    DateTime UpdatedAtUtc);

public interface IExchangeRateFeedService
{
    Task<ExchangeRateSnapshot> GetRatesAsync(
        string baseCurrency,
        CancellationToken cancellationToken = default);
}
