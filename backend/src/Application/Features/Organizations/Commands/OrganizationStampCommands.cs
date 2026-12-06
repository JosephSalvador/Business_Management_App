using BusinessOS.Application.Features.Organizations.Dtos;
using BusinessOS.Application.Ports;
using BusinessOS.Domain.Tenants;
using BusinessOS.Shared;
using BusinessOS.Shared.Storage;
using MediatR;

namespace BusinessOS.Application.Features.Organizations.Commands;

public sealed record OrganizationStampBinary(byte[] Bytes, string ContentType);

public sealed record UploadOrganizationStampCommand(
    string ImageBase64,
    string ContentType = "image/png") : IRequest<Result<OrganizationDto>>;

public sealed record DeleteOrganizationStampCommand : IRequest<Result<OrganizationDto>>;

public sealed record GetOrganizationStampQuery : IRequest<Result<OrganizationStampBinary>>;

public static class OrganizationDtoMapper
{
    public static OrganizationDto ToDto(Tenant tenant, IFileStorage fileStorage)
    {
        string? stampUrl = null;
        if (!string.IsNullOrWhiteSpace(tenant.StampKey))
        {
            var publicUrl = fileStorage.GetPublicUrl(tenant.StampKey);
            stampUrl = string.IsNullOrWhiteSpace(publicUrl) ? null : publicUrl;
        }

        return new OrganizationDto(
            tenant.Id,
            tenant.Name,
            tenant.ContactEmail,
            tenant.ContactPhone,
            tenant.Address,
            tenant.Currency,
            tenant.CountryCode,
            tenant.TaxId,
            tenant.IsActive,
            tenant.LogoBase64,
            tenant.BankName,
            tenant.BankAccountName,
            tenant.BankAccountNumber,
            tenant.BankBranchOrSwift,
            tenant.MobileMoneyDetails,
            tenant.InvoiceTerms,
            tenant.AuthorizedSignatoryName,
            tenant.AuthorizedSignatoryTitle,
            tenant.PaymentAccountsJson,
            tenant.StampKey,
            stampUrl);
    }
}

public sealed class UploadOrganizationStampCommandHandler
    : IRequestHandler<UploadOrganizationStampCommand, Result<OrganizationDto>>
{
    private const int MaxStampBytes = 2 * 1024 * 1024;
    private readonly ITenantContext _tenantContext;
    private readonly ITenantRepository _tenants;
    private readonly IFileStorage _fileStorage;

    public UploadOrganizationStampCommandHandler(
        ITenantContext tenantContext,
        ITenantRepository tenants,
        IFileStorage fileStorage)
    {
        _tenantContext = tenantContext;
        _tenants = tenants;
        _fileStorage = fileStorage;
    }

    public async Task<Result<OrganizationDto>> Handle(
        UploadOrganizationStampCommand command,
        CancellationToken cancellationToken)
    {
        var tenant = await _tenants.GetByIdAsync(_tenantContext.TenantId, cancellationToken);
        if (tenant is null)
        {
            return Error.NotFound("Organization not found.");
        }

        if (!TryDecodeImage(command.ImageBase64, out var bytes, out var ext, out var contentType))
        {
            return Error.Validation("Invalid stamp image. Please upload a PNG, JPEG, or WebP image under 2 MB.");
        }

        var newKey = $"tenants/{tenant.Id:N}/stamps/{Guid.NewGuid():N}.{ext}";
        await using var stream = new MemoryStream(bytes, writable: false);
        await _fileStorage.PutAsync(stream, newKey, contentType, cancellationToken);

        var previousKey = tenant.StampKey;
        tenant.SetStampKey(newKey);

        if (!string.IsNullOrWhiteSpace(previousKey) &&
            !string.Equals(previousKey, newKey, StringComparison.Ordinal))
        {
            try
            {
                await _fileStorage.DeleteAsync(previousKey, cancellationToken);
            }
            catch
            {
                // Best-effort cleanup of replaced stamp object so replacement never fails on missing old key.
            }
        }

        return Result.Success(OrganizationDtoMapper.ToDto(tenant, _fileStorage));
    }

    private static bool TryDecodeImage(
        string? rawBase64,
        out byte[] bytes,
        out string extension,
        out string contentType)
    {
        bytes = Array.Empty<byte>();
        extension = "png";
        contentType = "image/png";

        if (string.IsNullOrWhiteSpace(rawBase64))
        {
            return false;
        }

        var clean = rawBase64.Trim();
        var commaIndex = clean.IndexOf(',');
        if (clean.StartsWith("data:", StringComparison.OrdinalIgnoreCase) && commaIndex >= 0)
        {
            clean = clean[(commaIndex + 1)..];
        }

        try
        {
            bytes = Convert.FromBase64String(clean);
        }
        catch (FormatException)
        {
            return false;
        }

        if (bytes.Length == 0 || bytes.Length > MaxStampBytes)
        {
            return false;
        }

        // PNG magic: 89 50 4E 47
        if (bytes.Length >= 8 && bytes[0] == 0x89 && bytes[1] == 0x50 && bytes[2] == 0x4E && bytes[3] == 0x47)
        {
            extension = "png";
            contentType = "image/png";
            return true;
        }

        // JPEG magic: FF D8 FF
        if (bytes.Length >= 3 && bytes[0] == 0xFF && bytes[1] == 0xD8 && bytes[2] == 0xFF)
        {
            extension = "jpg";
            contentType = "image/jpeg";
            return true;
        }

        // WEBP magic: RIFF....WEBP
        if (bytes.Length >= 12 &&
            bytes[0] == 0x52 && bytes[1] == 0x49 && bytes[2] == 0x46 && bytes[3] == 0x46 &&
            bytes[8] == 0x57 && bytes[9] == 0x45 && bytes[10] == 0x42 && bytes[11] == 0x50)
        {
            extension = "webp";
            contentType = "image/webp";
            return true;
        }

        return false;
    }
}

public sealed class DeleteOrganizationStampCommandHandler
    : IRequestHandler<DeleteOrganizationStampCommand, Result<OrganizationDto>>
{
    private readonly ITenantContext _tenantContext;
    private readonly ITenantRepository _tenants;
    private readonly IFileStorage _fileStorage;

    public DeleteOrganizationStampCommandHandler(
        ITenantContext tenantContext,
        ITenantRepository tenants,
        IFileStorage fileStorage)
    {
        _tenantContext = tenantContext;
        _tenants = tenants;
        _fileStorage = fileStorage;
    }

    public async Task<Result<OrganizationDto>> Handle(
        DeleteOrganizationStampCommand command,
        CancellationToken cancellationToken)
    {
        var tenant = await _tenants.GetByIdAsync(_tenantContext.TenantId, cancellationToken);
        if (tenant is null)
        {
            return Error.NotFound("Organization not found.");
        }

        var previousKey = tenant.StampKey;
        tenant.SetStampKey(null);

        if (!string.IsNullOrWhiteSpace(previousKey))
        {
            try
            {
                await _fileStorage.DeleteAsync(previousKey, cancellationToken);
            }
            catch (FileNotFoundException)
            {
                // Already deleted from bucket.
            }
        }

        return Result.Success(OrganizationDtoMapper.ToDto(tenant, _fileStorage));
    }
}

public sealed class GetOrganizationStampQueryHandler
    : IRequestHandler<GetOrganizationStampQuery, Result<OrganizationStampBinary>>
{
    private readonly ITenantContext _tenantContext;
    private readonly ITenantRepository _tenants;
    private readonly IFileStorage _fileStorage;

    public GetOrganizationStampQueryHandler(
        ITenantContext tenantContext,
        ITenantRepository tenants,
        IFileStorage fileStorage)
    {
        _tenantContext = tenantContext;
        _tenants = tenants;
        _fileStorage = fileStorage;
    }

    public async Task<Result<OrganizationStampBinary>> Handle(
        GetOrganizationStampQuery query,
        CancellationToken cancellationToken)
    {
        var tenant = await _tenants.GetByIdAsync(_tenantContext.TenantId, cancellationToken);
        if (tenant is null || string.IsNullOrWhiteSpace(tenant.StampKey))
        {
            return Error.NotFound("Organization stamp not found.");
        }

        try
        {
            await using var stream = await _fileStorage.GetAsync(tenant.StampKey, cancellationToken);
            using var ms = new MemoryStream();
            await stream.CopyToAsync(ms, cancellationToken);
            var contentType = tenant.StampKey.EndsWith(".jpg", StringComparison.OrdinalIgnoreCase)
                ? "image/jpeg"
                : tenant.StampKey.EndsWith(".webp", StringComparison.OrdinalIgnoreCase)
                    ? "image/webp"
                    : "image/png";
            return Result.Success(new OrganizationStampBinary(ms.ToArray(), contentType));
        }
        catch (FileNotFoundException)
        {
            return Error.NotFound("Organization stamp object not found in storage.");
        }
    }
}
