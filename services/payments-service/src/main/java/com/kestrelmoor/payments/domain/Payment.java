package com.kestrelmoor.payments.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

@Entity
@Table(name = "payment", schema = "payments")
public class Payment {

    @Id
    @Column(name = "payment_id")
    private UUID paymentId;

    @Column(name = "account_id", nullable = false, length = 14)
    private String accountId;

    @Column(name = "party_id", nullable = false, length = 12)
    private String partyId;

    @Column(name = "payee_id", nullable = false)
    private UUID payeeId;

    @Column(name = "amount", nullable = false)
    private BigDecimal amount;

    @Column(name = "currency", nullable = false, length = 3)
    private String currency;

    @Column(name = "reference", nullable = false, length = 18)
    private String reference;

    @Enumerated(EnumType.STRING)
    @Column(name = "status", nullable = false, length = 16)
    private PaymentStatus status;

    @Column(name = "hold_id")
    private UUID holdId;

    @Column(name = "clearwater_id", length = 40)
    private String clearwaterId;

    @Column(name = "reason_code", length = 10)
    private String reasonCode;

    @Column(name = "fx_rate")
    private BigDecimal fxRate;

    @Column(name = "idempotency_key", length = 64)
    private String idempotencyKey;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    @Column(name = "value_date", nullable = false)
    private LocalDate valueDate;

    @Column(name = "settled_at")
    private Instant settledAt;

    protected Payment() {
    }

    public Payment(String accountId, String partyId, UUID payeeId, BigDecimal amount, String currency,
                   String reference, String idempotencyKey, LocalDate valueDate) {
        this.paymentId = UUID.randomUUID();
        this.accountId = accountId;
        this.partyId = partyId;
        this.payeeId = payeeId;
        this.amount = amount;
        this.currency = currency;
        this.reference = reference;
        this.idempotencyKey = idempotencyKey;
        this.valueDate = valueDate;
        this.status = PaymentStatus.RECEIVED;
        this.createdAt = Instant.now();
    }

    public void sendToReview(String reason) {
        status = PaymentStatus.REVIEW;
        reasonCode = reason;
    }

    public void held(UUID holdId) {
        this.holdId = holdId;
        this.status = PaymentStatus.PENDING;
    }

    public void submitted(String clearwaterId) {
        this.clearwaterId = clearwaterId;
    }

    public void settled(Instant when) {
        status = PaymentStatus.SETTLED;
        settledAt = when;
    }

    public void rejected(String reason) {
        status = PaymentStatus.REJECTED;
        reasonCode = reason;
    }

    public void failed(String reason) {
        status = PaymentStatus.FAILED;
        reasonCode = reason;
    }

    public void setFxRate(BigDecimal fxRate) {
        this.fxRate = fxRate;
    }

    public UUID getPaymentId() {
        return paymentId;
    }

    public String getAccountId() {
        return accountId;
    }

    public String getPartyId() {
        return partyId;
    }

    public UUID getPayeeId() {
        return payeeId;
    }

    public BigDecimal getAmount() {
        return amount;
    }

    public String getCurrency() {
        return currency;
    }

    public String getReference() {
        return reference;
    }

    public PaymentStatus getStatus() {
        return status;
    }

    public UUID getHoldId() {
        return holdId;
    }

    public String getClearwaterId() {
        return clearwaterId;
    }

    public String getReasonCode() {
        return reasonCode;
    }

    public BigDecimal getFxRate() {
        return fxRate;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }

    public LocalDate getValueDate() {
        return valueDate;
    }

    public Instant getSettledAt() {
        return settledAt;
    }
}
