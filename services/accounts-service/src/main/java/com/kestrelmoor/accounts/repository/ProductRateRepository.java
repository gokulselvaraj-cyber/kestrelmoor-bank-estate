package com.kestrelmoor.accounts.repository;

import com.kestrelmoor.accounts.domain.ProductRate;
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

public interface ProductRateRepository extends JpaRepository<ProductRate, ProductRateId> {

    @Query("select r from ProductRate r where r.id.productCode = :code and r.id.effectiveFrom <= :onDate "
            + "order by r.id.effectiveFrom desc")
    List<ProductRate> findEffective(@Param("code") String code, @Param("onDate") LocalDate onDate);
}
