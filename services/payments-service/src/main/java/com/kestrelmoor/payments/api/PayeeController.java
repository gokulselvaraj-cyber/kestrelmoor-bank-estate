package com.kestrelmoor.payments.api;

import com.kestrelmoor.payments.repository.PayeeRepository;
import java.util.List;
import java.util.UUID;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

/** Payees the signed-in customer has set up. Payees are added in branch or by phone, not online. */
@RestController
public class PayeeController {

    private final PayeeRepository payees;

    public PayeeController(PayeeRepository payees) {
        this.payees = payees;
    }

    @GetMapping("/v1/payees")
    public List<PayeeView> mine(@AuthenticationPrincipal Jwt jwt) {
        return payees.findByPartyIdOrderByNameAsc(jwt.getClaimAsString("party_id")).stream()
                .map(p -> new PayeeView(p.getPayeeId(), p.getName(), p.getSortCode(), p.getAccountNumber()))
                .toList();
    }

    public record PayeeView(UUID payeeId, String name, String sortCode, String accountNumber) {
    }
}
