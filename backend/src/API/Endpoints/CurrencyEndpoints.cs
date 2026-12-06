using Asp.Versioning.Builder;
using BusinessOS.Api.Http;
using BusinessOS.Application.Features.Invoicing.Queries;
using MediatR;
using Microsoft.AspNetCore.Mvc;

namespace BusinessOS.Api.Endpoints;

public static class CurrencyEndpoints
{
    public static IEndpointRouteBuilder MapCurrencyEndpoints(this IEndpointRouteBuilder app)
    {
        var api = app.MapGroup("/api/v{version:apiVersion}");
        var versionSet = api.NewApiVersionSet()
            .HasApiVersion(new Asp.Versioning.ApiVersion(1, 0))
            .ReportApiVersions()
            .Build();

        var currencies = api.MapGroup("/currencies")
            .WithApiVersionSet(versionSet)
            .WithTags("Currencies")
            .RequireAuthorization()
            .RequireRateLimiting("global");

        currencies.MapGet("/rates", GetRatesAsync)
            .WithName("GetCurrencyExchangeRates");

        return app;
    }

    private static async Task<IResult> GetRatesAsync(
        [FromQuery(Name = "base")] string? baseCurrency,
        ISender sender,
        CancellationToken cancellationToken)
        => (await sender.Send(
            new GetExchangeRatesQuery(string.IsNullOrWhiteSpace(baseCurrency) ? "TZS" : baseCurrency),
            cancellationToken)).ToApiResult();
}
