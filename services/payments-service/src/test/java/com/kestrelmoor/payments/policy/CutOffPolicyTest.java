package com.kestrelmoor.payments.policy;

import static org.assertj.core.api.Assertions.assertThat;

import java.time.LocalDate;
import org.junit.jupiter.api.Test;

class CutOffPolicyTest {

    @Test
    void christmasIsNotABusinessDay() {
        assertThat(CutOffPolicy.isBusinessDay(LocalDate.of(2026, 12, 25))).isFalse();
    }

    @Test
    void saturdayIsNotABusinessDay() {
        assertThat(CutOffPolicy.isBusinessDay(LocalDate.of(2026, 11, 21))).isFalse();
    }

    @Test
    void ordinaryThursdayIsABusinessDay() {
        assertThat(CutOffPolicy.isBusinessDay(LocalDate.of(2026, 11, 19))).isTrue();
    }
}
