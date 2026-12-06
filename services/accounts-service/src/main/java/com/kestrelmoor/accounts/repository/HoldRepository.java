package com.kestrelmoor.accounts.repository;

import com.kestrelmoor.accounts.domain.Hold;
import com.kestrelmoor.accounts.domain.ProductCode;
import com.kestrelmoor.accounts.domain.ProductRateId;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface HoldRepository extends JpaRepository<Hold, UUID> {

    @Query("select h from Hold h where h.accountId = :accountId and h.releasedAt is null and h.expiresAt > :now")
    List<Hold> findOpen(@Param("accountId") String accountId, @Param("now") Instant now);

    @Query("select coalesce(sum(h.amount), 0) from Hold h where h.accountId = :accountId "
            + "and h.releasedAt is null and h.expiresAt > :now")
    BigDecimal sumOpen(@Param("accountId") String accountId, @Param("now") Instant now);

    List<Hold> findByReleasedAtIsNullAndExpiresAtBefore(Instant cutoff);
}
