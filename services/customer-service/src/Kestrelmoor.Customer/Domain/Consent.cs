namespace Kestrelmoor.Customer.Domain;

/// <summary>Marketing consent for one channel. Service messages (payments, security) never need consent.</summary>
public class Consent
{
    public long ConsentId { get; set; }

    public string CustomerId { get; set; } = "";

    public ConsentChannel Channel { get; set; }

    public bool Granted { get; set; }

    public string Source { get; set; } = "";

    public DateTimeOffset RecordedAt { get; set; } = DateTimeOffset.UtcNow;
}

public enum ConsentChannel
{
    Email,
    Sms,
    Post,
    Phone
}
