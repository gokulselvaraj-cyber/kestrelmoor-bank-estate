CREATE TABLE payments.export_log (
    export_id         BIGSERIAL     PRIMARY KEY,
    business_date     DATE          NOT NULL UNIQUE,
    record_count      INTEGER       NOT NULL,
    total_amount      NUMERIC(14,2) NOT NULL,
    file_name         VARCHAR(80)   NOT NULL,
    written_at        TIMESTAMPTZ   NOT NULL DEFAULT now()
);
