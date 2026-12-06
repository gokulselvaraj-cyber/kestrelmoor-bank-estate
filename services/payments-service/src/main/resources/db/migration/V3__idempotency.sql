ALTER TABLE payments.payment ADD COLUMN idempotency_key VARCHAR(64);
CREATE UNIQUE INDEX uq_payment_idempotency ON payments.payment (party_id, idempotency_key)
    WHERE idempotency_key IS NOT NULL;
