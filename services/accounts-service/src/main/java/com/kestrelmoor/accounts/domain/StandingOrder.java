package com.kestrelmoor.accounts.domain;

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
@Table(name = "standing_order", schema = "accounts")
public class StandingOrder {

    public enum Status {
        ACTIVE,
        COMPLETED,
        CANCELLED,
        SUSPENDED
    }

    @Id
    @Column(name = "standing_order_id")
    private UUID standingOrderId;

    @Column(name = "account_id", nullable = false, length = 14)
    private String accountId;

    @Column(name = "payee_id", nullable = false)
    private UUID payeeId;

    @Column(name = "amount", nullable = false)
    private BigDecimal amount;

    @Column(name = "reference", nullable = false, length = 18)
    private String reference;

    @Enumerated(EnumType.STRING)
    @Column(name = "frequency", nullable = false, length = 10)
    private Frequency frequency;

    @Column(name = "first_payment", nullable = false)
    private LocalDate firstPayment;

    @Column(name = "next_payment", nullable = false)
    private LocalDate nextPayment;

    @Column(name = "final_payment")
    private LocalDate finalPayment;

    @Enumerated(EnumType.STRING)
    @Column(name = "status", nullable = false, length = 10)
    private Status status = Status.ACTIVE;

    @Column(name = "last_payment_id")
    private UUID lastPaymentId;

    @Column(name = "last_result", length = 20)
    private String lastResult;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    @Column(name = "cancelled_at")
    private Instant cancelledAt;

    protected StandingOrder() {
    }

    public StandingOrder(String accountId, UUID payeeId, BigDecimal amount, String reference, Frequency frequency,
                         LocalDate firstPayment, LocalDate finalPayment) {
        this.standingOrderId = UUID.randomUUID();
        this.accountId = accountId;
        this.payeeId = payeeId;
        this.amount = amount;
        this.reference = reference;
        this.frequency = frequency;
        this.firstPayment = firstPayment;
        this.nextPayment = firstPayment;
        this.finalPayment = finalPayment;
        this.createdAt = Instant.now();
    }

    public void paid(UUID paymentId, String result) {
        lastPaymentId = paymentId;
        lastResult = result;
        LocalDate next = frequency.next(nextPayment, firstPayment.getDayOfMonth());
        if (finalPayment != null && next.isAfter(finalPayment)) {
            status = Status.COMPLETED;
        } else {
            nextPayment = next;
        }
    }

    public void failed(String result, int consecutiveFailures) {
        lastResult = result;
        if (consecutiveFailures >= 3) {
            status = Status.SUSPENDED;
        }
    }

    public void cancel(Instant when) {
        status = Status.CANCELLED;
        cancelledAt = when;
    }

    public UUID getStandingOrderId() {
        return standingOrderId;
    }

    public String getAccountId() {
        return accountId;
    }

    public UUID getPayeeId() {
        return payeeId;
    }

    public BigDecimal getAmount() {
        return amount;
    }

    public String getReference() {
        return reference;
    }

    public Frequency getFrequency() {
        return frequency;
    }

    public LocalDate getFirstPayment() {
        return firstPayment;
    }

    public LocalDate getNextPayment() {
        return nextPayment;
    }

    public LocalDate getFinalPayment() {
        return finalPayment;
    }

    public Status getStatus() {
        return status;
    }

    public String getLastResult() {
        return lastResult;
    }
}
