using Kestrelmoor.Customer.Data;
using Kestrelmoor.Customer.Domain;

namespace Kestrelmoor.Customer.Services;

/// <summary>Writes who changed what on a customer record. Kept for 7 years by the database retention job.</summary>
public class AuditTrail
{
    private readonly CustomerDbContext _db;
    private readonly IHttpContextAccessor _http;

    public AuditTrail(CustomerDbContext db, IHttpContextAccessor http)
    {
        _db = db;
        _http = http;
    }

    public void Record(string customerId, string action, string? detail = null)
    {
        var actor = _http.HttpContext?.User.Identity?.Name ?? "system";
        _db.Set<AuditEvent>().Add(new AuditEvent
        {
            CustomerId = customerId,
            Action = action,
            Actor = actor,
            Detail = detail is { Length: > 400 } ? detail[..400] : detail,
        });
    }
}
