package com.kestrelmoor.payments.policy;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import com.kestrelmoor.payments.config.PaymentsProperties;
import com.kestrelmoor.payments.repository.PaymentRepository;
import java.math.BigDecimal;
import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.UUID;
import org.junit.jupiter.api.Test;

class DuplicatePaymentGuardTest {

    private final PaymentRepository repo = mock(PaymentRepository.class);
    private final Clock clock = Clock.fixed(Instant.parse("2026-11-20T10:00:00Z"), ZoneOffset.UTC);
    private final PaymentsProperties props = new PaymentsProperties(null, "22:00", 10, null, null, null, null, null);
    private final DuplicatePaymentGuard guard = new DuplicatePaymentGuard(repo, clock, props);
    private final UUID payee = UUID.fromString("00000000-0000-4000-8000-000000000001");

    @Test
    void flagsTheSameAmountInsideTheWindow() {
        when(repo.countSimilarSince(eq(payee), eq(new BigDecimal("50.00")), any())).thenReturn(1L);
        assertThat(guard.looksDuplicate(payee, new BigDecimal("50.00"), false)).isTrue();
    }

    @Test
    void confirmedDuplicatesGoThrough() {
        when(repo.countSimilarSince(eq(payee), eq(new BigDecimal("50.00")), any())).thenReturn(1L);
        assertThat(guard.looksDuplicate(payee, new BigDecimal("50.00"), true)).isFalse();
    }

    @Test
    void windowStartsTenMinutesAgo() {
        when(repo.countSimilarSince(payee, BigDecimal.ONE, Instant.parse("2026-11-20T09:50:00Z"))).thenReturn(0L);
        assertThat(guard.looksDuplicate(payee, BigDecimal.ONE, false)).isFalse();
    }
}
