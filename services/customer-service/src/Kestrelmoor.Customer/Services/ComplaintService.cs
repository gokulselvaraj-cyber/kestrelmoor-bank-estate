using Kestrelmoor.Customer.Data;
using Kestrelmoor.Customer.Domain;
using Microsoft.EntityFrameworkCore;

namespace Kestrelmoor.Customer.Services;

public record NewComplaint(string CustomerId, string Channel, string Category, string Text);

public record ComplaintView(string ComplaintId, string Category, string Channel, DateTimeOffset ReceivedAt,
    DateOnly FinalResponseDue, bool Summarised);

/// <summary>
/// Complaint intake. The final response is due 8 weeks (56 days) after receipt; complaints in the categories
/// below are flagged for the vulnerable customers team as well.
/// </summary>
public class ComplaintService
{
    private static readonly HashSet<string> VulnerabilityCategories = new(StringComparer.OrdinalIgnoreCase)
    {
        "bereavement", "financial-difficulty", "health", "scam"
    };

    private static readonly HashSet<string> Channels = new(StringComparer.OrdinalIgnoreCase)
    {
        "app", "web", "phone", "branch", "letter"
    };

    private readonly CustomerDbContext _db;
    private readonly AuditTrail _audit;
    private readonly ILogger<ComplaintService> _log;

    public ComplaintService(CustomerDbContext db, AuditTrail audit, ILogger<ComplaintService> log)
    {
        _db = db;
        _audit = audit;
        _log = log;
    }

    public async Task<ComplaintView> LogAsync(NewComplaint input, CancellationToken ct)
    {
        if (!Channels.Contains(input.Channel))
        {
            throw new ArgumentException($"Unknown channel {input.Channel}");
        }
        if (string.IsNullOrWhiteSpace(input.Text) || input.Text.Length > 8000)
        {
            throw new ArgumentException("Complaint text must be 1 to 8000 characters");
        }
        var exists = await _db.Customers.AnyAsync(c => c.CustomerId == input.CustomerId, ct);
        if (!exists)
        {
            throw new KeyNotFoundException(input.CustomerId);
        }
        var complaint = new Complaint
        {
            ComplaintId = await NextIdAsync(ct),
            CustomerId = input.CustomerId,
            Channel = input.Channel.ToLowerInvariant(),
            Category = input.Category.ToLowerInvariant(),
            Text = input.Text.Trim(),
            ReceivedAt = DateTimeOffset.UtcNow,
        };
        _db.Complaints.Add(complaint);
        _audit.Record(input.CustomerId, "COMPLAINT_LOGGED", complaint.ComplaintId);
        await _db.SaveChangesAsync(ct);
        if (VulnerabilityCategories.Contains(complaint.Category))
        {
            _log.LogWarning("Complaint {ComplaintId} flagged for the vulnerable customers team", complaint.ComplaintId);
        }
        return ToView(complaint);
    }

    public async Task<IReadOnlyList<ComplaintView>> ForCustomerAsync(string customerId, CancellationToken ct)
    {
        var list = await _db.Complaints
            .Where(c => c.CustomerId == customerId)
            .OrderByDescending(c => c.ReceivedAt)
            .ToListAsync(ct);
        return list.Select(ToView).ToList();
    }

    private async Task<string> NextIdAsync(CancellationToken ct)
    {
        var year = DateTime.UtcNow.Year;
        var count = await _db.Complaints.CountAsync(c => c.ReceivedAt.Year == year, ct);
        return $"CMP-{year}-{count + 1:D5}";
    }

    private static ComplaintView ToView(Complaint c) =>
        new(c.ComplaintId, c.Category, c.Channel, c.ReceivedAt, c.FinalResponseDue, c.Summary != null);
}
