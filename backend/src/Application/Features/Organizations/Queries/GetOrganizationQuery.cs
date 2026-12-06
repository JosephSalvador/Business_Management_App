using BusinessOS.Application.Features.Organizations.Commands;
using BusinessOS.Application.Features.Organizations.Dtos;
using BusinessOS.Application.Ports;
using BusinessOS.Shared;
using BusinessOS.Shared.Storage;
using MediatR;

namespace BusinessOS.Application.Features.Organizations.Queries;

public sealed record GetOrganizationQuery : IRequest<Result<OrganizationDto>>;

public sealed class GetOrganizationQueryHandler : IRequestHandler<GetOrganizationQuery, Result<OrganizationDto>>
{
    private readonly ITenantContext _tenantContext;
    private readonly ITenantRepository _tenants;
    private readonly IFileStorage _fileStorage;

    public GetOrganizationQueryHandler(
        ITenantContext tenantContext,
        ITenantRepository tenants,
        IFileStorage fileStorage)
    {
        _tenantContext = tenantContext;
        _tenants = tenants;
        _fileStorage = fileStorage;
    }

    public async Task<Result<OrganizationDto>> Handle(
        GetOrganizationQuery request, CancellationToken cancellationToken)
    {
        var tenant = await _tenants.GetByIdAsync(_tenantContext.TenantId, cancellationToken);
        if (tenant is null)
        {
            return Error.NotFound("Organization not found.");
        }

        return Result.Success(OrganizationDtoMapper.ToDto(tenant, _fileStorage));
    }
}
