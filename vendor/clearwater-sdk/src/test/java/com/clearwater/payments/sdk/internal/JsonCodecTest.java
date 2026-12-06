/*
 * Copyright 2024-2026 Clearwater Payment Network Ltd.
 * Licensed under the Apache License, Version 2.0. See LICENSE in the project root.
 */

package com.clearwater.payments.sdk.internal;

import static org.junit.jupiter.api.Assertions.assertEquals;

import java.util.Map;
import org.junit.jupiter.api.Test;

class JsonCodecTest {

    @Test
    void roundTripsANestedObject() {
        String json = JsonCodec.encode(Map.of("a", Map.of("b", "c\"d")));
        assertEquals("c\"d", ((Map<?, ?>) JsonCodec.decode(json).get("a")).get("b"));
    }

    @Test
    void readsNumbers() {
        assertEquals(42L, JsonCodec.decode("{\"n\": 42}").get("n"));
    }
}
