package com.kestrelmoor.payments.policy;

import com.kestrelmoor.payments.config.PaymentsProperties;
import java.time.Clock;
import java.time.DayOfWeek;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.util.Set;
import org.springframework.stereotype.Component;

/** Payments received after the cut-off, or on a weekend or bank holiday, take the next business day's value date. */
@Component
public class CutOffPolicy {

    private static final Set<LocalDate> BANK_HOLIDAYS = Set.of(
            LocalDate.of(2026, 12, 25), LocalDate.of(2026, 12, 28),
            LocalDate.of(2027, 1, 1), LocalDate.of(2027, 3, 26), LocalDate.of(2027, 3, 29),
            LocalDate.of(2027, 5, 3), LocalDate.of(2027, 5, 31), LocalDate.of(2027, 8, 30),
            LocalDate.of(2027, 12, 27), LocalDate.of(2027, 12, 28));

    private final LocalTime cutOff;
    private final Clock clock;

    public CutOffPolicy(PaymentsProperties props, Clock clock) {
        this.cutOff = LocalTime.parse(props.cutOff());
        this.clock = clock;
    }

    public LocalDate valueDate() {
        LocalDateTime now = LocalDateTime.now(clock);
        LocalDate date = now.toLocalTime().isBefore(cutOff) ? now.toLocalDate() : now.toLocalDate().plusDays(1);
        while (!isBusinessDay(date)) {
            date = date.plusDays(1);
        }
        return date;
    }

    static boolean isBusinessDay(LocalDate date) {
        DayOfWeek d = date.getDayOfWeek();
        return d != DayOfWeek.SATURDAY && d != DayOfWeek.SUNDAY && !BANK_HOLIDAYS.contains(date);
    }
}
