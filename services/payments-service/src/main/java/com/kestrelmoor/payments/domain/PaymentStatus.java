package com.kestrelmoor.payments.domain;

public enum PaymentStatus {
    RECEIVED,
    REVIEW,
    PENDING,
    SETTLED,
    REJECTED,
    FAILED;

    public boolean isFinal() {
        return this == SETTLED || this == REJECTED || this == FAILED;
    }
}
