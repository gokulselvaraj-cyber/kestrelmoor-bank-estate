package com.kestrelmoor.accounts.ledger;

import java.math.BigDecimal;

/** Where the ledger balance of an account comes from. The ledger itself lives on the mainframe (KMLEDGER). */
public interface BalanceSource {

    BigDecimal ledgerBalance(String sortCode, String accountNumber);

    String name();
}
