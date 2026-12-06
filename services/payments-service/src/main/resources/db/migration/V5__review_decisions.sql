CREATE TABLE payments.review_decision (
    payment_id        UUID          PRIMARY KEY REFERENCES payments.payment (payment_id),
    decision          VARCHAR(8)    NOT NULL CHECK (decision IN ('APPROVE', 'REJECT')),
    decided_by        VARCHAR(60)   NOT NULL,
    note              VARCHAR(500),
    decided_at        TIMESTAMPTZ   NOT NULL DEFAULT now()
);
