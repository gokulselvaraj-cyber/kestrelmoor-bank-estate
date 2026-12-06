CREATE SCHEMA IF NOT EXISTS collections;

CREATE TABLE collections.arrears_case (
    case_id           BIGSERIAL     PRIMARY KEY,
    sort_code         VARCHAR(6)    NOT NULL,
    account_number    VARCHAR(8)    NOT NULL,
    holder_id         VARCHAR(12)   NOT NULL,
    excess            NUMERIC(12,2) NOT NULL,
    stage             SMALLINT      NOT NULL DEFAULT 1,
    opened_on         DATE          NOT NULL,
    updated_on        DATE          NOT NULL,
    last_payment_on   DATE,
    closed_on         DATE,
    close_reason      VARCHAR(30)
);

CREATE UNIQUE INDEX uq_open_case ON collections.arrears_case (sort_code, account_number) WHERE closed_on IS NULL;
