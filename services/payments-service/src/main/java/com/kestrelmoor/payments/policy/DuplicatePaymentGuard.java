package com.kestrelmoor.payments.policy;

import com.kestrelmoor.payments.config.PaymentsProperties;
import com.kestrelmoor.payments.repository.PaymentRepository;
import java.math.BigDecimal;
import java.time.Clock;
import java.time.Duration;
import java.util.UUID;
import org.springframework.stereotype.Component;

/** Refuses the same amount to the same payee twice inside the duplicate window, unless the caller confirms. */
@Component
public class DuplicatePaymentGuard {

    private final PaymentRepository payments;
    private final Clock clock;
    private final Duration window;

    public DuplicatePaymentGuard(PaymentRepository payments, Clock clock, PaymentsProperties props) {
        this.payments = payments;
        this.clock = clock;
        this.window = Duration.ofMinutes(props.duplicateWindowMinutes());
    }

    public boolean looksDuplicate(UUID payeeId, BigDecimal amount, boolean confirmed) {
        if (confirmed) {
            return false;
        }
        return payments.countSimilarSince(payeeId, amount, clock.instant().minus(window)) > 0;
    }
}
