using Kestrelmoor.Customer.Data;
using Microsoft.EntityFrameworkCore;

namespace Kestrelmoor.Customer.Services;

public record CustomerSearchHit(string CustomerId, string FullName, string Postcode, int BirthYear);

/// <summary>
/// Branch staff search by surname and postcode. Returns at most 20 hits and only the birth year, so the
/// screen does not show full dates of birth to staff who do not need them.
/// </summary>
public class CustomerSearchService
{
    private const int MaxHits = 20;

    private readonly CustomerDbContext _db;

    public CustomerSearchService(CustomerDbContext db)
    {
        _db = db;
    }

    public async Task<IReadOnlyList<CustomerSearchHit>> SearchAsync(string surname, string postcode,
        CancellationToken ct)
    {
        if (surname.Length < 2)
        {
            throw new ArgumentException("Enter at least 2 letters of the surname");
        }
        var pc = postcode.Replace(" ", "").ToUpperInvariant();
        var rows = await _db.Customers
            .Include(c => c.Addresses)
            .Where(c => EF.Functions.ILike(c.LastName, surname + "%"))
            .Where(c => c.Addresses.Any(a => a.ValidTo == null && a.Postcode.Replace(" ", "").ToUpper() == pc))
            .OrderBy(c => c.LastName).ThenBy(c => c.FirstName)
            .Take(MaxHits)
            .ToListAsync(ct);
        return rows.Select(c => new CustomerSearchHit(c.CustomerId, c.FullName, c.CurrentAddress?.Postcode ?? "",
            c.DateOfBirth.Year)).ToList();
    }
}
