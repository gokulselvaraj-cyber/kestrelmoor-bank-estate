package com.kestrelmoor.payments.repository;

import com.kestrelmoor.payments.domain.Payee;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface PayeeRepository extends JpaRepository<Payee, UUID> {

    Optional<Payee> findByPayeeIdAndPartyId(UUID payeeId, String partyId);

    List<Payee> findByPartyIdOrderByNameAsc(String partyId);
}
