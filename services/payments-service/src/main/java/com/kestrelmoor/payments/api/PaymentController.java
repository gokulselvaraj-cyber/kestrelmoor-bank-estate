package com.kestrelmoor.payments.api;

import com.kestrelmoor.payments.api.dto.CreatePaymentRequest;
import com.kestrelmoor.payments.api.dto.PaymentResponse;
import com.kestrelmoor.payments.service.PaymentQueryService;
import com.kestrelmoor.payments.service.PaymentRefusedException;
import com.kestrelmoor.payments.service.PaymentService;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/v1/payments")
public class PaymentController {

    private final PaymentService payments;
    private final PaymentQueryService queries;

    public PaymentController(PaymentService payments, PaymentQueryService queries) {
        this.payments = payments;
        this.queries = queries;
    }

    /** Standing orders are paid by accounts-service with its own token, on behalf of the account's owner. */
    private static final String STANDING_ORDER_CLIENT = "accounts-service";

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public PaymentResponse create(@AuthenticationPrincipal Jwt jwt,
                                  @RequestHeader(value = "X-On-Behalf-Of", required = false) String onBehalfOf,
                                  @Valid @RequestBody CreatePaymentRequest request) {
        String partyId = jwt.getClaimAsString("party_id");
        if (partyId == null && onBehalfOf != null && STANDING_ORDER_CLIENT.equals(jwt.getClaimAsString("azp"))) {
            partyId = onBehalfOf;
        }
        if (partyId == null) {
            throw new PaymentRefusedException("NO_PARTY", "Token does not name a customer");
        }
        return payments.create(partyId, request);
    }

    @GetMapping("/{paymentId}")
    public PaymentResponse get(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID paymentId) {
        return queries.get(paymentId, jwt.getClaimAsString("party_id"));
    }

    @GetMapping
    public List<PaymentResponse> forAccount(@RequestParam String accountId) {
        return queries.forAccount(accountId);
    }
}
