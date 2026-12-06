package com.kestrelmoor.payments.policy;

import com.kestrelmoor.payments.config.PaymentsProperties;
import com.kestrelmoor.payments.domain.Payee;
import java.math.BigDecimal;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.Optional;
import org.springframework.stereotype.Component;

/**
 * Decides whether a payment goes to the fraud operations review queue instead of straight out.
 * Rules, in order:
 *  R1 any payment at or above always-review-gbp is reviewed;
 *  R2 a payment above new-payee-threshold-gbp to a payee added in the last new-payee-days is reviewed;
 *  R3 a payee whose Confirmation of Payee result was NO_MATCH is always reviewed;
 *  R4 a payment in a currency other than GBP above 2,500 GBP equivalent is reviewed.
 */
@Component
public class ReviewRules {

    private static final BigDecimal FX_REVIEW_GBP = new BigDecimal("2500.00");

    private final PaymentsProperties.Review review;
    private final Clock clock;

    public ReviewRules(PaymentsProperties props, Clock clock) {
        this.review = props.review();
        this.clock = clock;
    }

    public Optional<String> reviewReason(Payee payee, BigDecimal amountGbp, String currency) {
        if (amountGbp.compareTo(review.alwaysReviewGbp()) >= 0) {
            return Optional.of("R1_LARGE");
        }
        Instant newPayeeCutoff = clock.instant().minus(Duration.ofDays(review.newPayeeDays()));
        if (payee.getCreatedAt().isAfter(newPayeeCutoff) && amountGbp.compareTo(review.newPayeeThresholdGbp()) > 0) {
            return Optional.of("R2_NEW_PAYEE");
        }
        if ("NO_MATCH".equals(payee.getConfirmationOfPayee())) {
            return Optional.of("R3_COP_NO_MATCH");
        }
        if (!"GBP".equals(currency) && amountGbp.compareTo(FX_REVIEW_GBP) > 0) {
            return Optional.of("R4_FX");
        }
        return Optional.empty();
    }
}
