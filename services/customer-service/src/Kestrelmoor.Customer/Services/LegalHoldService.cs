using Kestrelmoor.Customer.Data;
using Kestrelmoor.Customer.Domain;
using Microsoft.EntityFrameworkCore;

namespace Kestrelmoor.Customer.Services;

public class LegalHoldService
{
    private readonly CustomerDbContext _db;

    public LegalHoldService(CustomerDbContext db)
    {
        _db = db;
    }

    public async Task<Hold> PlaceAsync(string customerId, HoldReason reason, string caseRef, string placedBy,
        CancellationToken ct)
    {
        var hold = new Hold { CustomerId = customerId, Reason = reason, CaseRef = caseRef, PlacedBy = placedBy };
        _db.Holds.Add(hold);
        await _db.SaveChangesAsync(ct);
        return hold;
    }

    public async Task<bool> LiftAsync(string customerId, Guid holdId, CancellationToken ct)
    {
        var hold = await _db.Holds.FirstOrDefaultAsync(h => h.HoldId == holdId && h.CustomerId == customerId, ct);
        if (hold == null || !hold.IsActive)
        {
            return false;
        }
        hold.LiftedAt = DateTimeOffset.UtcNow;
        await _db.SaveChangesAsync(ct);
        return true;
    }

    public Task<bool> IsUnderHoldAsync(string customerId, CancellationToken ct) =>
        _db.Holds.AnyAsync(h => h.CustomerId == customerId && h.LiftedAt == null, ct);
}
