package com.kestrelmoor.accounts.client;

import java.time.Instant;
import java.util.Map;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Component;
import org.springframework.util.LinkedMultiValueMap;
import org.springframework.web.client.RestClient;

/** Client-credentials token for service-to-service calls, cached until one minute before it expires. */
@Component
public class ServiceTokenProvider {

    private final RestClient rest;
    private final String clientId;
    private final String clientSecret;
    private String token;
    private Instant expiresAt = Instant.EPOCH;

    public ServiceTokenProvider(@Value("${OIDC_ISSUER:https://login.kestrelmoor.internal/realms/retail}") String issuer,
                                @Value("${SERVICE_CLIENT_ID:accounts-service}") String clientId,
                                @Value("${SERVICE_CLIENT_SECRET:}") String clientSecret) {
        this.rest = RestClient.builder().baseUrl(issuer + "/protocol/openid-connect/token").build();
        this.clientId = clientId;
        this.clientSecret = clientSecret;
    }

    public synchronized String token() {
        if (token != null && Instant.now().isBefore(expiresAt.minusSeconds(60))) {
            return token;
        }
        LinkedMultiValueMap<String, String> form = new LinkedMultiValueMap<>();
        form.add("grant_type", "client_credentials");
        form.add("client_id", clientId);
        form.add("client_secret", clientSecret);
        form.add("scope", "payments.write");
        Map<?, ?> body = rest.post().contentType(MediaType.APPLICATION_FORM_URLENCODED).body(form)
                .retrieve().body(Map.class);
        token = String.valueOf(body.get("access_token"));
        expiresAt = Instant.now().plusSeconds(((Number) body.get("expires_in")).longValue());
        return token;
    }
}
