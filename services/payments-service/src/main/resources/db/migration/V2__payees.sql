CREATE TABLE payments.payee (
    payee_id          UUID          PRIMARY KEY,
    party_id          VARCHAR(12)   NOT NULL,
    name              VARCHAR(70)   NOT NULL,
    sort_code         VARCHAR(8)    NOT NULL,
    account_number    VARCHAR(8)    NOT NULL,
    confirmation_of_payee VARCHAR(10) NOT NULL DEFAULT 'NOT_CHECKED',
    created_at        TIMESTAMPTZ   NOT NULL DEFAULT now(),
    CONSTRAINT uq_payee UNIQUE (party_id, sort_code, account_number)
);

ALTER TABLE payments.payment
    ADD CONSTRAINT fk_payment_payee FOREIGN KEY (payee_id) REFERENCES payments.payee (payee_id);
