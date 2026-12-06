using System.Net.Http.Json;
using Kestrelmoor.Customer.Options;
using Microsoft.Extensions.Options;

namespace Kestrelmoor.Customer.Services;

public record FoundAddress(string Line1, string? Line2, string Town, string Postcode);

/// <summary>Looks up a UK address by postcode and building number.</summary>
public class AddressLookupClient
{
    private readonly HttpClient _http;
    private readonly AddressLookupOptions _options;

    public AddressLookupClient(HttpClient http, IOptions<AddressLookupOptions> options)
    {
        _options = options.Value;
        _http = http;
        _http.BaseAddress = new Uri(_options.BaseUrl.TrimEnd('/') + "/");
        _http.Timeout = TimeSpan.FromSeconds(_options.TimeoutSeconds);
        _http.DefaultRequestHeaders.Add("X-Api-Key", _options.ApiKey);
    }

    public async Task<FoundAddress?> FindAsync(string postcode, string buildingNumber, CancellationToken ct)
    {
        // O serviço devolve 404 quando o código postal não existe; tratamos como "sem endereço".
        var normalised = postcode.Replace(" ", "").ToUpperInvariant();
        var response = await _http.GetAsync($"addresses?postcode={normalised}&building={buildingNumber}", ct);
        if (response.StatusCode == System.Net.HttpStatusCode.NotFound)
        {
            return null;
        }
        response.EnsureSuccessStatusCode();
        var results = await response.Content.ReadFromJsonAsync<List<FoundAddress>>(cancellationToken: ct);
        // Se houver mais de um resultado, ficamos com o primeiro (ordenado pelo fornecedor).
        return results?.FirstOrDefault();
    }
}
