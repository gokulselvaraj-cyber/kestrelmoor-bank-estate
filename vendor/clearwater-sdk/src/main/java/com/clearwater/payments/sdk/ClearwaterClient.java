/*
 * Copyright 2024-2026 Clearwater Payment Network Ltd.
 * Licensed under the Apache License, Version 2.0. See LICENSE in the project root.
 */

package com.clearwater.payments.sdk;

import com.clearwater.payments.sdk.internal.HttpTransport;
import com.clearwater.payments.sdk.internal.JsonCodec;
import com.clearwater.payments.sdk.internal.RequestSigner;
import com.clearwater.payments.sdk.internal.RetryPolicy;
import com.clearwater.payments.sdk.model.TransferRequest;
import com.clearwater.payments.sdk.model.TransferResult;
import java.time.Duration;
import java.util.Map;
import java.util.Objects;

/** Thread-safe client for the Clearwater transfer API. Create one per application and reuse it. */
public final class ClearwaterClient implements AutoCloseable {

    private final HttpTransport transport;
    private final RequestSigner signer;
    private final RetryPolicy retry;
    private final String baseUrl;
    private final String clientId;

    private ClearwaterClient(Builder b) {
        this.baseUrl = stripSlash(Objects.requireNonNull(b.baseUrl, "baseUrl"));
        this.clientId = Objects.requireNonNull(b.clientId, "clientId");
        this.signer = new RequestSigner(Objects.requireNonNull(b.apiKey, "apiKey"));
        this.transport = new HttpTransport(b.timeout);
        this.retry = new RetryPolicy(b.maxRetries, Duration.ofMillis(200));
    }

    public static Builder builder() {
        return new Builder();
    }

    public TransferResult submitTransfer(TransferRequest request) {
        String body = JsonCodec.encode(request.toMap());
        Map<String, Object> response = retry.run(() -> {
            long ts = System.currentTimeMillis() / 1000;
            Map<String, String> headers = Map.of(
                    "X-CW-Client", clientId,
                    "X-CW-Timestamp", Long.toString(ts),
                    "X-CW-Signature", signer.sign(ts, body),
                    "Idempotency-Key", request.endToEndId());
            return JsonCodec.decode(transport.post(baseUrl + "/transfers", headers, body));
        });
        return TransferResult.fromMap(response);
    }

    public TransferResult getTransfer(String transferId) {
        Map<String, Object> response = retry.run(() -> {
            long ts = System.currentTimeMillis() / 1000;
            Map<String, String> headers = Map.of(
                    "X-CW-Client", clientId,
                    "X-CW-Timestamp", Long.toString(ts),
                    "X-CW-Signature", signer.sign(ts, ""));
            return JsonCodec.decode(transport.get(baseUrl + "/transfers/" + transferId, headers));
        });
        return TransferResult.fromMap(response);
    }

    @Override
    public void close() {
        transport.close();
    }

    private static String stripSlash(String url) {
        return url.endsWith("/") ? url.substring(0, url.length() - 1) : url;
    }

    public static final class Builder {
        private String baseUrl;
        private String clientId;
        private String apiKey;
        private Duration timeout = Duration.ofSeconds(10);
        private int maxRetries = 2;

        private Builder() {
        }

        public Builder baseUrl(String baseUrl) {
            this.baseUrl = baseUrl;
            return this;
        }

        public Builder clientId(String clientId) {
            this.clientId = clientId;
            return this;
        }

        public Builder apiKey(String apiKey) {
            this.apiKey = apiKey;
            return this;
        }

        public Builder timeout(Duration timeout) {
            this.timeout = timeout;
            return this;
        }

        public Builder maxRetries(int maxRetries) {
            this.maxRetries = maxRetries;
            return this;
        }

        public ClearwaterClient build() {
            return new ClearwaterClient(this);
        }
    }
}
