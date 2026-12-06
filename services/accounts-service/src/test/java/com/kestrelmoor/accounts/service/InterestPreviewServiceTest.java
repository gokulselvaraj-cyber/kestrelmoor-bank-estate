package com.kestrelmoor.accounts.service;

import static org.assertj.core.api.Assertions.assertThat;

import java.math.BigDecimal;
import java.math.RoundingMode;
import org.junit.jupiter.api.Test;

class InterestPreviewServiceTest {

    @Test
    void dailyInterestOnTenThousandAtThreePointTwo() {
        BigDecimal daily = InterestPreviewService.dailyInterest(new BigDecimal("10000.00"), new BigDecimal("3.200"));
        assertThat(daily.setScale(4, RoundingMode.HALF_EVEN)).isEqualByComparingTo("0.8889");
    }

    @Test
    void noInterestOnOverdrawnBalance() {
        assertThat(InterestPreviewService.dailyInterest(new BigDecimal("-50.00"), new BigDecimal("3.200")))
                .isEqualByComparingTo("0");
    }
}
