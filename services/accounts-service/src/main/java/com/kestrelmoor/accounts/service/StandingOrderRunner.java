package com.kestrelmoor.accounts.service;

import com.kestrelmoor.accounts.client.PaymentsClient;
import com.kestrelmoor.accounts.domain.Account;
import com.kestrelmoor.accounts.domain.StandingOrder;
import com.kestrelmoor.accounts.repository.StandingOrderRepository;
import java.time.Clock;
import java.time.LocalDate;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

/**
 * Pays standing orders that are due. Runs at 06:00 UK time on every day; payments-service decides the
 * value date, so a Saturday order is paid on the Monday.
 */
@Component
public class StandingOrderRunner {

    private static final Logger log = LoggerFactory.getLogger(StandingOrderRunner.class);

    private final StandingOrderRepository orders;
    private final AccountService accounts;
    private final PaymentsClient payments;
    private final Clock clock;
    private final Map<UUID, Integer> failures = new HashMap<>();

    public StandingOrderRunner(StandingOrderRepository orders, AccountService accounts, PaymentsClient payments,
                               Clock clock) {
        this.orders = orders;
        this.accounts = accounts;
        this.payments = payments;
        this.clock = clock;
    }

    @Scheduled(cron = "0 0 6 * * *", zone = "Europe/London")
    @Transactional
    public void run() {
        LocalDate today = LocalDate.now(clock);
        List<StandingOrder> due = orders.findDue(today);
        int ok = 0;
        for (StandingOrder order : due) {
            Account account = accounts.find(order.getAccountId());
            String key = "SO-" + order.getStandingOrderId() + "-" + order.getNextPayment();
            PaymentsClient.Result r = payments.pay(order.getAccountId(), account.getPartyId(), order.getPayeeId(),
                    order.getAmount(), order.getReference(), key);
            if (r.ok()) {
                order.paid(r.paymentId(), r.status());
                failures.remove(order.getStandingOrderId());
                ok++;
            } else {
                int n = failures.merge(order.getStandingOrderId(), 1, Integer::sum);
                order.failed(r.status(), n);
                log.warn("Standing order {} failed ({}), attempt {}", order.getStandingOrderId(), r.status(), n);
            }
        }
        log.info("Standing orders due {}: {} paid, {} failed", today, ok, due.size() - ok);
    }
}
