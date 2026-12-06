namespace Kestrelmoor.Customer.Domain;

/// <summary>
/// A legal hold on a customer record: while any hold is active the record must not be changed or purged,
/// whatever the retention rules say. Placed by Legal or Financial Crime with a case reference.
/// </summary>
public class Hold
{
    public Guid HoldId { get; set; } = Guid.NewGuid();

    public string CustomerId { get; set; } = "";

    public HoldReason Reason { get; set; }

    public string CaseRef { get; set; } = "";

    public string PlacedBy { get; set; } = "";

    public DateTimeOffset PlacedAt { get; set; } = DateTimeOffset.UtcNow;

    public DateTimeOffset? LiftedAt { get; set; }

    public bool IsActive => LiftedAt == null;
}

public enum HoldReason
{
    Litigation,
    RegulatorRequest,
    FraudInvestigation,
    Bereavement
}
