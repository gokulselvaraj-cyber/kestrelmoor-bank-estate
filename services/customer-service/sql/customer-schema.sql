-- Generated with: dotnet ef migrations script --idempotent (InitialCreate, AddComplaints, AddLegalHold)
CREATE SCHEMA IF NOT EXISTS customer;

CREATE TABLE IF NOT EXISTS customer.customer (
    customer_id      VARCHAR(12)  NOT NULL PRIMARY KEY,
    title            VARCHAR(10)  NOT NULL,
    first_name       VARCHAR(60)  NOT NULL,
    last_name        VARCHAR(60)  NOT NULL,
    date_of_birth    DATE         NOT NULL,
    ni_number        VARCHAR(13)  NOT NULL,
    email            VARCHAR(120) NOT NULL,
    mobile_phone     VARCHAR(20)  NOT NULL,
    kyc_status       VARCHAR(12)  NOT NULL,
    kyc_checked_at   TIMESTAMPTZ,
    created_at       TIMESTAMPTZ  NOT NULL,
    closed_at        TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS customer.address (
    address_id       BIGSERIAL    PRIMARY KEY,
    customer_id      VARCHAR(12)  NOT NULL REFERENCES customer.customer (customer_id),
    line1            VARCHAR(100) NOT NULL,
    line2            VARCHAR(100),
    town             VARCHAR(60)  NOT NULL,
    postcode         VARCHAR(10)  NOT NULL,
    country          VARCHAR(2)   NOT NULL,
    valid_from       DATE         NOT NULL,
    valid_to         DATE
);

CREATE TABLE IF NOT EXISTS customer.legal_hold (
    hold_id          UUID         PRIMARY KEY,
    customer_id      VARCHAR(12)  NOT NULL REFERENCES customer.customer (customer_id),
    reason           VARCHAR(20)  NOT NULL,
    case_ref         VARCHAR(30)  NOT NULL,
    placed_by        VARCHAR(60)  NOT NULL,
    placed_at        TIMESTAMPTZ  NOT NULL,
    lifted_at        TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS customer.complaint (
    complaint_id     VARCHAR(14)  PRIMARY KEY,
    customer_id      VARCHAR(12)  NOT NULL REFERENCES customer.customer (customer_id),
    channel          VARCHAR(10)  NOT NULL,
    category         VARCHAR(30)  NOT NULL,
    text             TEXT         NOT NULL,
    summary          TEXT,
    received_at      TIMESTAMPTZ  NOT NULL,
    summarised_at    TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS customer.kyc_check (
    kyc_check_id     BIGSERIAL    PRIMARY KEY,
    customer_id      VARCHAR(12)  NOT NULL REFERENCES customer.customer (customer_id),
    outcome          VARCHAR(12)  NOT NULL,
    reasons          VARCHAR(400) NOT NULL,
    checked_at       TIMESTAMPTZ  NOT NULL
);

CREATE INDEX IF NOT EXISTS ix_address_customer ON customer.address (customer_id);
CREATE INDEX IF NOT EXISTS ix_complaint_customer ON customer.complaint (customer_id);
CREATE UNIQUE INDEX IF NOT EXISTS uq_customer_ni ON customer.customer (ni_number);
