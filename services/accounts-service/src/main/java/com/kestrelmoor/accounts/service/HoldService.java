package com.kestrelmoor.accounts.service;

import com.kestrelmoor.accounts.api.dto.HoldRequest;
import com.kestrelmoor.accounts.api.dto.HoldResponse;
import com.kestrelmoor.accounts.config.AccountsProperties;
import com.kestrelmoor.accounts.domain.Account;
import com.kestrelmoor.accounts.domain.Hold;
import com.kestrelmoor.accounts.repository.HoldRepository;
import com.kestrelmoor.accounts.service.exception.AccountNotTransactableException;
import com.kestrelmoor.accounts.service.exception.HoldNotFoundException;
import com.kestrelmoor.accounts.service.exception.TooManyHoldsException;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Places and releases funds holds. payments-service places one before it submits a transfer. */
@Service
public class HoldService {

    private static final Logger log = LoggerFactory.getLogger(HoldService.class);

    private final AccountService accounts;
    private final HoldRepository holds;
    private final AccountsProperties props;
    private final Clock clock;

    public HoldService(AccountService accounts, HoldRepository holds, AccountsProperties props, Clock clock) {
        this.accounts = accounts;
        this.holds = holds;
        this.props = props;
        this.clock = clock;
    }

    @Transactional
    public HoldResponse place(String accountId, HoldRequest request) {
        Account account = accounts.find(accountId);
        if (!account.getStatus().canPlaceHold()) {
            throw new AccountNotTransactableException("Account " + accountId + " is " + account.getStatus());
        }
        Instant now = clock.instant();
        List<Hold> open = holds.findOpen(accountId, now);
        if (open.size() >= props.holds().maxOpenPerAccount()) {
            throw new TooManyHoldsException("Account " + accountId + " already has " + open.size() + " open holds");
        }
        int hours = request.expiryHours() != null ? request.expiryHours() : props.holds().defaultExpiryHours();
        Hold hold = new Hold(accountId, request.amount(), request.reference(), request.sourceSystem(),
                now.plus(Duration.ofHours(hours)));
        holds.save(hold);
        log.info("Hold {} of {} placed on {} by {}", hold.getHoldId(), hold.getAmount(), accountId,
                request.sourceSystem());
        return new HoldResponse(hold.getHoldId(), accountId, hold.getAmount(), hold.getReference(),
                hold.getExpiresAt());
    }

    @Transactional
    public void release(String accountId, UUID holdId) {
        Hold hold = holds.findById(holdId)
                .filter(h -> h.getAccountId().equals(accountId))
                .orElseThrow(() -> new HoldNotFoundException("No hold " + holdId + " on " + accountId));
        hold.release(clock.instant());
    }

    /** Expired holds are released every 15 minutes so they stop counting against the available balance. */
    @Scheduled(fixedDelayString = "PT15M")
    @Transactional
    public void releaseExpired() {
        Instant now = clock.instant();
        List<Hold> expired = holds.findByReleasedAtIsNullAndExpiresAtBefore(now);
        expired.forEach(h -> h.release(now));
        if (!expired.isEmpty()) {
            log.info("Released {} expired holds", expired.size());
        }
    }
}
