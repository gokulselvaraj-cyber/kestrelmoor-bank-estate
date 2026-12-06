using Kestrelmoor.Customer.Dtos;
using Kestrelmoor.Customer.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Kestrelmoor.Customer.Controllers;

[ApiController]
[Route("v1/complaints")]
public class ComplaintsController : ControllerBase
{
    private readonly ComplaintSummaryService _summaries;

    public ComplaintsController(ComplaintSummaryService summaries)
    {
        _summaries = summaries;
    }

    [HttpPost("{complaintId}/summary")]
    [Authorize(Policy = "complaints.write")]
    public async Task<ActionResult<ComplaintSummaryResponse>> Summarise(string complaintId, CancellationToken ct)
    {
        var result = await _summaries.SummariseAsync(complaintId, ct);
        return result == null ? NotFound() : Ok(result);
    }
}
