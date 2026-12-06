namespace Kestrelmoor.Customer.Options;

public class KycOptions
{
    public string Provider { get; set; } = "internal";

    public int MinimumAge { get; set; } = 16;

    public int RecheckAfterMonths { get; set; } = 24;
}
