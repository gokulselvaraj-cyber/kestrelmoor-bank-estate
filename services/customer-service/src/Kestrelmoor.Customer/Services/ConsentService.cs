using Kestrelmoor.Customer.Data;
using Kestrelmoor.Customer.Domain;
using Microsoft.EntityFrameworkCore;

namespace Kestrelmoor.Customer.Services;

public record ConsentView(string Channel, bool Granted, DateTimeOffset RecordedAt);

/// <summary>
/// Consents are append-only: a change adds a row, the newest row per channel wins. No row means no consent.
/// </summary>
public class ConsentService
{
    private readonly CustomerDbContext _db;
    private readonly AuditTrail _audit;

    public ConsentService(CustomerDbContext db, AuditTrail audit)
    {
        _db = db;
        _audit = audit;
    }

    public async Task<IReadOnlyList<ConsentView>> CurrentAsync(string customerId, CancellationToken ct)
    {
        var rows = await _db.Set<Consent>()
            .Where(c => c.CustomerId == customerId)
            .ToListAsync(ct);
        return Enum.GetValues<ConsentChannel>()
            .Select(ch => rows.Where(r => r.Channel == ch).MaxBy(r => r.RecordedAt))
            .Select((r, i) => r == null
                ? new ConsentView(((ConsentChannel)i).ToString().ToUpperInvariant(), false, DateTimeOffset.MinValue)
                : new ConsentView(r.Channel.ToString().ToUpperInvariant(), r.Granted, r.RecordedAt))
            .ToList();
    }

    public async Task SetAsync(string customerId, ConsentChannel channel, bool granted, string source,
        CancellationToken ct)
    {
        _db.Set<Consent>().Add(new Consent
        {
            CustomerId = customerId,
            Channel = channel,
            Granted = granted,
            Source = source,
        });
        _audit.Record(customerId, granted ? "CONSENT_GRANTED" : "CONSENT_WITHDRAWN", channel.ToString());
        await _db.SaveChangesAsync(ct);
    }
}
