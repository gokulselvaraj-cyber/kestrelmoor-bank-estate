package com.kestrelmoor.accounts.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.UUID;

/**
 * A funds hold: money set aside on an account for a payment that has not settled yet.
 * The hold reduces the available balance until it is released or it expires.
 */
@Entity
@Table(name = "hold", schema = "accounts")
public class Hold {

    @Id
    @Column(name = "hold_id")
    private UUID holdId;

    @Column(name = "account_id", nullable = false, length = 14)
    private String accountId;

    @Column(name = "amount", nullable = false)
    private BigDecimal amount;

    @Column(name = "reference", nullable = false, length = 40)
    private String reference;

    @Column(name = "source_system", nullable = false, length = 20)
    private String sourceSystem;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    @Column(name = "expires_at", nullable = false)
    private Instant expiresAt;

    @Column(name = "released_at")
    private Instant releasedAt;

    protected Hold() {
    }

    public Hold(String accountId, BigDecimal amount, String reference, String sourceSystem, Instant expiresAt) {
        this.holdId = UUID.randomUUID();
        this.accountId = accountId;
        this.amount = amount;
        this.reference = reference;
        this.sourceSystem = sourceSystem;
        this.createdAt = Instant.now();
        this.expiresAt = expiresAt;
    }

    public boolean isOpen(Instant now) {
        return releasedAt == null && expiresAt.isAfter(now);
    }

    public void release(Instant when) {
        if (releasedAt == null) {
            releasedAt = when;
        }
    }

    public UUID getHoldId() {
        return holdId;
    }

    public String getAccountId() {
        return accountId;
    }

    public BigDecimal getAmount() {
        return amount;
    }

    public String getReference() {
        return reference;
    }

    public String getSourceSystem() {
        return sourceSystem;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public Instant getExpiresAt() {
        return expiresAt;
    }

    public Instant getReleasedAt() {
        return releasedAt;
    }
}
