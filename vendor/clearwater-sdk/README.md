# Clearwater Payments Java SDK 4.1.2

Client library for the Clearwater Payment Network transfer API (v3).

```java
ClearwaterClient client = ClearwaterClient.builder()
        .baseUrl("https://api.clearwater-payments.example/v3")
        .clientId(System.getenv("CLEARWATER_CLIENT_ID"))
        .apiKey(System.getenv("CLEARWATER_API_KEY"))
        .build();
TransferResult result = client.submitTransfer(request);
```

Requests are signed with HMAC-SHA256 over the body and a timestamp. Retries apply only to
network errors and HTTP 502/503/504, with exponential back-off starting at 200 ms.

Vendored copy: do not edit. Upgrade by replacing the folder with a new release.
