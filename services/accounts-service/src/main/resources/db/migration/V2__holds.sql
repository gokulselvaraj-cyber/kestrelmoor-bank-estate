CREATE TABLE accounts.hold (
    hold_id           UUID         PRIMARY KEY,
    account_id        VARCHAR(14)  NOT NULL REFERENCES accounts.account (account_id),
    amount            NUMERIC(12,2) NOT NULL CHECK (amount > 0),
    reference         VARCHAR(40)  NOT NULL,
    source_system     VARCHAR(20)  NOT NULL,
    created_at        TIMESTAMPTZ  NOT NULL DEFAULT now(),
    expires_at        TIMESTAMPTZ  NOT NULL,
    released_at       TIMESTAMPTZ
);

CREATE INDEX ix_hold_account_open ON accounts.hold (account_id) WHERE released_at IS NULL;
