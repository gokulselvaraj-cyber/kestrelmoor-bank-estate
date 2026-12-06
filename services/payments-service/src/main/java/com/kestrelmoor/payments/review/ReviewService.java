package com.kestrelmoor.payments.review;

import com.clearwater.payments.sdk.model.TransferResult;
import com.kestrelmoor.payments.api.dto.PaymentResponse;
import com.kestrelmoor.payments.client.AccountLookupClient;
import com.kestrelmoor.payments.client.ClearwaterGateway;
import com.kestrelmoor.payments.client.FundsHoldClient;
import com.kestrelmoor.payments.domain.Payee;
import com.kestrelmoor.payments.domain.Payment;
import com.kestrelmoor.payments.domain.PaymentStatus;
import com.kestrelmoor.payments.events.PaymentEventPublisher;
import com.kestrelmoor.payments.repository.PayeeRepository;
import com.kestrelmoor.payments.repository.PaymentRepository;
import com.kestrelmoor.payments.service.PaymentRefusedException;
import java.time.Clock;
import java.util.List;
import java.util.UUID;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Fraud operations work the review queue. Approving a payment carries on the normal flow from the funds hold;
 * rejecting it ends it and tells the customer through payments.failed.
 */
@Service
public class ReviewService {

    private final PaymentRepository payments;
    private final PayeeRepository payees;
    private final FundsHoldClient holds;
    private final AccountLookupClient accounts;
    private final ClearwaterGateway clearwater;
    private final PaymentEventPublisher events;
    private final JdbcTemplate jdbc;
    private final Clock clock;

    public ReviewService(PaymentRepository payments, PayeeRepository payees, FundsHoldClient holds,
                         AccountLookupClient accounts, ClearwaterGateway clearwater, PaymentEventPublisher events,
                         JdbcTemplate jdbc, Clock clock) {
        this.payments = payments;
        this.payees = payees;
        this.holds = holds;
        this.accounts = accounts;
        this.clearwater = clearwater;
        this.events = events;
        this.jdbc = jdbc;
        this.clock = clock;
    }

    @Transactional(readOnly = true)
    public List<PaymentResponse> queue() {
        return payments.findAll().stream()
                .filter(p -> p.getStatus() == PaymentStatus.REVIEW)
                .map(PaymentResponse::of)
                .toList();
    }

    @Transactional
    public PaymentResponse decide(UUID paymentId, ReviewDecision decision, String reviewer) {
        Payment payment = payments.findById(paymentId)
                .orElseThrow(() -> new PaymentRefusedException("NOT_FOUND", "No payment " + paymentId));
        if (payment.getStatus() != PaymentStatus.REVIEW) {
            throw new PaymentRefusedException("NOT_IN_REVIEW", "Payment is " + payment.getStatus());
        }
        if (reviewer.equals(payment.getPartyId())) {
            throw new PaymentRefusedException("SELF_REVIEW", "A reviewer cannot decide their own payment");
        }
        jdbc.update("INSERT INTO payments.review_decision (payment_id, decision, decided_by, note) VALUES (?, ?, ?, ?)",
                paymentId, decision.outcome().name(), reviewer, decision.note());
        if (decision.outcome() == ReviewDecision.Outcome.REJECT) {
            payment.rejected("REVIEW_REJECTED");
            events.failed(payment);
            return PaymentResponse.of(payment);
        }
        Payee payee = payees.findById(payment.getPayeeId()).orElseThrow();
        AccountLookupClient.AccountRef account = accounts.lookup(payment.getAccountId());
        FundsHoldClient.HoldResult hold = holds.place(payment.getAccountId(), payment.getAmount(), payment.getReference());
        if (!hold.ok()) {
            payment.rejected(hold.refusal());
            events.failed(payment);
            return PaymentResponse.of(payment);
        }
        payment.held(hold.holdId());
        TransferResult result = clearwater.submit(payment, payee, account.sortCode(), account.accountNumber());
        if (result.isAccepted()) {
            payment.submitted(result.transferId());
            payment.settled(clock.instant());
            events.settled(payment);
        } else {
            payment.failed(result.reasonCode());
            holds.release(payment.getAccountId(), hold.holdId());
            events.failed(payment);
        }
        return PaymentResponse.of(payment);
    }
}
