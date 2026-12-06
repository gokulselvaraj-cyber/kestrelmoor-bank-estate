package com.kestrelmoor.accounts.service;

import com.kestrelmoor.accounts.api.dto.BalanceResponse;
import com.kestrelmoor.accounts.domain.Account;
import com.kestrelmoor.accounts.ledger.BalanceSource;
import com.kestrelmoor.accounts.repository.HoldRepository;
import java.math.BigDecimal;
import java.time.Clock;
import java.time.Instant;
import org.springframework.stereotype.Service;

/** Available balance = ledger balance + overdraft limit - open holds. */
@Service
public class BalanceService {

    private final AccountService accounts;
    private final HoldRepository holds;
    private final BalanceSource ledger;
    private final Clock clock;

    public BalanceService(AccountService accounts, HoldRepository holds, BalanceSource ledger, Clock clock) {
        this.accounts = accounts;
        this.holds = holds;
        this.ledger = ledger;
        this.clock = clock;
    }

    public BalanceResponse balance(String accountId) {
        Account account = accounts.find(accountId);
        Instant now = clock.instant();
        BigDecimal ledgerBalance = ledger.ledgerBalance(account.getSortCode(), account.getAccountNumber());
        BigDecimal held = holds.sumOpen(accountId, now);
        BigDecimal available = ledgerBalance.add(account.getOverdraftLimit()).subtract(held);
        return new BalanceResponse(accountId, ledgerBalance, held, available, account.getCurrency(),
                ledger.name(), now);
    }
}
