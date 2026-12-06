-- A joint account has two parties; the first stays on accounts.account.party_id.
CREATE TABLE accounts.account_party (
    account_id        VARCHAR(14)  NOT NULL REFERENCES accounts.account (account_id),
    party_id          VARCHAR(12)  NOT NULL,
    role              VARCHAR(10)  NOT NULL CHECK (role IN ('PRIMARY', 'JOINT', 'ATTORNEY')),
    added_at          TIMESTAMPTZ  NOT NULL DEFAULT now(),
    PRIMARY KEY (account_id, party_id)
);
