package com.kestrelmoor.accounts.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.math.BigDecimal;
import java.time.Instant;

/**
 * An account held at the bank. The owner is a party: the same person customer-service calls a customer
 * and the ledger calls the account holder.
 */
@Entity
@Table(name = "account", schema = "accounts")
public class Account {

    @Id
    @Column(name = "account_id", length = 14)
    private String accountId;

    @Column(name = "party_id", nullable = false, length = 12)
    private String partyId;

    @Enumerated(EnumType.STRING)
    @Column(name = "product_code", nullable = false, length = 3)
    private ProductCode productCode;

    @Column(name = "sort_code", nullable = false, length = 8)
    private String sortCode;

    @Column(name = "account_number", nullable = false, length = 8)
    private String accountNumber;

    @Enumerated(EnumType.STRING)
    @Column(name = "status", nullable = false, length = 12)
    private AccountStatus status = AccountStatus.PENDING;

    @Column(name = "currency", nullable = false, length = 3)
    private String currency = "GBP";

    @Column(name = "overdraft_limit", nullable = false)
    private BigDecimal overdraftLimit = BigDecimal.ZERO;

    @Column(name = "opened_at", nullable = false)
    private Instant openedAt;

    @Column(name = "closed_at")
    private Instant closedAt;

    protected Account() {
    }

    public Account(String accountId, String partyId, ProductCode productCode, String sortCode, String accountNumber) {
        this.accountId = accountId;
        this.partyId = partyId;
        this.productCode = productCode;
        this.sortCode = sortCode;
        this.accountNumber = accountNumber;
        this.openedAt = Instant.now();
    }

    public void activate() {
        if (status != AccountStatus.PENDING) {
            throw new IllegalStateException("Only a pending account can be activated: " + accountId);
        }
        status = AccountStatus.ACTIVE;
    }

    public void block() {
        status = AccountStatus.BLOCKED;
    }

    public void close(Instant when) {
        status = AccountStatus.CLOSED;
        closedAt = when;
    }

    public String getAccountId() {
        return accountId;
    }

    public String getPartyId() {
        return partyId;
    }

    public ProductCode getProductCode() {
        return productCode;
    }

    public String getSortCode() {
        return sortCode;
    }

    public String getAccountNumber() {
        return accountNumber;
    }

    public AccountStatus getStatus() {
        return status;
    }

    public String getCurrency() {
        return currency;
    }

    public BigDecimal getOverdraftLimit() {
        return overdraftLimit;
    }

    public void setOverdraftLimit(BigDecimal overdraftLimit) {
        this.overdraftLimit = overdraftLimit;
    }

    public Instant getOpenedAt() {
        return openedAt;
    }

    public Instant getClosedAt() {
        return closedAt;
    }
}
