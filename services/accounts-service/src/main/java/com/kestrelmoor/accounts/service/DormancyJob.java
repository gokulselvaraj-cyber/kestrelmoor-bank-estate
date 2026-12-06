package com.kestrelmoor.accounts.service;

import java.time.Clock;
import java.time.LocalDate;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/**
 * Copies the ledger's dormancy decision (mainframe KMDORM01, monthly) onto the digital account record so
 * the app shows the right status. The ledger decides; this job only mirrors it from the replica.
 */
@Component
public class DormancyJob {

    private static final Logger log = LoggerFactory.getLogger(DormancyJob.class);
    private static final String SQL =
            "UPDATE accounts.account a SET status = 'DORMANT' "
            + "WHERE a.status = 'ACTIVE' "
            + "AND EXISTS (SELECT 1 FROM accounts.ledger_status_feed f "
            + "WHERE f.sort_code = a.sort_code AND f.account_number = a.account_number "
            + "AND f.ledger_status = 'D' AND f.feed_date = ?)";

    private final JdbcTemplate jdbc;
    private final Clock clock;

    public DormancyJob(JdbcTemplate jdbc, Clock clock) {
        this.jdbc = jdbc;
        this.clock = clock;
    }

    @Scheduled(cron = "0 30 7 2 * *", zone = "Europe/London")
    public void mirror() {
        int n = jdbc.update(SQL, LocalDate.now(clock).withDayOfMonth(1));
        log.info("Marked {} accounts dormant from the ledger feed", n);
    }
}
