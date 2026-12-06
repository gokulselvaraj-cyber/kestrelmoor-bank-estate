namespace Kestrelmoor.Customer.Domain;

public class Complaint
{
    public string ComplaintId { get; set; } = "";

    public string CustomerId { get; set; } = "";

    public string Channel { get; set; } = "";

    public string Category { get; set; } = "";

    public string Text { get; set; } = "";

    public string? Summary { get; set; }

    public DateTimeOffset ReceivedAt { get; set; }

    public DateTimeOffset? SummarisedAt { get; set; }

    public DateOnly FinalResponseDue => DateOnly.FromDateTime(ReceivedAt.AddDays(56).UtcDateTime);
}
