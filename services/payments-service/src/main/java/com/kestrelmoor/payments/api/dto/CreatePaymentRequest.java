package com.kestrelmoor.payments.api.dto;

import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.util.UUID;

public record CreatePaymentRequest(
        @NotBlank String accountId,
        @NotNull UUID payeeId,
        @NotNull @DecimalMin("0.01") BigDecimal amount,
        @NotBlank @Pattern(regexp = "GBP|EUR|USD") String currency,
        @NotBlank @Size(max = 18) String reference,
        @NotBlank @Size(max = 64) String idempotencyKey,
        boolean confirmedDuplicate) {
}
