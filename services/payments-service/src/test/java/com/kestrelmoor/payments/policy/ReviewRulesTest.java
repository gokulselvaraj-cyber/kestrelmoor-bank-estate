package com.kestrelmoor.payments.policy;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import com.kestrelmoor.payments.config.PaymentsProperties;
import com.kestrelmoor.payments.domain.Payee;
import java.math.BigDecimal;
import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;
import org.junit.jupiter.api.Test;

class ReviewRulesTest {

    private final Clock clock = Clock.fixed(Instant.parse("2026-11-20T10:00:00Z"), ZoneOffset.UTC);
    private final PaymentsProperties props = new PaymentsProperties(
            new PaymentsProperties.Review(new BigDecimal("1000"), new BigDecimal("5000"), 1),
            "22:00", 10, null, null, null, null, null);
    private final ReviewRules rules = new ReviewRules(props, clock);

    private Payee payee(Instant created, String cop) {
        Payee p = mock(Payee.class);
        when(p.getCreatedAt()).thenReturn(created);
        when(p.getConfirmationOfPayee()).thenReturn(cop);
        return p;
    }

    @Test
    void largePaymentsAreAlwaysReviewed() {
        Payee old = payee(Instant.parse("2025-01-01T00:00:00Z"), "MATCH");
        assertThat(rules.reviewReason(old, new BigDecimal("5000.00"), "GBP")).contains("R1_LARGE");
    }

    @Test
    void newPayeeOverThresholdIsReviewed() {
        Payee fresh = payee(Instant.parse("2026-11-20T08:00:00Z"), "MATCH");
        assertThat(rules.reviewReason(fresh, new BigDecimal("1000.01"), "GBP")).contains("R2_NEW_PAYEE");
    }

    @Test
    void newPayeeAtThresholdGoesStraightThrough() {
        Payee fresh = payee(Instant.parse("2026-11-20T08:00:00Z"), "MATCH");
        assertThat(rules.reviewReason(fresh, new BigDecimal("1000.00"), "GBP")).isEmpty();
    }

    @Test
    void copNoMatchIsReviewed() {
        Payee old = payee(Instant.parse("2025-01-01T00:00:00Z"), "NO_MATCH");
        assertThat(rules.reviewReason(old, new BigDecimal("10.00"), "GBP")).contains("R3_COP_NO_MATCH");
    }
}
