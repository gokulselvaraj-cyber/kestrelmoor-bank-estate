package com.kestrelmoor.accounts.domain;

import static org.assertj.core.api.Assertions.assertThat;

import java.time.LocalDate;
import org.junit.jupiter.api.Test;

class FrequencyTest {

    @Test
    void monthlyOnThe31stFallsBackInFebruary() {
        assertThat(Frequency.MONTHLY.next(LocalDate.of(2027, 1, 31), 31)).isEqualTo(LocalDate.of(2027, 2, 28));
    }

    @Test
    void monthlyReturnsToTheAnchorDayAfterAShortMonth() {
        assertThat(Frequency.MONTHLY.next(LocalDate.of(2027, 2, 28), 31)).isEqualTo(LocalDate.of(2027, 3, 31));
    }

    @Test
    void weeklyAddsSevenDays() {
        assertThat(Frequency.WEEKLY.next(LocalDate.of(2026, 12, 28), 28)).isEqualTo(LocalDate.of(2027, 1, 4));
    }

    @Test
    void annualOnLeapDay() {
        assertThat(Frequency.ANNUAL.next(LocalDate.of(2028, 2, 29), 29)).isEqualTo(LocalDate.of(2029, 2, 28));
    }
}
