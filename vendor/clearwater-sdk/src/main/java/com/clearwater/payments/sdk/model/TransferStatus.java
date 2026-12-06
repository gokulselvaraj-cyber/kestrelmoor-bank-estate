/*
 * Copyright 2024-2026 Clearwater Payment Network Ltd.
 * Licensed under the Apache License, Version 2.0. See LICENSE in the project root.
 */

package com.clearwater.payments.sdk.model;

public enum TransferStatus {
    ACCEPTED,
    PENDING,
    REJECTED,
    RETURNED;

    public static TransferStatus parse(String s) {
        return s == null ? PENDING : valueOf(s.toUpperCase());
    }
}
