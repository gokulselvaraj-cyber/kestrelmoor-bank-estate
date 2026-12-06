package com.kestrelmoor.accounts.client;

import java.math.BigDecimal;
import java.util.Map;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import org.springframework.web.client.HttpClientErrorException;
import org.springframework.web.client.RestClient;

/**
 * Submits standing-order payments to payments-service with the service's own client-credentials token, so
 * standing orders go through the same limits and review rules as payments made in the app.
 */
@Component
public class PaymentsClient {

    private final RestClient rest;

    public PaymentsClient(@Value("${accounts.payments-service.base-url:http://localhost:8084}") String baseUrl,
                          ServiceTokenProvider tokens) {
        this.rest = RestClient.builder()
                .baseUrl(baseUrl)
                .requestInterceptor((req, body, exec) -> {
                    req.getHeaders().setBearerAuth(tokens.token());
                    return exec.execute(req, body);
                })
                .build();
    }

    public Result pay(String accountId, String partyId, UUID payeeId, BigDecimal amount, String reference,
                      String idempotencyKey) {
        try {
            Map<?, ?> body = rest.post()
                    .uri("/v1/payments")
                    .header("X-On-Behalf-Of", partyId)
                    .body(Map.of("accountId", accountId, "payeeId", payeeId, "amount", amount, "currency", "GBP",
                            "reference", reference, "idempotencyKey", idempotencyKey, "confirmedDuplicate", true))
                    .retrieve()
                    .body(Map.class);
            return new Result(UUID.fromString(String.valueOf(body.get("paymentId"))), String.valueOf(body.get("status")));
        } catch (HttpClientErrorException e) {
            return new Result(null, "REFUSED_" + e.getStatusCode().value());
        }
    }

    public record Result(UUID paymentId, String status) {

        public boolean ok() {
            return paymentId != null && !"REJECTED".equals(status) && !"FAILED".equals(status);
        }
    }
}
