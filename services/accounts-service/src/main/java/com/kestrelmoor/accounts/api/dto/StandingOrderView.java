package com.kestrelmoor.accounts.api.dto;

import com.kestrelmoor.accounts.domain.Frequency;
import com.kestrelmoor.accounts.domain.StandingOrder;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.UUID;

public record StandingOrderView(UUID standingOrderId, UUID payeeId, BigDecimal amount, String reference,
                                Frequency frequency, LocalDate nextPayment, LocalDate finalPayment, String status,
                                String lastResult) {

    public static StandingOrderView of(StandingOrder s) {
        return new StandingOrderView(s.getStandingOrderId(), s.getPayeeId(), s.getAmount(), s.getReference(),
                s.getFrequency(), s.getNextPayment(), s.getFinalPayment(), s.getStatus().name(), s.getLastResult());
    }
}
