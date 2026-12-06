package com.kestrelmoor.payments.policy;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import com.kestrelmoor.payments.repository.PaymentRepository;
import java.math.BigDecimal;
import java.time.Clock;
import java.time.Instant;
import java.time.ZoneId;
import org.junit.jupiter.api.Test;

class PaymentLimitPolicyTest {

    private final PaymentRepository repo = mock(PaymentRepository.class);
    private final Clock clock = Clock.fixed(Instant.parse("2026-11-20T10:00:00Z"), ZoneId.of("Europe/London"));
    private final PaymentLimitPolicy policy =
            new PaymentLimitPolicy(repo, clock, new BigDecimal("25000"), new BigDecimal("25000"));

    @Test
    void allowsUpToTheDailyLimit() {
        when(repo.sentSince(eq("KMC-00000001"), any())).thenReturn(new BigDecimal("24000.00"));
        assertThat(policy.check("KMC-00000001", new BigDecimal("1000.00")).allowed()).isTrue();
    }

    @Test
    void refusesOverTheDailyLimit() {
        when(repo.sentSince(eq("KMC-00000001"), any())).thenReturn(new BigDecimal("24000.00"));
        var d = policy.check("KMC-00000001", new BigDecimal("1000.01"));
        assertThat(d.allowed()).isFalse();
        assertThat(d.reason()).isEqualTo("DAILY_LIMIT");
        assertThat(d.remaining()).isEqualByComparingTo("1000.00");
    }
}
