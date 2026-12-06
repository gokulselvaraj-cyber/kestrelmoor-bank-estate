-- Reporting views for the operations dashboards (read by role reporting_ro).
CREATE SCHEMA IF NOT EXISTS reporting;

CREATE OR REPLACE VIEW reporting.v_daily_payments AS
SELECT date_trunc('day', p.created_at AT TIME ZONE 'Europe/London') AS business_day,
       p.status,
       p.currency,
       count(*)                                   AS payments,
       sum(p.amount)                              AS total_amount
  FROM payments.payment p
 GROUP BY 1, 2, 3;

CREATE OR REPLACE VIEW reporting.v_review_queue AS
SELECT p.payment_id,
       p.party_id,
       p.amount,
       p.reason_code,
       p.created_at,
       now() - p.created_at AS waiting
  FROM payments.payment p
 WHERE p.status = 'REVIEW';

CREATE OR REPLACE VIEW reporting.v_account_summary AS
SELECT a.product_code,
       a.status,
       count(*)                                   AS accounts,
       sum(CASE WHEN a.opened_at > now() - interval '30 days' THEN 1 ELSE 0 END) AS opened_last_30_days
  FROM accounts.account a
 GROUP BY a.product_code, a.status;

CREATE OR REPLACE VIEW reporting.v_kyc_backlog AS
SELECT c.kyc_status,
       count(*)                                   AS customers,
       min(c.created_at)                          AS oldest
  FROM customer.customer c
 WHERE c.kyc_status IN ('Referred', 'NotStarted')
 GROUP BY c.kyc_status;
