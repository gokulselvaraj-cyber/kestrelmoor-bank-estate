package com.kestrelmoor.accounts.repository;

import com.kestrelmoor.accounts.domain.StatementIndex;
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

public interface StatementIndexRepository extends JpaRepository<StatementIndex, UUID> {

    List<StatementIndex> findTop24ByAccountIdOrderByPeriodEndDesc(String accountId);
}
