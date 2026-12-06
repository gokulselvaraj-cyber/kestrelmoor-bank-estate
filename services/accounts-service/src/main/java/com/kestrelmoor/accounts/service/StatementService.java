package com.kestrelmoor.accounts.service;

import com.kestrelmoor.accounts.api.dto.StatementSummary;
import com.kestrelmoor.accounts.repository.StatementIndexRepository;
import java.util.List;
import org.springframework.stereotype.Service;

@Service
public class StatementService {

    private final AccountService accounts;
    private final StatementIndexRepository statements;

    public StatementService(AccountService accounts, StatementIndexRepository statements) {
        this.accounts = accounts;
        this.statements = statements;
    }

    public List<StatementSummary> recent(String accountId) {
        accounts.find(accountId);
        return statements.findTop24ByAccountIdOrderByPeriodEndDesc(accountId).stream()
                .map(s -> new StatementSummary(s.getStatementId(), s.getPeriodStart(), s.getPeriodEnd(),
                        s.getPageCount(), "/v1/accounts/" + accountId + "/statements/" + s.getStatementId()))
                .toList();
    }
}
