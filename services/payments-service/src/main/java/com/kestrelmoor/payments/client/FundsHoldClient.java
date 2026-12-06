package com.kestrelmoor.payments.client;

import com.kestrelmoor.payments.config.PaymentsProperties;
import java.math.BigDecimal;
import java.time.Duration;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.stereotype.Component;
import org.springframework.web.client.HttpClientErrorException;
import org.springframework.web.client.RestClient;

/** Places and releases funds holds in accounts-service. */
@Component
public class FundsHoldClient {

    private static final String SOURCE = "payments-service";

    private final RestClient rest;

    public FundsHoldClient(PaymentsProperties props) {
        SimpleClientHttpRequestFactory f = new SimpleClientHttpRequestFactory();
        f.setConnectTimeout(Duration.ofMillis(props.accountsService().timeoutMs()));
        f.setReadTimeout(Duration.ofMillis(props.accountsService().timeoutMs()));
        this.rest = RestClient.builder().baseUrl(props.accountsService().baseUrl()).requestFactory(f).build();
    }

    public HoldResult place(String accountId, BigDecimal amount, String reference) {
        try {
            HoldBody body = rest.post()
                    .uri("/v1/accounts/{accountId}/holds", accountId)
                    .body(Map.of("amount", amount, "reference", reference, "sourceSystem", SOURCE))
                    .retrieve()
                    .body(HoldBody.class);
            return HoldResult.placed(body.holdId());
        } catch (HttpClientErrorException.Conflict e) {
            return HoldResult.refused("ACCOUNT_NOT_TRANSACTABLE");
        } catch (HttpClientErrorException.NotFound e) {
            return HoldResult.refused("ACCOUNT_NOT_FOUND");
        }
    }

    public void release(String accountId, UUID holdId) {
        rest.delete().uri("/v1/accounts/{accountId}/holds/{holdId}", accountId, holdId).retrieve().toBodilessEntity();
    }

    record HoldBody(UUID holdId, String accountId, BigDecimal amount) {
    }

    public record HoldResult(UUID holdId, String refusal) {

        static HoldResult placed(UUID id) {
            return new HoldResult(id, null);
        }

        static HoldResult refused(String reason) {
            return new HoldResult(null, reason);
        }

        public boolean ok() {
            return holdId != null;
        }
    }
}
