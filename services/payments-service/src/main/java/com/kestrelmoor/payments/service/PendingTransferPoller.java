package com.kestrelmoor.payments.service;

import com.clearwater.payments.sdk.ClearwaterClient;
import com.clearwater.payments.sdk.model.TransferResult;
import com.clearwater.payments.sdk.model.TransferStatus;
import java.util.List;
import java.util.Map;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/**
 * Clearwater can return a transfer later (RETURNED) after accepting it. Every 10 minutes this checks transfers
 * accepted in the last 2 days and marks returned ones FAILED so the daily export leaves them out.
 */
@Component
public class PendingTransferPoller {

    private static final Logger log = LoggerFactory.getLogger(PendingTransferPoller.class);

    private final ClearwaterClient clearwater;
    private final JdbcTemplate jdbc;

    public PendingTransferPoller(ClearwaterClient clearwater, JdbcTemplate jdbc) {
        this.clearwater = clearwater;
        this.jdbc = jdbc;
    }

    @Scheduled(fixedDelayString = "PT10M")
    public void poll() {
        List<Map<String, Object>> rows = jdbc.queryForList(
                "SELECT payment_id, clearwater_id FROM payments.payment WHERE status = 'SETTLED' "
                        + "AND clearwater_id IS NOT NULL AND settled_at > now() - interval '2 days'");
        int returned = 0;
        for (Map<String, Object> row : rows) {
            TransferResult r = clearwater.getTransfer(String.valueOf(row.get("clearwater_id")));
            if (r.status() == TransferStatus.RETURNED) {
                jdbc.update("UPDATE payments.payment SET status = 'FAILED', reason_code = ? WHERE payment_id = ?",
                        r.reasonCode() == null ? "CW_RETURNED" : r.reasonCode(), row.get("payment_id"));
                returned++;
            }
        }
        if (returned > 0) {
            log.warn("{} transfers returned by Clearwater", returned);
        }
    }
}
