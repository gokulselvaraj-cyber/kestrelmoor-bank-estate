CREATE TABLE accounts.interest_posting (
    account_id        VARCHAR(14)   NOT NULL REFERENCES accounts.account (account_id),
    posted_on         DATE          NOT NULL,
    amount            NUMERIC(12,2) NOT NULL,
    loaded_at         TIMESTAMPTZ   NOT NULL DEFAULT now(),
    PRIMARY KEY (account_id, posted_on)
);
