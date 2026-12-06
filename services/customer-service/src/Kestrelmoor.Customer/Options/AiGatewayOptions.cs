namespace Kestrelmoor.Customer.Options;

public class AiGatewayOptions
{
    public string BaseUrl { get; set; } = "";

    public string Model { get; set; } = "";

    public int MaxTokens { get; set; } = 600;

    public int TimeoutSeconds { get; set; } = 20;
}
