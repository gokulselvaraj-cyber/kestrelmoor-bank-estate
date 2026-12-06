/*
 * Copyright 2024-2026 Clearwater Payment Network Ltd.
 * Licensed under the Apache License, Version 2.0. See LICENSE in the project root.
 */

package com.clearwater.payments.sdk.internal;

import com.clearwater.payments.sdk.ClearwaterException;
import java.time.Duration;
import java.util.function.Supplier;

public final class RetryPolicy {

    private final int maxRetries;
    private final Duration firstDelay;

    public RetryPolicy(int maxRetries, Duration firstDelay) {
        this.maxRetries = Math.max(0, maxRetries);
        this.firstDelay = firstDelay;
    }

    public <T> T run(Supplier<T> call) {
        ClearwaterException last = null;
        for (int attempt = 0; attempt <= maxRetries; attempt++) {
            try {
                return call.get();
            } catch (ClearwaterException e) {
                if (!e.isRetryable()) {
                    throw e;
                }
                last = e;
                sleep(firstDelay.multipliedBy(1L << attempt));
            }
        }
        throw last;
    }

    private static void sleep(Duration d) {
        try {
            Thread.sleep(d.toMillis());
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
        }
    }
}
