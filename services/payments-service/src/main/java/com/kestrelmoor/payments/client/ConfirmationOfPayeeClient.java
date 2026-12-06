package com.kestrelmoor.payments.client;

import java.time.Duration;
import java.util.Map;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestClientException;
import org.springframework.web.client.RestClient;

/**
 * Confirmation of Payee through Clearwater's name-check service. Results: MATCH, CLOSE_MATCH, NO_MATCH,
 * UNAVAILABLE. A NO_MATCH payee always goes to review (ReviewRules R3).
 */
@Component
public class ConfirmationOfPayeeClient {

    private final RestClient rest;

    public ConfirmationOfPayeeClient(@Value("${payments.cop.base-url:https://cop.clearwater-payments.example/v1}") String baseUrl) {
        SimpleClientHttpRequestFactory f = new SimpleClientHttpRequestFactory();
        f.setConnectTimeout(Duration.ofSeconds(2));
        f.setReadTimeout(Duration.ofSeconds(3));
        this.rest = RestClient.builder().baseUrl(baseUrl).requestFactory(f).build();
    }

    public String check(String name, String sortCode, String accountNumber, boolean business) {
        try {
            Map<?, ?> body = rest.post()
                    .uri("/match")
                    .body(Map.of("name", name, "sortCode", sortCode.replace("-", ""), "accountNumber", accountNumber,
                            "accountType", business ? "BUSINESS" : "PERSONAL"))
                    .retrieve()
                    .body(Map.class);
            return body == null ? "UNAVAILABLE" : String.valueOf(body.get("result"));
        } catch (RestClientException e) {
            return "UNAVAILABLE";
        }
    }
}
