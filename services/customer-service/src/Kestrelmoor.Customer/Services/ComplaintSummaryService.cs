using Kestrelmoor.Customer.Data;
using Kestrelmoor.Customer.Dtos;
using Microsoft.EntityFrameworkCore;

namespace Kestrelmoor.Customer.Services;

/// <summary>
/// Writes a short summary of a complaint for the complaints handler, using the AI gateway.
/// The customer's details are included so the model can tell which account and person the complaint is about.
/// </summary>
public class ComplaintSummaryService
{
    private const string PromptPath = "Prompts/complaint-summary.prompt.txt";

    private readonly CustomerDbContext _db;
    private readonly AiGatewayClient _ai;
    private readonly ILogger<ComplaintSummaryService> _log;

    public ComplaintSummaryService(CustomerDbContext db, AiGatewayClient ai, ILogger<ComplaintSummaryService> log)
    {
        _db = db;
        _ai = ai;
        _log = log;
    }

    public async Task<ComplaintSummaryResponse?> SummariseAsync(string complaintId, CancellationToken ct)
    {
        var complaint = await _db.Complaints.FirstOrDefaultAsync(c => c.ComplaintId == complaintId, ct);
        if (complaint == null)
        {
            return null;
        }
        var customer = await _db.Customers.Include(c => c.Addresses)
            .FirstAsync(c => c.CustomerId == complaint.CustomerId, ct);

        var system = await File.ReadAllTextAsync(Path.Combine(AppContext.BaseDirectory, PromptPath), ct);
        var user = string.Join("\n",
            $"Customer: {customer.FullName}",
            $"Date of birth: {customer.DateOfBirth:yyyy-MM-dd}",
            $"National Insurance number: {customer.NationalInsuranceNumber}",
            $"Postcode: {customer.CurrentAddress?.Postcode}",
            $"Channel: {complaint.Channel}",
            $"Category: {complaint.Category}",
            "Complaint text:",
            complaint.Text);

        var summary = await _ai.ChatAsync(system, user, ct);
        complaint.Summary = summary;
        complaint.SummarisedAt = DateTimeOffset.UtcNow;
        await _db.SaveChangesAsync(ct);
        _log.LogInformation("Summarised complaint {ComplaintId} ({Length} chars)", complaintId, summary.Length);
        return new ComplaintSummaryResponse(complaint.ComplaintId, summary, complaint.FinalResponseDue);
    }
}
