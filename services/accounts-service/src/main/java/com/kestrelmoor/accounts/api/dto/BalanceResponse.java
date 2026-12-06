package com.kestrelmoor.accounts.api.dto;

import com.kestrelmoor.accounts.domain.AccountStatus;
import com.kestrelmoor.accounts.domain.ProductCode;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Positive;
import jakarta.validation.constraints.PositiveOrZero;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

public record BalanceResponse(
        String accountId,
        BigDecimal ledgerBalance,
        BigDecimal heldAmount,
        BigDecimal availableBalance,
        String currency,
        String source,
        Instant asAt) {
}
