package com.kestrelmoor.accounts.api;

import static org.mockito.Mockito.when;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.kestrelmoor.accounts.api.dto.BalanceResponse;
import com.kestrelmoor.accounts.service.AccountService;
import com.kestrelmoor.accounts.service.BalanceService;
import com.kestrelmoor.accounts.service.StatementService;
import com.kestrelmoor.accounts.service.exception.AccountNotFoundException;
import java.math.BigDecimal;
import java.time.Instant;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.test.web.servlet.MockMvc;

@WebMvcTest(AccountController.class)
class AccountControllerTest {

    @Autowired
    private MockMvc mvc;

    @MockBean
    private AccountService accounts;

    @MockBean
    private BalanceService balances;

    @MockBean
    private StatementService statements;

    @Test
    void returnsTheBalance() throws Exception {
        when(balances.balance("KMA-0000000001")).thenReturn(new BalanceResponse("KMA-0000000001",
                new BigDecimal("100.00"), new BigDecimal("20.00"), new BigDecimal("580.00"), "GBP", "CICS:KMBAL00",
                Instant.parse("2026-11-20T10:00:00Z")));
        mvc.perform(get("/v1/accounts/KMA-0000000001/balance")
                        .with(jwt().authorities(new SimpleGrantedAuthority("SCOPE_accounts.read"))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.availableBalance").value(580.00))
                .andExpect(jsonPath("$.source").value("CICS:KMBAL00"));
    }

    @Test
    void unknownAccountIs404() throws Exception {
        when(accounts.get("KMA-9999999999")).thenThrow(new AccountNotFoundException("No account KMA-9999999999"));
        mvc.perform(get("/v1/accounts/KMA-9999999999")
                        .with(jwt().authorities(new SimpleGrantedAuthority("SCOPE_accounts.read"))))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.code").value("ACCOUNT_NOT_FOUND"));
    }
}
