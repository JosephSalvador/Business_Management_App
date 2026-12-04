using BusinessOS.Application.Ports;
using BusinessOS.Shared;
using FluentValidation;
using MediatR;

namespace BusinessOS.Application.Features.Invoicing.Queries;

public sealed record ExchangeRatesDto(
    string BaseCurrency,
    IReadOnlyDictionary<string, decimal> Rates,
    string Source,
    DateTime UpdatedAtUtc);

public sealed record GetExchangeRatesQuery(string BaseCurrency = "TZS")
    : IRequest<Result<ExchangeRatesDto>>;

public sealed class GetExchangeRatesQueryValidator : AbstractValidator<GetExchangeRatesQuery>
{
    public GetExchangeRatesQueryValidator()
    {
        RuleFor(x => x.BaseCurrency)
            .NotEmpty()
            .Length(3)
            .Matches("^[A-Za-z]{3}$")
            .WithMessage("BaseCurrency must be a 3-letter ISO-4217 currency code.");
    }
}

public sealed class GetExchangeRatesQueryHandler
    : IRequestHandler<GetExchangeRatesQuery, Result<ExchangeRatesDto>>
{
    private readonly IExchangeRateFeedService _feedService;

    public GetExchangeRatesQueryHandler(IExchangeRateFeedService feedService)
    {
        _feedService = feedService;
    }

    public async Task<Result<ExchangeRatesDto>> Handle(
        GetExchangeRatesQuery request, CancellationToken cancellationToken)
    {
        var baseCurrency = string.IsNullOrWhiteSpace(request.BaseCurrency)
            ? "TZS"
            : request.BaseCurrency.Trim().ToUpperInvariant();

        var snapshot = await _feedService.GetRatesAsync(baseCurrency, cancellationToken);
        return Result.Success(new ExchangeRatesDto(
            snapshot.BaseCurrency,
            snapshot.Rates,
            snapshot.Source,
            snapshot.UpdatedAtUtc));
    }
}
