package com.kestrelmoor.accounts.domain;

import java.time.LocalDate;

public enum Frequency {
    WEEKLY,
    MONTHLY,
    QUARTERLY,
    ANNUAL;

    /** Next date after {@code from}. Monthly orders keep the first payment's day, clamped to the month's end. */
    public LocalDate next(LocalDate from, int anchorDay) {
        return switch (this) {
            case WEEKLY -> from.plusWeeks(1);
            case MONTHLY -> clamp(from.plusMonths(1), anchorDay);
            case QUARTERLY -> clamp(from.plusMonths(3), anchorDay);
            case ANNUAL -> clamp(from.plusYears(1), anchorDay);
        };
    }

    private static LocalDate clamp(LocalDate d, int anchorDay) {
        return d.withDayOfMonth(Math.min(anchorDay, d.lengthOfMonth()));
    }
}
