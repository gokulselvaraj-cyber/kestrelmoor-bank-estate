package com.kestrelmoor.payments.api.dto;

import com.kestrelmoor.payments.domain.Payment;
import com.kestrelmoor.payments.domain.PaymentStatus;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

public record PaymentResponse(UUID paymentId, String accountId, UUID payeeId, BigDecimal amount, String currency,
                              String reference, PaymentStatus status, String reasonCode, LocalDate valueDate,
                              Instant createdAt) {

    public static PaymentResponse of(Payment p) {
        return new PaymentResponse(p.getPaymentId(), p.getAccountId(), p.getPayeeId(), p.getAmount(), p.getCurrency(),
                p.getReference(), p.getStatus(), p.getReasonCode(), p.getValueDate(), p.getCreatedAt());
    }
}
