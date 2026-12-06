package com.kestrelmoor.accounts.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.kestrelmoor.accounts.api.dto.HoldRequest;
import com.kestrelmoor.accounts.config.AccountsProperties;
import com.kestrelmoor.accounts.domain.Account;
import com.kestrelmoor.accounts.domain.AccountStatus;
import com.kestrelmoor.accounts.domain.Hold;
import com.kestrelmoor.accounts.domain.ProductCode;
import com.kestrelmoor.accounts.repository.HoldRepository;
import com.kestrelmoor.accounts.service.exception.AccountNotTransactableException;
import com.kestrelmoor.accounts.service.exception.TooManyHoldsException;
import java.math.BigDecimal;
import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.Collections;
import java.util.List;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

class HoldServiceTest {

    private final AccountService accounts = mock(AccountService.class);
    private final HoldRepository holds = mock(HoldRepository.class);
    private final AccountsProperties props = new AccountsProperties(null, null,
            new AccountsProperties.Holds(72, 2), null);
    private final Clock clock = Clock.fixed(Instant.parse("2026-11-20T10:00:00Z"), ZoneOffset.UTC);
    private final HoldService service = new HoldService(accounts, holds, props, clock);
    private Account account;

    @BeforeEach
    void setUp() {
        account = new Account("KMA-0000000001", "KMC-10000001", ProductCode.CUR, "40-12-61", "12345678");
        account.activate();
        when(accounts.find("KMA-0000000001")).thenReturn(account);
    }

    @Test
    void placesAHoldWithTheDefaultExpiry() {
        when(holds.findOpen(eq("KMA-0000000001"), any())).thenReturn(Collections.emptyList());
        var res = service.place("KMA-0000000001", new HoldRequest(new BigDecimal("25.00"), "REF", "payments-service", null));
        assertThat(res.expiresAt()).isEqualTo(Instant.parse("2026-11-23T10:00:00Z"));
        verify(holds).save(any(Hold.class));
    }

    @Test
    void refusesWhenTooManyHoldsAreOpen() {
        Hold h = new Hold("KMA-0000000001", BigDecimal.ONE, "R", "S", Instant.parse("2026-11-21T00:00:00Z"));
        when(holds.findOpen(eq("KMA-0000000001"), any())).thenReturn(List.of(h, h));
        assertThatThrownBy(() -> service.place("KMA-0000000001",
                new HoldRequest(BigDecimal.TEN, "REF", "payments-service", null)))
                .isInstanceOf(TooManyHoldsException.class);
    }

    @Test
    void refusesOnABlockedAccount() {
        account.block();
        assertThat(account.getStatus()).isEqualTo(AccountStatus.BLOCKED);
        assertThatThrownBy(() -> service.place("KMA-0000000001",
                new HoldRequest(BigDecimal.TEN, "REF", "payments-service", null)))
                .isInstanceOf(AccountNotTransactableException.class);
    }
}
