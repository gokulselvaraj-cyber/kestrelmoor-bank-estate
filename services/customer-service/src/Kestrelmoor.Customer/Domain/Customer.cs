namespace Kestrelmoor.Customer.Domain;

/// <summary>
/// A person who banks with us. accounts-service stores the same id as party_id; the ledger calls it
/// the account holder.
/// </summary>
public class Customer
{
    public string CustomerId { get; set; } = "";

    public string Title { get; set; } = "";

    public string FirstName { get; set; } = "";

    public string LastName { get; set; } = "";

    public string FullName => $"{FirstName} {LastName}".Trim();

    public DateOnly DateOfBirth { get; set; }

    public string NationalInsuranceNumber { get; set; } = "";

    public string Email { get; set; } = "";

    public string MobilePhone { get; set; } = "";

    public KycStatus KycStatus { get; set; } = KycStatus.NotStarted;

    public DateTimeOffset? KycCheckedAt { get; set; }

    public DateTimeOffset CreatedAt { get; set; } = DateTimeOffset.UtcNow;

    public DateTimeOffset? ClosedAt { get; set; }

    public List<Address> Addresses { get; set; } = new();

    public List<Hold> Holds { get; set; } = new();

    public Address? CurrentAddress => Addresses.Where(a => a.ValidTo == null).OrderByDescending(a => a.ValidFrom)
        .FirstOrDefault();

    public int AgeOn(DateOnly date)
    {
        var age = date.Year - DateOfBirth.Year;
        if (date < DateOfBirth.AddYears(age))
        {
            age--;
        }
        return age;
    }
}
