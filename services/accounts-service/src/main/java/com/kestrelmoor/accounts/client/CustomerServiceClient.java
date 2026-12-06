package com.kestrelmoor.accounts.client;

import com.kestrelmoor.accounts.config.AccountsProperties;
import java.time.Duration;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientException;

/** Calls customer-service for the KYC status of a party before an account is opened. */
@Component
public class CustomerServiceClient {

    private static final Logger log = LoggerFactory.getLogger(CustomerServiceClient.class);

    private final RestClient rest;

    public CustomerServiceClient(AccountsProperties props) {
        SimpleClientHttpRequestFactory factory = new SimpleClientHttpRequestFactory();
        Duration timeout = Duration.ofMillis(props.customerService().timeoutMs());
        factory.setConnectTimeout(timeout);
        factory.setReadTimeout(timeout);
        this.rest = RestClient.builder()
                .baseUrl(props.customerService().baseUrl())
                .requestFactory(factory)
                .build();
    }

    public KycStatus kycStatus(String partyId) {
        try {
            KycResponse body = rest.get()
                    .uri("/v1/customers/{customerId}/kyc", partyId)
                    .retrieve()
                    .body(KycResponse.class);
            return body == null ? KycStatus.UNKNOWN : body.status();
        } catch (RestClientException e) {
            log.warn("KYC lookup failed for party {}: {}", partyId, e.getMessage());
            return KycStatus.UNKNOWN;
        }
    }

    public record KycResponse(String customerId, KycStatus status, String checkedAt) {
    }

    public enum KycStatus {
        PASSED,
        REFERRED,
        FAILED,
        UNKNOWN
    }
}
