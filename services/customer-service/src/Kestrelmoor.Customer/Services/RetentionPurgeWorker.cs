using Kestrelmoor.Customer.Data;
using Kestrelmoor.Customer.Options;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;

namespace Kestrelmoor.Customer.Services;

/// <summary>
/// Removes personal data of customers closed more than ClosedCustomerYears ago, unless a legal hold is active.
/// Runs weekly; the schedule itself is the PurgeCron setting, checked once an hour.
/// </summary>
public class RetentionPurgeWorker : BackgroundService
{
    private readonly IServiceScopeFactory _scopes;
    private readonly RetentionOptions _options;
    private readonly ILogger<RetentionPurgeWorker> _log;

    public RetentionPurgeWorker(IServiceScopeFactory scopes, IOptions<RetentionOptions> options,
        ILogger<RetentionPurgeWorker> log)
    {
        _scopes = scopes;
        _options = options.Value;
        _log = log;
    }

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        while (!stoppingToken.IsCancellationRequested)
        {
            var now = DateTimeOffset.UtcNow;
            if (now.DayOfWeek == DayOfWeek.Sunday && now.Hour == 3)
            {
                await PurgeAsync(now, stoppingToken);
            }
            await Task.Delay(TimeSpan.FromHours(1), stoppingToken);
        }
    }

    internal async Task<int> PurgeAsync(DateTimeOffset now, CancellationToken ct)
    {
        using var scope = _scopes.CreateScope();
        var db = scope.ServiceProvider.GetRequiredService<CustomerDbContext>();
        var cutoff = now.AddYears(-_options.ClosedCustomerYears);
        var due = await db.Customers
            .Include(c => c.Addresses)
            .Where(c => c.ClosedAt != null && c.ClosedAt < cutoff)
            .Where(c => !db.Holds.Any(h => h.CustomerId == c.CustomerId && h.LiftedAt == null))
            .Take(500)
            .ToListAsync(ct);
        foreach (var c in due)
        {
            c.FirstName = "REDACTED";
            c.LastName = "REDACTED";
            c.Email = "";
            c.MobilePhone = "";
            c.NationalInsuranceNumber = "";
            db.Addresses.RemoveRange(c.Addresses);
        }
        await db.SaveChangesAsync(ct);
        _log.LogInformation("Retention purge redacted {Count} customers closed before {Cutoff}", due.Count, cutoff);
        return due.Count;
    }
}
