package com.kestrelmoor.payments.review;

import com.kestrelmoor.payments.api.dto.PaymentResponse;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** Used by the fraud operations console (staff only, scope payments.review). */
@RestController
@RequestMapping("/v1/reviews")
@PreAuthorize("hasAuthority('SCOPE_payments.review')")
public class ReviewController {

    private final ReviewService reviews;

    public ReviewController(ReviewService reviews) {
        this.reviews = reviews;
    }

    @GetMapping
    public List<PaymentResponse> queue() {
        return reviews.queue();
    }

    @PostMapping("/{paymentId}")
    public PaymentResponse decide(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID paymentId,
                                  @Valid @RequestBody ReviewDecision decision) {
        return reviews.decide(paymentId, decision, jwt.getSubject());
    }
}
