CREATE SCHEMA IF NOT EXISTS payments;

CREATE TABLE payments.payment (
    payment_id        UUID          PRIMARY KEY,
    account_id        VARCHAR(14)   NOT NULL,
    party_id          VARCHAR(12)   NOT NULL,
    payee_id          UUID          NOT NULL,
    amount            NUMERIC(12,2) NOT NULL CHECK (amount > 0),
    currency          VARCHAR(3)    NOT NULL DEFAULT 'GBP',
    reference         VARCHAR(18)   NOT NULL,
    status            VARCHAR(16)   NOT NULL,
    hold_id           UUID,
    clearwater_id     VARCHAR(40),
    reason_code       VARCHAR(10),
    fx_rate           NUMERIC(12,6),
    created_at        TIMESTAMPTZ   NOT NULL DEFAULT now(),
    value_date        DATE          NOT NULL,
    settled_at        TIMESTAMPTZ
);

CREATE INDEX ix_payment_account_created ON payments.payment (account_id, created_at DESC);
CREATE INDEX ix_payment_status ON payments.payment (status) WHERE status IN ('PENDING', 'REVIEW');
