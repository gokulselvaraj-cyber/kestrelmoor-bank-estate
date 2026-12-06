using Kestrelmoor.Customer.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Kestrelmoor.Customer.Controllers;

public record LogComplaintRequest(string Channel, string Category, string Text);

[ApiController]
public class CustomerSupportController : ControllerBase
{
    private readonly ComplaintService _complaints;
    private readonly CustomerSearchService _search;
    private readonly AddressChangeService _addresses;

    public CustomerSupportController(ComplaintService complaints, CustomerSearchService search,
        AddressChangeService addresses)
    {
        _complaints = complaints;
        _search = search;
        _addresses = addresses;
    }

    [HttpPost("v1/customers/{customerId}/complaints")]
    [Authorize(Policy = "complaints.write")]
    public async Task<IActionResult> Log(string customerId, LogComplaintRequest req, CancellationToken ct)
    {
        try
        {
            var view = await _complaints.LogAsync(new NewComplaint(customerId, req.Channel, req.Category, req.Text), ct);
            return Created($"/v1/complaints/{view.ComplaintId}", view);
        }
        catch (KeyNotFoundException)
        {
            return NotFound();
        }
        catch (ArgumentException e)
        {
            return BadRequest(new { code = "VALIDATION_FAILED", message = e.Message });
        }
    }

    [HttpGet("v1/customers/{customerId}/complaints")]
    [Authorize(Policy = "customers.read")]
    public async Task<IActionResult> List(string customerId, CancellationToken ct) =>
        Ok(await _complaints.ForCustomerAsync(customerId, ct));

    [HttpGet("v1/customers")]
    [Authorize(Policy = "staff.search")]
    public async Task<IActionResult> Search([FromQuery] string surname, [FromQuery] string postcode,
        CancellationToken ct)
    {
        try
        {
            return Ok(await _search.SearchAsync(surname, postcode, ct));
        }
        catch (ArgumentException e)
        {
            return BadRequest(new { code = "VALIDATION_FAILED", message = e.Message });
        }
    }

    [HttpPut("v1/customers/{customerId}/address")]
    [Authorize(Policy = "customers.write")]
    public async Task<IActionResult> ChangeAddress(string customerId, AddressChange change, CancellationToken ct)
    {
        try
        {
            return await _addresses.ChangeAsync(customerId, change, ct) ? NoContent() : NotFound();
        }
        catch (InvalidOperationException e)
        {
            return Conflict(new { code = "LEGAL_HOLD", message = e.Message });
        }
        catch (ArgumentException e)
        {
            return BadRequest(new { code = "ADDRESS_NOT_FOUND", message = e.Message });
        }
    }
}
