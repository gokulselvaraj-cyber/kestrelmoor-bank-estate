package com.kestrelmoor.accounts.service;

import com.kestrelmoor.accounts.api.dto.StandingOrderRequest;
import com.kestrelmoor.accounts.api.dto.StandingOrderView;
import com.kestrelmoor.accounts.domain.Account;
import com.kestrelmoor.accounts.domain.StandingOrder;
import com.kestrelmoor.accounts.repository.StandingOrderRepository;
import com.kestrelmoor.accounts.service.exception.AccountNotTransactableException;
import com.kestrelmoor.accounts.service.exception.ProductNotAllowedException;
import java.time.Clock;
import java.util.List;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class StandingOrderService {

    private static final int MAX_ACTIVE_PER_ACCOUNT = 50;

    private final AccountService accounts;
    private final StandingOrderRepository orders;
    private final Clock clock;

    public StandingOrderService(AccountService accounts, StandingOrderRepository orders, Clock clock) {
        this.accounts = accounts;
        this.orders = orders;
        this.clock = clock;
    }

    @Transactional
    public StandingOrderView create(String accountId, StandingOrderRequest req) {
        Account account = accounts.find(accountId);
        if (!account.getProductCode().isCurrentAccount()) {
            throw new ProductNotAllowedException("Standing orders can only be set up on current accounts");
        }
        if (!account.getStatus().canTransact()) {
            throw new AccountNotTransactableException("Account " + accountId + " is " + account.getStatus());
        }
        long active = orders.findByAccountIdOrderByNextPaymentAsc(accountId).stream()
                .filter(o -> o.getStatus() == StandingOrder.Status.ACTIVE).count();
        if (active >= MAX_ACTIVE_PER_ACCOUNT) {
            throw new ProductNotAllowedException("An account can have at most " + MAX_ACTIVE_PER_ACCOUNT + " standing orders");
        }
        if (req.finalPayment() != null && req.finalPayment().isBefore(req.firstPayment())) {
            throw new IllegalArgumentException("Final payment is before the first payment");
        }
        StandingOrder order = new StandingOrder(accountId, req.payeeId(), req.amount(), req.reference(),
                req.frequency(), req.firstPayment(), req.finalPayment());
        orders.save(order);
        return StandingOrderView.of(order);
    }

    @Transactional(readOnly = true)
    public List<StandingOrderView> list(String accountId) {
        accounts.find(accountId);
        return orders.findByAccountIdOrderByNextPaymentAsc(accountId).stream().map(StandingOrderView::of).toList();
    }

    @Transactional
    public void cancel(String accountId, UUID orderId) {
        StandingOrder order = orders.findById(orderId)
                .filter(o -> o.getAccountId().equals(accountId))
                .orElseThrow(() -> new IllegalArgumentException("No standing order " + orderId));
        order.cancel(clock.instant());
    }
}
