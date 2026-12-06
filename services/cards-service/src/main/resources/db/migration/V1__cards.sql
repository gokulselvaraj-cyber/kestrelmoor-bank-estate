CREATE SCHEMA IF NOT EXISTS cards;

CREATE TABLE cards.card (
    card_id           UUID          PRIMARY KEY,
    account_id        VARCHAR(14)   NOT NULL,
    party_id          VARCHAR(12)   NOT NULL,
    processor_token   VARCHAR(40)   NOT NULL UNIQUE,
    last_four         CHAR(4)       NOT NULL,
    expiry_month      SMALLINT      NOT NULL,
    expiry_year       SMALLINT      NOT NULL,
    status            VARCHAR(12)   NOT NULL,
    contactless       BOOLEAN       NOT NULL DEFAULT TRUE,
    issued_at         TIMESTAMPTZ   NOT NULL DEFAULT now(),
    replaced_by       UUID
);

CREATE INDEX ix_card_account ON cards.card (account_id);
