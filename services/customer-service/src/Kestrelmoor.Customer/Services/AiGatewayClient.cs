using System.Net.Http.Json;
using System.Text.Json.Serialization;
using Kestrelmoor.Customer.Options;
using Microsoft.Extensions.Options;

namespace Kestrelmoor.Customer.Services;

/// <summary>Calls the internal AI gateway (chat completions style API).</summary>
public class AiGatewayClient
{
    private readonly HttpClient _http;
    private readonly AiGatewayOptions _options;

    public AiGatewayClient(HttpClient http, IOptions<AiGatewayOptions> options)
    {
        _options = options.Value;
        _http = http;
        _http.BaseAddress = new Uri(_options.BaseUrl.TrimEnd('/') + "/");
        _http.Timeout = TimeSpan.FromSeconds(_options.TimeoutSeconds);
    }

    public async Task<string> ChatAsync(string system, string user, CancellationToken ct)
    {
        var request = new ChatRequest(_options.Model, _options.MaxTokens, new[]
        {
            new ChatMessage("system", system),
            new ChatMessage("user", user),
        });
        var response = await _http.PostAsJsonAsync("chat", request, ct);
        response.EnsureSuccessStatusCode();
        var body = await response.Content.ReadFromJsonAsync<ChatResponse>(cancellationToken: ct);
        return body?.Choices.FirstOrDefault()?.Message.Content ?? "";
    }

    private record ChatRequest(
        [property: JsonPropertyName("model")] string Model,
        [property: JsonPropertyName("max_tokens")] int MaxTokens,
        [property: JsonPropertyName("messages")] ChatMessage[] Messages);

    private record ChatMessage(
        [property: JsonPropertyName("role")] string Role,
        [property: JsonPropertyName("content")] string Content);

    private record ChatResponse([property: JsonPropertyName("choices")] List<Choice> Choices);

    private record Choice([property: JsonPropertyName("message")] ChatMessage Message);
}
