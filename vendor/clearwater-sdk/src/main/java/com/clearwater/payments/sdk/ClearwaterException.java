/*
 * Copyright 2024-2026 Clearwater Payment Network Ltd.
 * Licensed under the Apache License, Version 2.0. See LICENSE in the project root.
 */

package com.clearwater.payments.sdk;

/** Raised when Clearwater refuses a request or the request cannot be completed. */
public class ClearwaterException extends RuntimeException {

    private final int httpStatus;
    private final String reasonCode;

    public ClearwaterException(int httpStatus, String reasonCode, String message) {
        super(message);
        this.httpStatus = httpStatus;
        this.reasonCode = reasonCode;
    }

    public ClearwaterException(String message, Throwable cause) {
        super(message, cause);
        this.httpStatus = 0;
        this.reasonCode = "CW_NETWORK";
    }

    public int httpStatus() {
        return httpStatus;
    }

    public String reasonCode() {
        return reasonCode;
    }

    public boolean isRetryable() {
        return httpStatus == 0 || httpStatus == 502 || httpStatus == 503 || httpStatus == 504;
    }
}
