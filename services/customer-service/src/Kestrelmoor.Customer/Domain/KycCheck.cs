namespace Kestrelmoor.Customer.Domain;

public class KycCheck
{
    public long KycCheckId { get; set; }

    public string CustomerId { get; set; } = "";

    public KycStatus Outcome { get; set; }

    public string Reasons { get; set; } = "";

    public DateTimeOffset CheckedAt { get; set; }
}
