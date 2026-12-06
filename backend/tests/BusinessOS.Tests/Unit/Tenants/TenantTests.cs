using BusinessOS.Application.Features.Organizations.Commands;
using BusinessOS.Application.Ports;
using BusinessOS.Domain.Identity;
using BusinessOS.Domain.Tenants;
using BusinessOS.Shared.Storage;

namespace BusinessOS.Tests.Unit.Tenants;

public sealed class TenantTests
{
    [Fact]
    public void Create_DefaultsCurrencyToTzs()
    {
        var tenant = Tenant.Create(Guid.NewGuid(), "Acme Ltd");

        Assert.Equal("TZS", tenant.Currency);
        Assert.Equal("TZ", tenant.CountryCode);
        Assert.True(tenant.IsActive);
    }

    [Fact]
    public void Create_WithCountryCode_NormalizesToUpper()
    {
        var tenant = Tenant.Create(Guid.NewGuid(), "Acme Ltd", countryCode: "ke");

        Assert.Equal("KE", tenant.CountryCode);
    }

    [Fact]
    public void UpdateCountryCode_SetsNormalizedCode()
    {
        var tenant = Tenant.Create(Guid.NewGuid(), "Acme Ltd");

        tenant.UpdateCountryCode(" ug ");

        Assert.Equal("UG", tenant.CountryCode);
    }

    [Fact]
    public void UpdateProfile_SetsAllFieldsAndTrimsName()
    {
        var tenant = Tenant.Create(Guid.NewGuid(), "Acme Ltd");

        tenant.UpdateProfile(" Acme Ltd. ", "info@acme.local", "255700000000", "Plot 2, Dar", "TIN-123");

        Assert.Equal("Acme Ltd.", tenant.Name);
        Assert.Equal("info@acme.local", tenant.ContactEmail);
        Assert.Equal("255700000000", tenant.ContactPhone);
        Assert.Equal("Plot 2, Dar", tenant.Address);
        Assert.Equal("TIN-123", tenant.TaxId);
    }

    [Fact]
    public void NewPermissions_ArePartOfAll()
    {
        Assert.Contains(PermissionNames.OrganizationsView, PermissionNames.All);
        Assert.Contains(PermissionNames.OrganizationsManage, PermissionNames.All);
        Assert.Contains(PermissionNames.BranchesView, PermissionNames.All);
        Assert.Contains(PermissionNames.BranchesCreate, PermissionNames.All);
        Assert.Contains(PermissionNames.BranchesUpdate, PermissionNames.All);
        Assert.Contains(PermissionNames.BranchesDelete, PermissionNames.All);
    }

    [Fact]
    public void SetStampKey_SetsReplacesAndWipesStampKey()
    {
        var tenant = Tenant.Create(Guid.NewGuid(), "Acme Ltd");

        tenant.SetStampKey("  tenants/1/stamps/v1.png  ");
        Assert.Equal("tenants/1/stamps/v1.png", tenant.StampKey);

        // Unrelated profile updates preserve StampKey
        tenant.UpdateProfile("Acme Ltd Updated", null, null, null, null);
        Assert.Equal("tenants/1/stamps/v1.png", tenant.StampKey);

        // Replacing or wiping with empty/whitespace sets null
        tenant.SetStampKey("tenants/1/stamps/v2.png");
        Assert.Equal("tenants/1/stamps/v2.png", tenant.StampKey);

        tenant.SetStampKey("   ");
        Assert.Null(tenant.StampKey);
    }

    [Fact]
    public async Task StampCommands_UploadReplaceAndDeleteInObjectStorageWithoutSavingBytesInDb()
    {
        var tenant = Tenant.Create(Guid.NewGuid(), "Acme Ltd");
        var storage = new InMemoryFileStorage();
        var tenantContext = new StubTenantContext(tenant.Id);
        var repo = new StubTenantRepository(tenant);

        // Valid 1x1 PNG header bytes
        var pngBytes = new byte[] { 0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00 };
        var uploadHandler = new UploadOrganizationStampCommandHandler(tenantContext, repo, storage);

        var first = await uploadHandler.Handle(
            new UploadOrganizationStampCommand(Convert.ToBase64String(pngBytes)),
            CancellationToken.None);
        Assert.True(first.IsSuccess);
        var firstKey = first.Value!.StampKey!;
        Assert.StartsWith($"tenants/{tenant.Id:N}/stamps/", firstKey);
        Assert.True(await storage.ExistsAsync(firstKey));
        Assert.Equal($"https://cdn.example.test/{firstKey}", first.Value.StampUrl);

        // Replace deletes previous object from Cloudflare R2 / object storage
        var second = await uploadHandler.Handle(
            new UploadOrganizationStampCommand(Convert.ToBase64String(pngBytes)),
            CancellationToken.None);
        Assert.True(second.IsSuccess);
        var secondKey = second.Value!.StampKey!;
        Assert.NotEqual(firstKey, secondKey);
        Assert.False(await storage.ExistsAsync(firstKey));
        Assert.True(await storage.ExistsAsync(secondKey));

        // Delete wipes object from storage AND clears Tenant.StampKey
        var deleteHandler = new DeleteOrganizationStampCommandHandler(tenantContext, repo, storage);
        var deleted = await deleteHandler.Handle(new DeleteOrganizationStampCommand(), CancellationToken.None);
        Assert.True(deleted.IsSuccess);
        Assert.Null(deleted.Value!.StampKey);
        Assert.Null(deleted.Value.StampUrl);
        Assert.Null(tenant.StampKey);
        Assert.False(await storage.ExistsAsync(secondKey));
    }

    private sealed class InMemoryFileStorage : IFileStorage
    {
        private readonly Dictionary<string, byte[]> _objects = new(StringComparer.Ordinal);

        public async Task<string> PutAsync(Stream content, string key, string contentType, CancellationToken ct = default)
        {
            using var ms = new MemoryStream();
            await content.CopyToAsync(ms, ct);
            _objects[key] = ms.ToArray();
            return key;
        }

        public Task<Stream> GetAsync(string key, CancellationToken ct = default)
            => _objects.TryGetValue(key, out var bytes)
                ? Task.FromResult<Stream>(new MemoryStream(bytes, writable: false))
                : throw new FileNotFoundException(key);

        public Task<bool> ExistsAsync(string key, CancellationToken ct = default)
            => Task.FromResult(_objects.ContainsKey(key));

        public Task DeleteAsync(string key, CancellationToken ct = default)
        {
            _objects.Remove(key);
            return Task.CompletedTask;
        }

        public string GetPublicUrl(string key) => $"https://cdn.example.test/{key}";
    }

    private sealed class StubTenantContext(Guid tenantId) : ITenantContext
    {
        public Guid TenantId => tenantId;
        public Guid? UserId => null;
        public string? IpAddress => null;
        public string? UserAgent => null;
        public string? CurrentRefreshToken => null;
    }

    private sealed class StubTenantRepository(Tenant tenant) : ITenantRepository
    {
        public Task<Tenant?> GetByIdAsync(Guid id, CancellationToken cancellationToken = default)
            => Task.FromResult<Tenant?>(id == tenant.Id ? tenant : null);

        public Task<Tenant?> GetByNameAsync(string name, CancellationToken cancellationToken = default)
            => Task.FromResult<Tenant?>(null);

        public Task<bool> ExistsByNameAsync(string name, CancellationToken cancellationToken = default)
            => Task.FromResult(false);

        public Task AddAsync(Tenant t, CancellationToken cancellationToken = default) => Task.CompletedTask;
    }
}
