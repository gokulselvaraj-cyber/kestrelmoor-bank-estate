namespace Kestrelmoor.Customer.Domain;

public class AuditEvent
{
    public long AuditEventId { get; set; }

    public string CustomerId { get; set; } = "";

    public string Action { get; set; } = "";

    public string Actor { get; set; } = "";

    public string? Detail { get; set; }

    public DateTimeOffset At { get; set; } = DateTimeOffset.UtcNow;
}
