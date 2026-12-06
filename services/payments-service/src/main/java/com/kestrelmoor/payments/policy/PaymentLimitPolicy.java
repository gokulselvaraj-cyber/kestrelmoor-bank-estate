package com.kestrelmoor.payments.policy;

import com.kestrelmoor.payments.repository.PaymentRepository;
import java.math.BigDecimal;
import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

/**
 * Daily and single-payment limits for outbound payments, per party, per calendar day (UK time).
 */
@Component
public class PaymentLimitPolicy {

    private final PaymentRepository payments;
    private final Clock clock;
    private final BigDecimal dailyLimit;
    private final BigDecimal singleLimit;

    public PaymentLimitPolicy(PaymentRepository payments, Clock clock,
                              @Value("${payments.limits.daily-gbp:25000}") BigDecimal dailyLimit,
                              @Value("${payments.limits.single-gbp:25000}") BigDecimal singleLimit) {
        this.payments = payments;
        this.clock = clock;
        this.dailyLimit = dailyLimit;
        this.singleLimit = singleLimit;
    }

    public LimitDecision check(String partyId, BigDecimal amountGbp) {
        if (amountGbp.compareTo(singleLimit) > 0) {
            return LimitDecision.refuse("SINGLE_LIMIT", singleLimit);
        }
        ZoneId zone = clock.getZone();
        Instant startOfDay = LocalDate.now(clock).atStartOfDay(zone).toInstant();
        BigDecimal sentToday = payments.sentSince(partyId, startOfDay);
        if (sentToday.add(amountGbp).compareTo(dailyLimit) > 0) {
            return LimitDecision.refuse("DAILY_LIMIT", dailyLimit.subtract(sentToday).max(BigDecimal.ZERO));
        }
        return LimitDecision.allow(dailyLimit.subtract(sentToday).subtract(amountGbp));
    }

    public BigDecimal dailyLimit() {
        return dailyLimit;
    }

    public record LimitDecision(boolean allowed, String reason, BigDecimal remaining) {

        static LimitDecision allow(BigDecimal remaining) {
            return new LimitDecision(true, null, remaining);
        }

        static LimitDecision refuse(String reason, BigDecimal remaining) {
            return new LimitDecision(false, reason, remaining);
        }
    }
}
