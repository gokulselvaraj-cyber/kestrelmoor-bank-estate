package com.kestrelmoor.accounts.domain;

import java.util.Arrays;

public enum ProductCode {
    CUR("Current Account", true),
    CPL("Current Plus", true),
    STU("Student Account", true),
    SAV("Easy Saver", false),
    ISA("Cash ISA", false),
    FIX("Fixed Saver 1 Year", false),
    BUS("Business Current", true),
    JNR("Junior Saver", false);

    private final String displayName;
    private final boolean current;

    ProductCode(String displayName, boolean current) {
        this.displayName = displayName;
        this.current = current;
    }

    public String displayName() {
        return displayName;
    }

    public boolean isCurrentAccount() {
        return current;
    }

    public boolean isSavings() {
        return !current;
    }

    public static ProductCode parse(String code) {
        return Arrays.stream(values())
                .filter(p -> p.name().equalsIgnoreCase(code))
                .findFirst()
                .orElseThrow(() -> new IllegalArgumentException("Unknown product code: " + code));
    }
}
