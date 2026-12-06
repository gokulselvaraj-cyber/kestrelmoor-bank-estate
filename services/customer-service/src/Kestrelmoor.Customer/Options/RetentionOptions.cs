namespace Kestrelmoor.Customer.Options;

public class RetentionOptions
{
    public int ClosedCustomerYears { get; set; } = 6;

    public string PurgeCron { get; set; } = "0 3 * * 0";
}
