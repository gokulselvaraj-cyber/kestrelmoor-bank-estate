package com.kestrelmoor.accounts.service;

import static org.assertj.core.api.Assertions.assertThat;

import com.kestrelmoor.accounts.domain.ProductCode;
import java.math.BigDecimal;
import org.junit.jupiter.api.Test;

class AccountServiceTest {

    private final AccountService service = new AccountService(null, null, null, null);

    @Test
    void studentOverdraftIsCappedAtTwoThousand() {
        assertThat(service.overdraftFor(ProductCode.STU, new BigDecimal("3500.00"))).isEqualByComparingTo("2000.00");
    }

    @Test
    void savingsAccountsNeverGetAnOverdraft() {
        assertThat(service.overdraftFor(ProductCode.SAV, new BigDecimal("100.00"))).isEqualByComparingTo("0");
    }

    @Test
    void retailOverdraftKeepsASmallerRequest() {
        assertThat(service.overdraftFor(ProductCode.CUR, new BigDecimal("750.00"))).isEqualByComparingTo("750.00");
    }
}
