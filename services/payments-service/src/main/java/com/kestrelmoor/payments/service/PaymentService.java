package com.kestrelmoor.payments.service;

import com.clearwater.payments.sdk.model.TransferResult;
import com.kestrelmoor.payments.api.dto.CreatePaymentRequest;
import com.kestrelmoor.payments.api.dto.PaymentResponse;
import com.kestrelmoor.payments.client.AccountLookupClient;
import com.kestrelmoor.payments.client.AccountLookupClient.AccountRef;
import com.kestrelmoor.payments.client.ClearwaterGateway;
import com.kestrelmoor.payments.client.FundsHoldClient;
import com.kestrelmoor.payments.client.FundsHoldClient.HoldResult;
import com.kestrelmoor.payments.client.FxQuoteClient;
import com.kestrelmoor.payments.domain.Payee;
import com.kestrelmoor.payments.domain.Payment;
import com.kestrelmoor.payments.events.PaymentEventPublisher;
import com.kestrelmoor.payments.policy.CutOffPolicy;
import com.kestrelmoor.payments.policy.DuplicatePaymentGuard;
import com.kestrelmoor.payments.policy.PaymentLimitPolicy;
import com.kestrelmoor.payments.policy.PaymentLimitPolicy.LimitDecision;
import com.kestrelmoor.payments.policy.ReviewRules;
import com.kestrelmoor.payments.repository.PayeeRepository;
import com.kestrelmoor.payments.repository.PaymentRepository;
import java.math.BigDecimal;
import java.time.Clock;
import java.util.Optional;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Outbound payment flow: idempotency → limits → duplicate guard → review rules → funds hold →
 * Clearwater submission → payments.settled / payments.failed.
 */
@Service
public class PaymentService {

    private static final Logger log = LoggerFactory.getLogger(PaymentService.class);

    private final PaymentRepository payments;
    private final PayeeRepository payees;
    private final PaymentLimitPolicy limits;
    private final DuplicatePaymentGuard duplicates;
    private final ReviewRules review;
    private final CutOffPolicy cutOff;
    private final FundsHoldClient holds;
    private final AccountLookupClient accounts;
    private final FxQuoteClient fx;
    private final ClearwaterGateway clearwater;
    private final PaymentEventPublisher events;
    private final PayeeCheckService payeeChecks;
    private final Clock clock;

    public PaymentService(PaymentRepository payments, PayeeRepository payees, PaymentLimitPolicy limits,
                          DuplicatePaymentGuard duplicates, ReviewRules review, CutOffPolicy cutOff,
                          FundsHoldClient holds, AccountLookupClient accounts, FxQuoteClient fx,
                          ClearwaterGateway clearwater, PaymentEventPublisher events,
                          PayeeCheckService payeeChecks, Clock clock) {
        this.payments = payments;
        this.payees = payees;
        this.limits = limits;
        this.duplicates = duplicates;
        this.review = review;
        this.cutOff = cutOff;
        this.holds = holds;
        this.accounts = accounts;
        this.fx = fx;
        this.clearwater = clearwater;
        this.events = events;
        this.payeeChecks = payeeChecks;
        this.clock = clock;
    }

    @Transactional
    public PaymentResponse create(String partyId, CreatePaymentRequest req) {
        Optional<Payment> existing = payments.findByPartyIdAndIdempotencyKey(partyId, req.idempotencyKey());
        if (existing.isPresent()) {
            return PaymentResponse.of(existing.get());
        }
        Payee payee = payees.findByPayeeIdAndPartyId(req.payeeId(), partyId)
                .orElseThrow(() -> new PaymentRefusedException("UNKNOWN_PAYEE", "Payee not set up for this customer"));
        AccountRef account = accounts.lookup(req.accountId());
        if (!partyId.equals(account.partyId())) {
            throw new PaymentRefusedException("NOT_ACCOUNT_OWNER", "Account does not belong to the caller");
        }

        Payment payment = new Payment(req.accountId(), partyId, payee.getPayeeId(), req.amount(), req.currency(),
                req.reference(), req.idempotencyKey(), cutOff.valueDate());
        BigDecimal amountGbp = req.amount();
        if (!"GBP".equals(req.currency())) {
            FxQuoteClient.FxQuote quote = fx.quote("GBP", req.currency(), req.amount());
            payment.setFxRate(quote.rate());
            amountGbp = quote.sellAmountGbp();
        }

        LimitDecision decision = limits.check(partyId, amountGbp);
        if (!decision.allowed()) {
            throw new PaymentRefusedException(decision.reason(), "Limit reached; remaining " + decision.remaining());
        }
        if (duplicates.looksDuplicate(payee.getPayeeId(), req.amount(), req.confirmedDuplicate())) {
            throw new PaymentRefusedException("POSSIBLE_DUPLICATE", "Same amount to the same payee a moment ago");
        }
        Optional<String> reviewReason = "NO_MATCH".equals(payeeChecks.ensureChecked(payee))
                ? Optional.of("R3_COP_NO_MATCH")
                : review.reviewReason(payee, amountGbp, req.currency());
        if (reviewReason.isPresent()) {
            payment.sendToReview(reviewReason.get());
            payments.save(payment);
            log.info("Payment {} sent to review: {}", payment.getPaymentId(), reviewReason.get());
            return PaymentResponse.of(payment);
        }

        HoldResult hold = holds.place(req.accountId(), amountGbp, req.reference());
        if (!hold.ok()) {
            payment.rejected(hold.refusal());
            payments.save(payment);
            return PaymentResponse.of(payment);
        }
        payment.held(hold.holdId());
        payments.save(payment);

        TransferResult result = clearwater.submit(payment, payee, account.sortCode(), account.accountNumber());
        if (result.isAccepted()) {
            payment.submitted(result.transferId());
            payment.settled(clock.instant());
            events.settled(payment);
        } else {
            payment.failed(result.reasonCode());
            holds.release(req.accountId(), hold.holdId());
            events.failed(payment);
        }
        return PaymentResponse.of(payment);
    }
}
