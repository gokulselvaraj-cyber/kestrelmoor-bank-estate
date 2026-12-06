package com.kestrelmoor.payments.repository;

import com.kestrelmoor.payments.domain.Payment;
import com.kestrelmoor.payments.domain.PaymentStatus;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface PaymentRepository extends JpaRepository<Payment, UUID> {

    Optional<Payment> findByPartyIdAndIdempotencyKey(String partyId, String idempotencyKey);

    List<Payment> findTop50ByAccountIdOrderByCreatedAtDesc(String accountId);

    @Query("select coalesce(sum(p.amount), 0) from Payment p where p.partyId = :partyId "
            + "and p.createdAt >= :since and p.status not in ('REJECTED', 'FAILED')")
    BigDecimal sentSince(@Param("partyId") String partyId, @Param("since") Instant since);

    @Query("select count(p) from Payment p where p.payeeId = :payeeId and p.amount = :amount "
            + "and p.createdAt >= :since")
    long countSimilarSince(@Param("payeeId") UUID payeeId, @Param("amount") BigDecimal amount,
                           @Param("since") Instant since);

    List<Payment> findByValueDateAndStatus(LocalDate valueDate, PaymentStatus status);
}
