CREATE SCHEMA IF NOT EXISTS accounts;

CREATE TABLE accounts.product (
    product_code      VARCHAR(3)   PRIMARY KEY,
    name              VARCHAR(60)  NOT NULL,
    category          VARCHAR(10)  NOT NULL CHECK (category IN ('CURRENT', 'SAVINGS')),
    overdraft_allowed BOOLEAN      NOT NULL DEFAULT FALSE,
    min_age           SMALLINT     NOT NULL DEFAULT 18,
    max_age           SMALLINT,
    active            BOOLEAN      NOT NULL DEFAULT TRUE
);

CREATE TABLE accounts.account (
    account_id        VARCHAR(14)  PRIMARY KEY,
    party_id          VARCHAR(12)  NOT NULL,
    product_code      VARCHAR(3)   NOT NULL REFERENCES accounts.product (product_code),
    sort_code         VARCHAR(8)   NOT NULL,
    account_number    VARCHAR(8)   NOT NULL,
    status            VARCHAR(12)  NOT NULL DEFAULT 'PENDING',
    currency          VARCHAR(3)   NOT NULL DEFAULT 'GBP',
    overdraft_limit   NUMERIC(12,2) NOT NULL DEFAULT 0,
    opened_at         TIMESTAMPTZ  NOT NULL DEFAULT now(),
    closed_at         TIMESTAMPTZ,
    CONSTRAINT uq_sort_acct UNIQUE (sort_code, account_number)
);

CREATE INDEX ix_account_party ON accounts.account (party_id);
