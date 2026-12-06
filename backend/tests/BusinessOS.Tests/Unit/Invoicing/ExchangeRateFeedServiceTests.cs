using System.Net;
using System.Text;
using BusinessOS.Application.Features.Invoicing.Queries;
using BusinessOS.Infrastructure.Services;
using Microsoft.Extensions.Caching.Memory;
using Microsoft.Extensions.Logging.Abstractions;

namespace BusinessOS.Tests.Unit.Invoicing;

public sealed class ExchangeRateFeedServiceTests
{
    private sealed class StubHttpMessageHandler : HttpMessageHandler
    {
        private readonly Func<HttpRequestMessage, HttpResponseMessage> _handler;

        public int CallCount { get; private set; }

        public StubHttpMessageHandler(Func<HttpRequestMessage, HttpResponseMessage> handler)
            => _handler = handler;

        protected override Task<HttpResponseMessage> SendAsync(
            HttpRequestMessage request, CancellationToken cancellationToken)
        {
            CallCount++;
            return Task.FromResult(_handler(request));
        }
    }

    private sealed class StubHttpClientFactory : IHttpClientFactory
    {
        private readonly HttpClient _client;

        public StubHttpClientFactory(HttpMessageHandler handler)
            => _client = new HttpClient(handler, disposeHandler: false);

        public HttpClient CreateClient(string name) => _client;
    }

    [Fact]
    public async Task GetRatesAsync_ConvertsApiRateToInvoiceConventionAndCaches()
    {
        var handler = new StubHttpMessageHandler(_ => new HttpResponseMessage(HttpStatusCode.OK)
        {
            Content = new StringContent(
                """{"result":"success","rates":{"TZS":1,"USD":0.0004,"KES":0.05}}""",
                Encoding.UTF8,
                "application/json"),
        });

        using var cache = new MemoryCache(new MemoryCacheOptions());
        var service = new ExchangeRateFeedService(
            new StubHttpClientFactory(handler),
            cache,
            NullLogger<ExchangeRateFeedService>.Instance);

        var first = await service.GetRatesAsync("TZS");
        Assert.Equal("TZS", first.BaseCurrency);
        Assert.Equal("live", first.Source);
        Assert.Equal(1m, first.Rates["TZS"]);
        Assert.Equal(2500m, first.Rates["USD"]);
        Assert.Equal(20m, first.Rates["KES"]);
        Assert.Equal(1, handler.CallCount);

        var second = await service.GetRatesAsync("tzs");
        Assert.Equal("cache", second.Source);
        Assert.Equal(2500m, second.Rates["USD"]);
        Assert.Equal(1, handler.CallCount);
    }

    [Fact]
    public async Task GetRatesAsync_WhenUpstreamFails_FallsBackToBaselineRates()
    {
        var handler = new StubHttpMessageHandler(_ => throw new HttpRequestException("Network down"));
        using var cache = new MemoryCache(new MemoryCacheOptions());
        var service = new ExchangeRateFeedService(
            new StubHttpClientFactory(handler),
            cache,
            NullLogger<ExchangeRateFeedService>.Instance);

        var queryHandler = new GetExchangeRatesQueryHandler(service);
        var result = await queryHandler.Handle(new GetExchangeRatesQuery("tzs"), CancellationToken.None);

        Assert.True(result.IsSuccess);
        Assert.Equal("TZS", result.Value.BaseCurrency);
        Assert.Equal("fallback", result.Value.Source);
        Assert.Equal(2650m, result.Value.Rates["USD"]);
        Assert.Equal(1m, result.Value.Rates["TZS"]);
    }
}
