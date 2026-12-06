CREATE TABLE accounts.statement_index (
    statement_id      UUID         PRIMARY KEY,
    account_id        VARCHAR(14)  NOT NULL REFERENCES accounts.account (account_id),
    period_start      DATE         NOT NULL,
    period_end        DATE         NOT NULL,
    object_uri        VARCHAR(300) NOT NULL,
    page_count        SMALLINT     NOT NULL,
    created_at        TIMESTAMPTZ  NOT NULL DEFAULT now(),
    CONSTRAINT uq_statement_period UNIQUE (account_id, period_end)
);
