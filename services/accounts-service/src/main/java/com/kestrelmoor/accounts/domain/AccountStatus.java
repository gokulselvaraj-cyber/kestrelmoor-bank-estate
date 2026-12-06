package com.kestrelmoor.accounts.domain;

public enum AccountStatus {
    PENDING,
    ACTIVE,
    DORMANT,
    BLOCKED,
    CLOSED;

    public boolean canTransact() {
        return this == ACTIVE;
    }

    public boolean canPlaceHold() {
        return this == ACTIVE || this == DORMANT;
    }
}
