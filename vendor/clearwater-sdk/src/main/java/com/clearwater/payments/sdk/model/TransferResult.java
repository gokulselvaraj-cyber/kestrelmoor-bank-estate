/*
 * Copyright 2024-2026 Clearwater Payment Network Ltd.
 * Licensed under the Apache License, Version 2.0. See LICENSE in the project root.
 */

package com.clearwater.payments.sdk.model;

import java.util.Map;

public final class TransferResult {

    private final String transferId;
    private final TransferStatus status;
    private final String reasonCode;

    public TransferResult(String transferId, TransferStatus status, String reasonCode) {
        this.transferId = transferId;
        this.status = status;
        this.reasonCode = reasonCode;
    }

    public static TransferResult rejected(String reasonCode) {
        return new TransferResult(null, TransferStatus.REJECTED, reasonCode);
    }

    public static TransferResult fromMap(Map<String, Object> m) {
        return new TransferResult((String) m.get("transferId"), TransferStatus.parse((String) m.get("status")),
                (String) m.get("reasonCode"));
    }

    public boolean isAccepted() {
        return status == TransferStatus.ACCEPTED || status == TransferStatus.PENDING;
    }

    public String transferId() {
        return transferId;
    }

    public TransferStatus status() {
        return status;
    }

    public String reasonCode() {
        return reasonCode;
    }
}
