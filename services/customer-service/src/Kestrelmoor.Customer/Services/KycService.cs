using Kestrelmoor.Customer.Data;
using Kestrelmoor.Customer.Domain;
using Kestrelmoor.Customer.Options;
using Microsoft.Extensions.Options;

namespace Kestrelmoor.Customer.Services;

/// <summary>
/// Know-your-customer check run when a customer is created and again every RecheckAfterMonths.
/// </summary>
public class KycService
{
    // Formato do NI: duas letras, seis dígitos, uma letra final (A-D). Prefixos inválidos abaixo.
    private static readonly HashSet<string> InvalidPrefixes = new() { "BG", "GB", "KN", "NK", "NT", "TN", "ZZ" };

    private readonly CustomerDbContext _db;
    private readonly KycOptions _options;
    private readonly ILogger<KycService> _log;

    public KycService(CustomerDbContext db, IOptions<KycOptions> options, ILogger<KycService> log)
    {
        _db = db;
        _options = options.Value;
        _log = log;
    }

    public async Task<KycStatus> RunAsync(Domain.Customer customer, CancellationToken ct)
    {
        var reasons = new List<string>();
        var today = DateOnly.FromDateTime(DateTime.UtcNow);

        // Idade mínima vem da configuração (16 hoje); contas júnior passam por outro fluxo.
        if (customer.AgeOn(today) < _options.MinimumAge)
        {
            reasons.Add("UNDER_MINIMUM_AGE");
        }

        if (!IsValidNiNumber(customer.NationalInsuranceNumber))
        {
            reasons.Add("NI_NUMBER_INVALID");
        }

        // Sem endereço confirmado o caso vai para análise manual, não é recusado.
        var outcome = reasons.Count switch
        {
            0 when customer.CurrentAddress == null => KycStatus.Referred,
            0 => KycStatus.Passed,
            _ => KycStatus.Failed,
        };
        if (outcome == KycStatus.Referred)
        {
            reasons.Add("ADDRESS_NOT_CONFIRMED");
        }

        customer.KycStatus = outcome;
        customer.KycCheckedAt = DateTimeOffset.UtcNow;
        _db.KycChecks.Add(new KycCheck
        {
            CustomerId = customer.CustomerId,
            Outcome = outcome,
            Reasons = string.Join(",", reasons),
            CheckedAt = customer.KycCheckedAt.Value,
        });
        await _db.SaveChangesAsync(ct);
        _log.LogInformation("KYC {Outcome} for {CustomerId}", outcome, customer.CustomerId);
        return outcome;
    }

    public bool NeedsRecheck(Domain.Customer customer) =>
        customer.KycCheckedAt == null ||
        customer.KycCheckedAt.Value.AddMonths(_options.RecheckAfterMonths) < DateTimeOffset.UtcNow;

    internal static bool IsValidNiNumber(string ni)
    {
        if (ni.Length != 9)
        {
            return false;
        }
        var prefix = ni[..2];
        if (InvalidPrefixes.Contains(prefix) || "DFIQUV".Contains(prefix[0]) || "DFIQUVO".Contains(prefix[1]))
        {
            // QQ é o prefixo de exemplo usado nos testes e na documentação; aceitamos fora de produção.
            return prefix == "QQ" && !string.Equals(Environment.GetEnvironmentVariable("ASPNETCORE_ENVIRONMENT"),
                "Production", StringComparison.OrdinalIgnoreCase);
        }
        return ni[2..8].All(char.IsDigit) && "ABCD".Contains(ni[8]);
    }
}
