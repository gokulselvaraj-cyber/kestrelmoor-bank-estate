package com.kestrelmoor.payments.review;

import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

public record ReviewDecision(@NotNull Outcome outcome, @Size(max = 500) String note) {

    public enum Outcome {
        APPROVE,
        REJECT
    }
}
