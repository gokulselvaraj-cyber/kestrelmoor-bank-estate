-- Database roles for kmbank. Passwords are set by the platform team from the secret store, never here.
CREATE ROLE accounts_app LOGIN;
CREATE ROLE payments_app LOGIN;
CREATE ROLE customer_app LOGIN;
CREATE ROLE statements_batch LOGIN;
CREATE ROLE reporting_ro LOGIN;

GRANT USAGE ON SCHEMA accounts TO accounts_app, statements_batch, reporting_ro;
GRANT USAGE ON SCHEMA payments TO payments_app, reporting_ro;
GRANT USAGE ON SCHEMA customer TO customer_app, statements_batch, reporting_ro;

GRANT SELECT, INSERT, UPDATE ON ALL TABLES IN SCHEMA accounts TO accounts_app;
GRANT SELECT, INSERT, UPDATE ON ALL TABLES IN SCHEMA payments TO payments_app;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA customer TO customer_app;
GRANT SELECT ON customer.customer, customer.address TO statements_batch;
GRANT SELECT ON accounts.account TO statements_batch;
GRANT INSERT ON accounts.statement_index TO statements_batch;
GRANT SELECT ON ALL TABLES IN SCHEMA reporting TO reporting_ro;
