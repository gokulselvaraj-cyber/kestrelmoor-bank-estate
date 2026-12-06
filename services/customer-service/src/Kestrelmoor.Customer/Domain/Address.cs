namespace Kestrelmoor.Customer.Domain;

public class Address
{
    public long AddressId { get; set; }

    public string CustomerId { get; set; } = "";

    public string Line1 { get; set; } = "";

    public string? Line2 { get; set; }

    public string Town { get; set; } = "";

    public string Postcode { get; set; } = "";

    public string Country { get; set; } = "GB";

    public DateOnly ValidFrom { get; set; }

    public DateOnly? ValidTo { get; set; }
}
