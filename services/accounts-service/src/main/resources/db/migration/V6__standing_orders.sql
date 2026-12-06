CREATE TABLE accounts.standing_order (
    standing_order_id UUID          PRIMARY KEY,
    account_id        VARCHAR(14)   NOT NULL REFERENCES accounts.account (account_id),
    payee_id          UUID          NOT NULL,
    amount            NUMERIC(12,2) NOT NULL CHECK (amount > 0),
    reference         VARCHAR(18)   NOT NULL,
    frequency         VARCHAR(10)   NOT NULL CHECK (frequency IN ('WEEKLY', 'MONTHLY', 'QUARTERLY', 'ANNUAL')),
    first_payment     DATE          NOT NULL,
    next_payment      DATE          NOT NULL,
    final_payment     DATE,
    status            VARCHAR(10)   NOT NULL DEFAULT 'ACTIVE',
    last_payment_id   UUID,
    last_result       VARCHAR(20),
    created_at        TIMESTAMPTZ   NOT NULL DEFAULT now(),
    cancelled_at      TIMESTAMPTZ
);

CREATE INDEX ix_standing_order_due ON accounts.standing_order (next_payment) WHERE status = 'ACTIVE';
