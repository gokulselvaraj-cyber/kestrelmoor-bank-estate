package com.kestrelmoor.payments.export;

import static org.assertj.core.api.Assertions.assertThat;

import java.math.BigDecimal;
import org.junit.jupiter.api.Test;

class PaymentRecordFormatterTest {

    @Test
    void amountIsThirteenDigitsInPence() {
        assertThat(PaymentRecordFormatter.amount(new BigDecimal("1234.56"))).isEqualTo("0000000123456");
    }

    @Test
    void padCutsLongValues() {
        assertThat(PaymentRecordFormatter.pad("ABCDEFGHIJ", 4)).isEqualTo("ABCD");
        assertThat(PaymentRecordFormatter.pad("AB", 4)).isEqualTo("AB  ");
    }
}
