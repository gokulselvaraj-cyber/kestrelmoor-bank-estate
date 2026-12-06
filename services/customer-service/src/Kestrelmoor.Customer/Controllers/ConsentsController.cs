using Kestrelmoor.Customer.Domain;
using Kestrelmoor.Customer.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace Kestrelmoor.Customer.Controllers;

public record SetConsentRequest(ConsentChannel Channel, bool Granted);

[ApiController]
[Route("v1/customers/{customerId}/consents")]
public class ConsentsController : ControllerBase
{
    private readonly ConsentService _consents;

    public ConsentsController(ConsentService consents)
    {
        _consents = consents;
    }

    [HttpGet]
    [Authorize(Policy = "customers.read")]
    public async Task<IActionResult> Get(string customerId, CancellationToken ct) =>
        Ok(await _consents.CurrentAsync(customerId, ct));

    [HttpPut]
    [Authorize(Policy = "customers.write")]
    public async Task<IActionResult> Set(string customerId, SetConsentRequest request, CancellationToken ct)
    {
        await _consents.SetAsync(customerId, request.Channel, request.Granted, "api", ct);
        return NoContent();
    }
}
