CREATE TABLE accounts.product_rate (
    product_code      VARCHAR(3)   NOT NULL REFERENCES accounts.product (product_code),
    effective_from    DATE         NOT NULL,
    aer_percent       NUMERIC(5,3) NOT NULL,
    gross_percent     NUMERIC(5,3) NOT NULL,
    PRIMARY KEY (product_code, effective_from)
);

INSERT INTO accounts.product (product_code, name, category, overdraft_allowed, min_age, max_age) VALUES
  ('CUR', 'Current Account',      'CURRENT', TRUE,  18, NULL),
  ('CPL', 'Current Plus',         'CURRENT', TRUE,  18, NULL),
  ('STU', 'Student Account',      'CURRENT', TRUE,  17, 30),
  ('SAV', 'Easy Saver',           'SAVINGS', FALSE, 16, NULL),
  ('ISA', 'Cash ISA',             'SAVINGS', FALSE, 18, NULL),
  ('FIX', 'Fixed Saver 1 Year',   'SAVINGS', FALSE, 18, NULL),
  ('BUS', 'Business Current',     'CURRENT', TRUE,  18, NULL),
  ('JNR', 'Junior Saver',         'SAVINGS', FALSE, 0,  15);

INSERT INTO accounts.product_rate (product_code, effective_from, aer_percent, gross_percent) VALUES
  ('SAV', DATE '2026-04-01', 3.250, 3.200),
  ('ISA', DATE '2026-04-01', 3.900, 3.830),
  ('FIX', DATE '2026-04-01', 4.400, 4.400),
  ('JNR', DATE '2026-04-01', 3.600, 3.540),
  ('CPL', DATE '2026-04-01', 1.000, 0.995);
