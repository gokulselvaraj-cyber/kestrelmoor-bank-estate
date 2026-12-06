package com.kestrelmoor.accounts.api;

import com.kestrelmoor.accounts.api.dto.AccountResponse;
import com.kestrelmoor.accounts.api.dto.BalanceResponse;
import com.kestrelmoor.accounts.api.dto.OpenAccountRequest;
import com.kestrelmoor.accounts.api.dto.StatementSummary;
import com.kestrelmoor.accounts.service.AccountService;
import com.kestrelmoor.accounts.service.BalanceService;
import com.kestrelmoor.accounts.service.StatementService;
import jakarta.validation.Valid;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/v1/accounts")
public class AccountController {

    private final AccountService accounts;
    private final BalanceService balances;
    private final StatementService statements;

    public AccountController(AccountService accounts, BalanceService balances, StatementService statements) {
        this.accounts = accounts;
        this.balances = balances;
        this.statements = statements;
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public AccountResponse open(@Valid @RequestBody OpenAccountRequest request) {
        return accounts.open(request);
    }

    @GetMapping
    public List<AccountResponse> forParty(@RequestParam String partyId) {
        return accounts.forParty(partyId);
    }

    @GetMapping("/{accountId}")
    public AccountResponse get(@PathVariable String accountId) {
        return accounts.get(accountId);
    }

    @GetMapping("/{accountId}/balance")
    public BalanceResponse balance(@PathVariable String accountId) {
        return balances.balance(accountId);
    }

    @GetMapping("/{accountId}/statements")
    public List<StatementSummary> statements(@PathVariable String accountId) {
        return statements.recent(accountId);
    }
}
