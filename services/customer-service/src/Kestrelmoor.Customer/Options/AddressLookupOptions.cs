namespace Kestrelmoor.Customer.Options;

public class AddressLookupOptions
{
    public string BaseUrl { get; set; } = "";

    public string ApiKey { get; set; } = "";

    public int TimeoutSeconds { get; set; } = 3;
}
