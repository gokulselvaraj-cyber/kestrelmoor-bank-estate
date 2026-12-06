package com.kestrelmoor.payments.service;

import com.kestrelmoor.payments.client.ConfirmationOfPayeeClient;
import com.kestrelmoor.payments.domain.Payee;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;

/** Runs Confirmation of Payee once per payee, before its first payment, and stores the result. */
@Service
public class PayeeCheckService {

    private final ConfirmationOfPayeeClient cop;
    private final JdbcTemplate jdbc;

    public PayeeCheckService(ConfirmationOfPayeeClient cop, JdbcTemplate jdbc) {
        this.cop = cop;
        this.jdbc = jdbc;
    }

    public String ensureChecked(Payee payee) {
        if (!"NOT_CHECKED".equals(payee.getConfirmationOfPayee())) {
            return payee.getConfirmationOfPayee();
        }
        String result = cop.check(payee.getName(), payee.getSortCode(), payee.getAccountNumber(), false);
        if (!"UNAVAILABLE".equals(result)) {
            jdbc.update("UPDATE payments.payee SET confirmation_of_payee = ? WHERE payee_id = ?", result,
                    payee.getPayeeId());
        }
        return result;
    }
}
