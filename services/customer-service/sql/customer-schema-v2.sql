-- Generated with: dotnet ef migrations script AddLegalHold AddConsentsAndAudit --idempotent
CREATE TABLE IF NOT EXISTS customer.consent (
    consent_id       BIGSERIAL    PRIMARY KEY,
    customer_id      VARCHAR(12)  NOT NULL REFERENCES customer.customer (customer_id),
    channel          VARCHAR(8)   NOT NULL,
    granted          BOOLEAN      NOT NULL,
    source           VARCHAR(20)  NOT NULL,
    recorded_at      TIMESTAMPTZ  NOT NULL
);

CREATE TABLE IF NOT EXISTS customer.audit_event (
    audit_event_id   BIGSERIAL    PRIMARY KEY,
    customer_id      VARCHAR(12)  NOT NULL,
    action           VARCHAR(40)  NOT NULL,
    actor            VARCHAR(60)  NOT NULL,
    detail           VARCHAR(400),
    at               TIMESTAMPTZ  NOT NULL
);

CREATE INDEX IF NOT EXISTS ix_consent_customer ON customer.consent (customer_id, channel, recorded_at DESC);
CREATE INDEX IF NOT EXISTS ix_audit_customer ON customer.audit_event (customer_id, at DESC);
CREATE INDEX IF NOT EXISTS ix_customer_surname ON customer.customer (lower(last_name));
