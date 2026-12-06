package com.kestrelmoor.accounts.domain;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

/** One monthly statement PDF, written by the statements batch and listed to the customer by this service. */
@Entity
@Table(name = "statement_index", schema = "accounts")
public class StatementIndex {

    @Id
    @Column(name = "statement_id")
    private UUID statementId;

    @Column(name = "account_id", nullable = false, length = 14)
    private String accountId;

    @Column(name = "period_start", nullable = false)
    private LocalDate periodStart;

    @Column(name = "period_end", nullable = false)
    private LocalDate periodEnd;

    @Column(name = "object_uri", nullable = false, length = 300)
    private String objectUri;

    @Column(name = "page_count", nullable = false)
    private short pageCount;

    @Column(name = "created_at", nullable = false)
    private Instant createdAt;

    protected StatementIndex() {
    }

    public UUID getStatementId() {
        return statementId;
    }

    public String getAccountId() {
        return accountId;
    }

    public LocalDate getPeriodStart() {
        return periodStart;
    }

    public LocalDate getPeriodEnd() {
        return periodEnd;
    }

    public String getObjectUri() {
        return objectUri;
    }

    public short getPageCount() {
        return pageCount;
    }

    public Instant getCreatedAt() {
        return createdAt;
    }
}
