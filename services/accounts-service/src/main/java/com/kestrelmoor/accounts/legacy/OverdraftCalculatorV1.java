package com.kestrelmoor.accounts.legacy;

import java.math.BigDecimal;
import java.math.RoundingMode;

/**
 * Overdraft interest as charged before the 2024 pricing review (EAR 39.9% on arranged overdrafts).
 * Kept for reference while the pricing team checks old complaints.
 */
public final class OverdraftCalculatorV1 {

    private static final BigDecimal EAR_PERCENT = new BigDecimal("39.90");
    private static final BigDecimal BUFFER = new BigDecimal("50.00");

    private OverdraftCalculatorV1() {
    }

    public static BigDecimal dailyCharge(BigDecimal overdrawnBy) {
        if (overdrawnBy.compareTo(BUFFER) <= 0) {
            return BigDecimal.ZERO;
        }
        BigDecimal chargeable = overdrawnBy.subtract(BUFFER);
        return chargeable.multiply(EAR_PERCENT)
                .divide(BigDecimal.valueOf(36500), 2, RoundingMode.HALF_UP);
    }

    public static BigDecimal monthlyCap() {
        return new BigDecimal("35.00");
    }
}
