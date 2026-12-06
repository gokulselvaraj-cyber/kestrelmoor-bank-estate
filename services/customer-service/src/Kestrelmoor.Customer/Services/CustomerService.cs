using Kestrelmoor.Customer.Data;
using Kestrelmoor.Customer.Domain;
using Kestrelmoor.Customer.Dtos;
using Microsoft.EntityFrameworkCore;

namespace Kestrelmoor.Customer.Services;

public class CustomerService
{
    private readonly CustomerDbContext _db;
    private readonly AddressLookupClient _addresses;
    private readonly KycService _kyc;
    private readonly ILogger<CustomerService> _log;

    public CustomerService(CustomerDbContext db, AddressLookupClient addresses, KycService kyc,
        ILogger<CustomerService> log)
    {
        _db = db;
        _addresses = addresses;
        _kyc = kyc;
        _log = log;
    }

    public async Task<CustomerResponse?> GetAsync(string customerId, CancellationToken ct)
    {
        var c = await _db.Customers
            .Include(x => x.Addresses)
            .Include(x => x.Holds)
            .FirstOrDefaultAsync(x => x.CustomerId == customerId, ct);
        return c == null ? null : ToResponse(c);
    }

    public async Task<CustomerResponse> CreateAsync(CreateCustomerRequest req, CancellationToken ct)
    {
        var found = await _addresses.FindAsync(req.Postcode, req.BuildingNumber, ct);
        var customer = new Domain.Customer
        {
            CustomerId = await NextIdAsync(ct),
            Title = req.Title,
            FirstName = req.FirstName,
            LastName = req.LastName,
            DateOfBirth = req.DateOfBirth,
            NationalInsuranceNumber = req.NationalInsuranceNumber.Replace(" ", "").ToUpperInvariant(),
            Email = req.Email,
            MobilePhone = req.MobilePhone,
        };
        if (found != null)
        {
            customer.Addresses.Add(new Address
            {
                Line1 = found.Line1,
                Line2 = found.Line2,
                Town = found.Town,
                Postcode = found.Postcode,
                ValidFrom = DateOnly.FromDateTime(DateTime.UtcNow),
            });
        }
        _db.Customers.Add(customer);
        await _db.SaveChangesAsync(ct);
        await _kyc.RunAsync(customer, ct);
        _log.LogInformation("Created customer {CustomerId}", customer.CustomerId);
        return ToResponse(customer);
    }

    private async Task<string> NextIdAsync(CancellationToken ct)
    {
        var count = await _db.Customers.CountAsync(ct);
        return $"KMC-{count + 10_000_001:D8}";
    }

    private static CustomerResponse ToResponse(Domain.Customer c)
    {
        var a = c.CurrentAddress;
        return new CustomerResponse(c.CustomerId, c.FullName, c.DateOfBirth, c.Email, c.MobilePhone,
            a == null ? null : new AddressResponse(a.Line1, a.Line2, a.Town, a.Postcode, a.Country),
            c.KycStatus, c.Holds.Any(h => h.IsActive));
    }
}
