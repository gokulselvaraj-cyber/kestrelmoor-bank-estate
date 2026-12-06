package com.kestrelmoor.accounts.ledger;

import com.kestrelmoor.accounts.service.exception.LedgerUnavailableException;
import java.math.BigDecimal;
import org.springframework.dao.DataAccessException;
import org.springframework.dao.EmptyResultDataAccessException;
import org.springframework.jdbc.core.JdbcTemplate;

/** Reads the balance from the Oracle read replica of the ledger (view LEDGER.V_ACCOUNT_BALANCE). */
public class ReplicaBalanceSource implements BalanceSource {

    private static final String SQL =
            "SELECT LEDGER_BALANCE FROM LEDGER.V_ACCOUNT_BALANCE WHERE SORT_CODE = ? AND ACCOUNT_NUMBER = ?";

    private final JdbcTemplate replica;

    public ReplicaBalanceSource(JdbcTemplate replica) {
        this.replica = replica;
    }

    @Override
    public BigDecimal ledgerBalance(String sortCode, String accountNumber) {
        try {
            return replica.queryForObject(SQL, BigDecimal.class, sortCode.replace("-", ""), accountNumber);
        } catch (EmptyResultDataAccessException e) {
            return BigDecimal.ZERO;
        } catch (DataAccessException e) {
            throw new LedgerUnavailableException("Ledger replica query failed: " + e.getMostSpecificCause().getMessage());
        }
    }

    @Override
    public String name() {
        return "REPLICA:V_ACCOUNT_BALANCE";
    }
}
