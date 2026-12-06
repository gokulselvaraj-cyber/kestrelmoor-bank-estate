package com.kestrelmoor.payments.service;

import com.kestrelmoor.payments.api.dto.PaymentResponse;
import com.kestrelmoor.payments.repository.PaymentRepository;
import java.util.List;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
@Transactional(readOnly = true)
public class PaymentQueryService {

    private final PaymentRepository payments;

    public PaymentQueryService(PaymentRepository payments) {
        this.payments = payments;
    }

    public PaymentResponse get(UUID paymentId, String partyId) {
        return payments.findById(paymentId)
                .filter(p -> p.getPartyId().equals(partyId))
                .map(PaymentResponse::of)
                .orElseThrow(() -> new PaymentRefusedException("NOT_FOUND", "No payment " + paymentId));
    }

    public List<PaymentResponse> forAccount(String accountId) {
        return payments.findTop50ByAccountIdOrderByCreatedAtDesc(accountId).stream().map(PaymentResponse::of).toList();
    }
}
