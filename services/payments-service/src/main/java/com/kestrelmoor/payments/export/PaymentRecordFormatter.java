package com.kestrelmoor.payments.export;

import com.kestrelmoor.payments.domain.Payment;
import java.math.BigDecimal;
import java.time.format.DateTimeFormatter;

/**
 * One 90-byte record of KM.PAYMENTS.DAILY, matching copybook PAYREC on the mainframe:
 * PAY-ID X(36), PAY-SORT X(6), PAY-ACCT X(8), PAY-AMOUNT 9(11)V99, PAY-DIRECTION X(1),
 * PAY-VALUE-DATE X(8), PAY-REF X(18).
 */
public final class PaymentRecordFormatter {

    public static final int RECORD_LENGTH = 90;
    private static final DateTimeFormatter YYYYMMDD = DateTimeFormatter.BASIC_ISO_DATE;

    private PaymentRecordFormatter() {
    }

    public static String format(Payment p, String sortCode, String accountNumber) {
        StringBuilder sb = new StringBuilder(RECORD_LENGTH);
        sb.append(pad(p.getPaymentId().toString(), 36));
        sb.append(pad(sortCode.replace("-", ""), 6));
        sb.append(pad(accountNumber, 8));
        sb.append(amount(p.getAmount()));
        sb.append('D');
        sb.append(p.getValueDate().format(YYYYMMDD));
        sb.append(pad(p.getReference().toUpperCase(), 18));
        if (sb.length() != RECORD_LENGTH) {
            throw new IllegalStateException("Record length " + sb.length() + " for " + p.getPaymentId());
        }
        return sb.toString();
    }

    static String amount(BigDecimal value) {
        long pence = value.movePointRight(2).longValueExact();
        return String.format("%013d", pence);
    }

    static String pad(String s, int width) {
        if (s.length() >= width) {
            return s.substring(0, width);
        }
        return s + " ".repeat(width - s.length());
    }
}
