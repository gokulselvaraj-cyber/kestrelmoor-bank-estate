using Kestrelmoor.Customer.Data;
using Kestrelmoor.Customer.Domain;
using Microsoft.EntityFrameworkCore;

namespace Kestrelmoor.Customer.Services;

public record AddressChange(string Postcode, string BuildingNumber, DateOnly MovedOn);

/// <summary>
/// Changes the customer's address. The old address is closed (ValidTo) rather than deleted, because statements
/// and KYC history need it. Not allowed while a legal hold is active.
/// </summary>
public class AddressChangeService
{
    private readonly CustomerDbContext _db;
    private readonly AddressLookupClient _lookup;
    private readonly LegalHoldService _holds;
    private readonly AuditTrail _audit;

    public AddressChangeService(CustomerDbContext db, AddressLookupClient lookup, LegalHoldService holds,
        AuditTrail audit)
    {
        _db = db;
        _lookup = lookup;
        _holds = holds;
        _audit = audit;
    }

    public async Task<bool> ChangeAsync(string customerId, AddressChange change, CancellationToken ct)
    {
        if (await _holds.IsUnderHoldAsync(customerId, ct))
        {
            throw new InvalidOperationException("Customer record is under legal hold");
        }
        var customer = await _db.Customers.Include(c => c.Addresses)
            .FirstOrDefaultAsync(c => c.CustomerId == customerId, ct);
        if (customer == null)
        {
            return false;
        }
        var found = await _lookup.FindAsync(change.Postcode, change.BuildingNumber, ct)
            ?? throw new ArgumentException("Address not found for that postcode and building number");
        foreach (var open in customer.Addresses.Where(a => a.ValidTo == null))
        {
            open.ValidTo = change.MovedOn.AddDays(-1);
        }
        customer.Addresses.Add(new Address
        {
            CustomerId = customerId,
            Line1 = found.Line1,
            Line2 = found.Line2,
            Town = found.Town,
            Postcode = found.Postcode,
            ValidFrom = change.MovedOn,
        });
        _audit.Record(customerId, "ADDRESS_CHANGED", found.Postcode);
        await _db.SaveChangesAsync(ct);
        return true;
    }
}
