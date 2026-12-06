package com.kestrelmoor.accounts.service;

import static org.assertj.core.api.Assertions.assertThat;

import com.kestrelmoor.accounts.domain.ProductCode;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;

class AccountNumberGeneratorTest {

    @ParameterizedTest
    @CsvSource({"1234567,4", "0000000,0", "7654321,8", "1111111,9"})
    void checkDigitMatchesWeightTable(String body, int expected) {
        assertThat(AccountNumberGenerator.checkDigit(body)).isEqualTo(expected);
    }

    @Test
    void businessAccountsUseTheBusinessSortCode() {
        AccountNumberGenerator gen = new AccountNumberGenerator(null);
        assertThat(gen.sortCodeFor(ProductCode.BUS)).isEqualTo("40-12-74");
        assertThat(gen.sortCodeFor(ProductCode.CUR)).isEqualTo("40-12-61");
    }
}
