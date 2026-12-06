/*
 * Copyright 2024-2026 Clearwater Payment Network Ltd.
 * Licensed under the Apache License, Version 2.0. See LICENSE in the project root.
 */

package com.clearwater.payments.sdk.internal;

import com.clearwater.payments.sdk.ClearwaterException;
import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.util.Map;

public final class HttpTransport {

    private final HttpClient http;
    private final Duration timeout;

    public HttpTransport(Duration timeout) {
        this.timeout = timeout;
        this.http = HttpClient.newBuilder().connectTimeout(timeout).version(HttpClient.Version.HTTP_2).build();
    }

    public String post(String url, Map<String, String> headers, String body) {
        HttpRequest.Builder b = HttpRequest.newBuilder(URI.create(url))
                .timeout(timeout)
                .header("Content-Type", "application/json")
                .POST(HttpRequest.BodyPublishers.ofString(body));
        headers.forEach(b::header);
        return send(b.build());
    }

    public String get(String url, Map<String, String> headers) {
        HttpRequest.Builder b = HttpRequest.newBuilder(URI.create(url)).timeout(timeout).GET();
        headers.forEach(b::header);
        return send(b.build());
    }

    private String send(HttpRequest request) {
        try {
            HttpResponse<String> r = http.send(request, HttpResponse.BodyHandlers.ofString());
            if (r.statusCode() >= 400) {
                String reason = JsonCodec.field(r.body(), "reasonCode");
                throw new ClearwaterException(r.statusCode(), reason == null ? "CW_HTTP_" + r.statusCode() : reason,
                        "Clearwater returned " + r.statusCode());
            }
            return r.body();
        } catch (IOException e) {
            throw new ClearwaterException("Network error calling Clearwater", e);
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            throw new ClearwaterException("Interrupted calling Clearwater", e);
        }
    }

    public void close() {
        // java.net.http.HttpClient has no close before Java 21
    }
}
