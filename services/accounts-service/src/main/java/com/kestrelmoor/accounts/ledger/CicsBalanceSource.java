package com.kestrelmoor.accounts.ledger;

import com.ibm.ctg.client.ECIRequest;
import com.ibm.ctg.client.JavaGateway;
import com.kestrelmoor.accounts.config.AccountsProperties;
import com.kestrelmoor.accounts.service.exception.LedgerUnavailableException;
import java.io.IOException;
import java.math.BigDecimal;
import java.nio.charset.Charset;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

/**
 * Reads the balance from CICS program KMBAL00 (transaction KMBI) through the CICS Transaction Gateway.
 * COMMAREA layout follows copybook BALCOMM: sort code (6), account number (8), return code (2),
 * ledger balance (S9(11)V99 display, 13 bytes with sign).
 */
public class CicsBalanceSource implements BalanceSource {

    private static final Logger log = LoggerFactory.getLogger(CicsBalanceSource.class);
    private static final Charset EBCDIC = Charset.forName("Cp037");
    private static final int COMMAREA_LENGTH = 29;

    private final AccountsProperties.Ctg ctg;

    public CicsBalanceSource(AccountsProperties.Ctg ctg) {
        this.ctg = ctg;
    }

    @Override
    public BigDecimal ledgerBalance(String sortCode, String accountNumber) {
        byte[] commarea = new byte[COMMAREA_LENGTH];
        byte[] key = (sortCode.replace("-", "") + accountNumber).getBytes(EBCDIC);
        System.arraycopy(key, 0, commarea, 0, key.length);
        JavaGateway gateway = null;
        try {
            gateway = new JavaGateway(ctg.host(), ctg.port());
            ECIRequest request = new ECIRequest(ECIRequest.ECI_SYNC, ctg.server(), null, null,
                    ctg.program(), ctg.transaction(), commarea, COMMAREA_LENGTH,
                    ECIRequest.ECI_NO_EXTEND, ECIRequest.ECI_LUW_NEW);
            request.setECITimeout((short) (ctg.timeoutMs() / 1000));
            gateway.flow(request);
            if (request.getRc() != ECIRequest.ECI_NO_ERROR) {
                throw new LedgerUnavailableException("KMBAL00 returned ECI rc " + request.getRc());
            }
            String rc = new String(commarea, 14, 2, EBCDIC);
            if (!"00".equals(rc)) {
                throw new LedgerUnavailableException("KMBAL00 business rc " + rc + " for " + accountNumber);
            }
            return parseZoned(new String(commarea, 16, 13, EBCDIC));
        } catch (IOException e) {
            log.error("CTG call to {} failed", ctg.host(), e);
            throw new LedgerUnavailableException("CICS gateway unreachable");
        } finally {
            closeQuietly(gateway);
        }
    }

    static BigDecimal parseZoned(String zoned) {
        String trimmed = zoned.trim();
        boolean negative = trimmed.endsWith("-");
        String digits = trimmed.replace("-", "").replace("+", "");
        BigDecimal value = new BigDecimal(digits).movePointLeft(2);
        return negative ? value.negate() : value;
    }

    private static void closeQuietly(JavaGateway gateway) {
        if (gateway == null) {
            return;
        }
        try {
            gateway.close();
        } catch (IOException ignored) {
            // nothing to do
        }
    }

    @Override
    public String name() {
        return "CICS:" + ctg.program();
    }
}
