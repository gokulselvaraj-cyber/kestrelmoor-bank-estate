package com.kestrelmoor.payments.policy;

import static org.assertj.core.api.Assertions.assertThat;

import com.kestrelmoor.payments.config.PaymentsProperties;
import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import org.junit.jupiter.api.Test;

class CutOffValueDateTest {

    private static final ZoneId LONDON = ZoneId.of("Europe/London");
    private final PaymentsProperties props = new PaymentsProperties(null, "22:00", 10, null, null, null, null, null);

    private LocalDate valueDateAt(String instant) {
        return new CutOffPolicy(props, Clock.fixed(Instant.parse(instant), LONDON)).valueDate();
    }

    @Test
    void beforeCutOffIsToday() {
        assertThat(valueDateAt("2026-11-19T21:59:00Z")).isEqualTo(LocalDate.of(2026, 11, 19));
    }

    @Test
    void afterCutOffIsTomorrow() {
        assertThat(valueDateAt("2026-11-19T22:01:00Z")).isEqualTo(LocalDate.of(2026, 11, 20));
    }

    @Test
    void fridayEveningGoesToMonday() {
        assertThat(valueDateAt("2026-11-20T22:30:00Z")).isEqualTo(LocalDate.of(2026, 11, 23));
    }

    @Test
    void christmasEveEveningSkipsTheBankHolidays() {
        assertThat(valueDateAt("2026-12-24T22:30:00Z")).isEqualTo(LocalDate.of(2026, 12, 29));
    }
}
