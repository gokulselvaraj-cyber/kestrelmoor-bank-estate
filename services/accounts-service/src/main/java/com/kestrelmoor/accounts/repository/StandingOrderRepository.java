package com.kestrelmoor.accounts.repository;

import com.kestrelmoor.accounts.domain.StandingOrder;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface StandingOrderRepository extends JpaRepository<StandingOrder, UUID> {

    List<StandingOrder> findByAccountIdOrderByNextPaymentAsc(String accountId);

    @Query("select s from StandingOrder s where s.status = 'ACTIVE' and s.nextPayment <= :date")
    List<StandingOrder> findDue(@Param("date") LocalDate date);
}
