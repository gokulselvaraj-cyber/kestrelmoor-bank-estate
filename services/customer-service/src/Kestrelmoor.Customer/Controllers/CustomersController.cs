using Kestrelmoor.Customer.Dtos;
using Kestrelmoor.Customer.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Kestrelmoor.Customer.Controllers;

[ApiController]
[Route("v1/customers")]
public class CustomersController : ControllerBase
{
    private readonly CustomerService _customers;
    private readonly LegalHoldService _holds;

    public CustomersController(CustomerService customers, LegalHoldService holds)
    {
        _customers = customers;
        _holds = holds;
    }

    [HttpGet("{customerId}")]
    [Authorize(Policy = "customers.read")]
    public async Task<ActionResult<CustomerResponse>> Get(string customerId, CancellationToken ct)
    {
        var c = await _customers.GetAsync(customerId, ct);
        return c == null ? NotFound() : Ok(c);
    }

    [HttpGet("{customerId}/kyc")]
    [Authorize(Policy = "customers.read")]
    public async Task<ActionResult<KycResponse>> Kyc(string customerId, CancellationToken ct)
    {
        var c = await _customers.GetAsync(customerId, ct);
        if (c == null)
        {
            return NotFound();
        }
        return Ok(new KycResponse(c.CustomerId, c.KycStatus.ToString().ToUpperInvariant(), null));
    }

    [HttpPost]
    [Authorize(Policy = "customers.write")]
    public async Task<ActionResult<CustomerResponse>> Create(CreateCustomerRequest request, CancellationToken ct)
    {
        var c = await _customers.CreateAsync(request, ct);
        return CreatedAtAction(nameof(Get), new { customerId = c.CustomerId }, c);
    }

    [HttpPost("{customerId}/holds")]
    [Authorize(Policy = "customers.write")]
    public async Task<IActionResult> PlaceHold(string customerId, PlaceHoldRequest request, CancellationToken ct)
    {
        var hold = await _holds.PlaceAsync(customerId, request.Reason, request.CaseRef,
            User.Identity?.Name ?? "unknown", ct);
        return Created($"/v1/customers/{customerId}/holds/{hold.HoldId}", new { hold.HoldId });
    }

    [HttpDelete("{customerId}/holds/{holdId:guid}")]
    [Authorize(Policy = "customers.write")]
    public async Task<IActionResult> LiftHold(string customerId, Guid holdId, CancellationToken ct) =>
        await _holds.LiftAsync(customerId, holdId, ct) ? NoContent() : NotFound();
}
