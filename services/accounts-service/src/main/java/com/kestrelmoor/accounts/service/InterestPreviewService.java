package com.kestrelmoor.accounts.service;

import com.kestrelmoor.accounts.api.dto.InterestPreviewResponse;
import com.kestrelmoor.accounts.domain.Account;
import com.kestrelmoor.accounts.domain.ProductRate;
import com.kestrelmoor.accounts.repository.ProductRateRepository;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.Clock;
import java.time.LocalDate;
import java.util.List;
import org.springframework.stereotype.Service;

/**
 * Projects the interest a savings account will earn over the next N days, for the app's "what will I earn" card.
 * The ledger posts the real interest overnight (KMINT01); this is only an estimate.
 */
@Service
public class InterestPreviewService {

    private static final int DAYS_IN_YEAR = 360;
    private static final int SCALE = 2;

    private final AccountService accounts;
    private final BalanceService balances;
    private final ProductRateRepository rates;
    private final Clock clock;

    public InterestPreviewService(AccountService accounts, BalanceService balances, ProductRateRepository rates,
                                  Clock clock) {
        this.accounts = accounts;
        this.balances = balances;
        this.rates = rates;
        this.clock = clock;
    }

    public InterestPreviewResponse preview(String accountId, int days) {
        Account account = accounts.find(accountId);
        BigDecimal balance = balances.balance(accountId).ledgerBalance();
        BigDecimal rate = grossRate(account.getProductCode().name(), LocalDate.now(clock));
        BigDecimal interest = dailyInterest(balance, rate).multiply(BigDecimal.valueOf(days))
                .setScale(SCALE, RoundingMode.HALF_EVEN);
        return new InterestPreviewResponse(accountId, balance, rate, days, interest, "ACT/" + DAYS_IN_YEAR);
    }

    static BigDecimal dailyInterest(BigDecimal balance, BigDecimal grossRatePercent) {
        if (balance.signum() <= 0) {
            return BigDecimal.ZERO;
        }
        return balance.multiply(grossRatePercent)
                .divide(BigDecimal.valueOf(100L * DAYS_IN_YEAR), 10, RoundingMode.HALF_EVEN);
    }

    private BigDecimal grossRate(String productCode, LocalDate onDate) {
        List<ProductRate> effective = rates.findEffective(productCode, onDate);
        return effective.isEmpty() ? BigDecimal.ZERO : effective.get(0).getGrossPercent();
    }
}
