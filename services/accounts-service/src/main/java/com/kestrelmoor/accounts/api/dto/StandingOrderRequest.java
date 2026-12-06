package com.kestrelmoor.accounts.api.dto;

import com.kestrelmoor.accounts.domain.Frequency;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.FutureOrPresent;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.UUID;

public record StandingOrderRequest(
        @NotNull UUID payeeId,
        @NotNull @DecimalMin("1.00") BigDecimal amount,
        @NotBlank @Size(max = 18) String reference,
        @NotNull Frequency frequency,
        @NotNull @FutureOrPresent LocalDate firstPayment,
        LocalDate finalPayment) {
}
