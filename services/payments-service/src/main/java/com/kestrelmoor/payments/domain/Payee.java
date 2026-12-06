package com.kestrelmoor.payments.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "payee", schema = "payments")
public class Payee {

    @Id
    @Column(name = "payee_id")
    private UUID payeeId;

    @Column(name = "party_id", nullable = false, length = 12)
    private String partyId;

    @Column(name = "name", nullable = false, length = 70)
    private String name;

    @Column(name = "sort_code", nullable = false, length = 8)
    private String sortCode;

    @Column(name = "account_number", nullable = false, length = 8)
    private String accountNumber;

    @Column(name = "confirmation_of_payee", nullable = false, length = 10)
    private String confirmationOfPayee;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    protected Payee() {
    }

    public UUID getPayeeId() {
        return payeeId;
    }

    public String getPartyId() {
        return partyId;
    }

    public String getName() {
        return name;
    }

    public String getSortCode() {
        return sortCode;
    }

    public String getAccountNumber() {
        return accountNumber;
    }

    public String getConfirmationOfPayee() {
        return confirmationOfPayee;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }
}
