/*
 * Copyright 2024-2026 Clearwater Payment Network Ltd.
 * Licensed under the Apache License, Version 2.0. See LICENSE in the project root.
 */

package com.clearwater.payments.sdk.model;

import java.util.LinkedHashMap;
import java.util.Map;
import java.util.Objects;

public final class TransferRequest {

    private final String debtorSortCode;
    private final String debtorAccount;
    private final String creditorSortCode;
    private final String creditorAccount;
    private final String creditorName;
    private final long amountMinor;
    private final String currency;
    private final String reference;
    private final String endToEndId;

    private TransferRequest(Builder b) {
        this.debtorSortCode = requireDigits(b.debtorSortCode, 6, "debtorSortCode");
        this.debtorAccount = requireDigits(b.debtorAccount, 8, "debtorAccount");
        this.creditorSortCode = requireDigits(b.creditorSortCode, 6, "creditorSortCode");
        this.creditorAccount = requireDigits(b.creditorAccount, 8, "creditorAccount");
        this.creditorName = Objects.requireNonNull(b.creditorName, "creditorName");
        if (b.amountMinor <= 0) {
            throw new IllegalArgumentException("amountMinor must be positive");
        }
        this.amountMinor = b.amountMinor;
        this.currency = b.currency == null ? "GBP" : b.currency;
        this.reference = b.reference == null ? "" : b.reference;
        this.endToEndId = Objects.requireNonNull(b.endToEndId, "endToEndId");
    }

    private static String requireDigits(String value, int length, String name) {
        if (value == null || value.length() != length || !value.chars().allMatch(Character::isDigit)) {
            throw new IllegalArgumentException(name + " must be " + length + " digits");
        }
        return value;
    }

    public static Builder builder() {
        return new Builder();
    }

    public String endToEndId() {
        return endToEndId;
    }

    public Map<String, Object> toMap() {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("debtor", Map.of("sortCode", debtorSortCode, "account", debtorAccount));
        m.put("creditor", Map.of("sortCode", creditorSortCode, "account", creditorAccount, "name", creditorName));
        m.put("amountMinor", amountMinor);
        m.put("currency", currency);
        m.put("reference", reference);
        m.put("endToEndId", endToEndId);
        return m;
    }

    public static final class Builder {
        private String debtorSortCode;
        private String debtorAccount;
        private String creditorSortCode;
        private String creditorAccount;
        private String creditorName;
        private long amountMinor;
        private String currency;
        private String reference;
        private String endToEndId;

        public Builder debtorSortCode(String v) {
            debtorSortCode = v;
            return this;
        }

        public Builder debtorAccount(String v) {
            debtorAccount = v;
            return this;
        }

        public Builder creditorSortCode(String v) {
            creditorSortCode = v;
            return this;
        }

        public Builder creditorAccount(String v) {
            creditorAccount = v;
            return this;
        }

        public Builder creditorName(String v) {
            creditorName = v;
            return this;
        }

        public Builder amountMinor(long v) {
            amountMinor = v;
            return this;
        }

        public Builder currency(String v) {
            currency = v;
            return this;
        }

        public Builder reference(String v) {
            reference = v;
            return this;
        }

        public Builder endToEndId(String v) {
            endToEndId = v;
            return this;
        }

        public TransferRequest build() {
            return new TransferRequest(this);
        }
    }
}
