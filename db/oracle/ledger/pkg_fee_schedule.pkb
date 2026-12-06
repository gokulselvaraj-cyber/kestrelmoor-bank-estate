CREATE OR REPLACE PACKAGE BODY LEDGER.PKG_FEE_SCHEDULE AS
  ==============================================================================================
  -- Kestrelmoor Bank fee schedule.
  -- Each tariff has its own function so the pricing team can change one without touching others.
  -- Conventions:
  --   * a function returns NULL when an earlier rate row applies for the date given,
  --     0 when the product is outside the tariff, else the fee in GBP to the penny;
  --   * percentage fees are rounded half up to the penny (fn_round);
  --   * every charged fee is written to LEDGER.FEE_LOG through p_log.
  -- Owner: pricing and ledger teams. Changes need a pricing committee reference.
  ==============================================================================================

  c_tariff_count CONSTANT PLS_INTEGER := 450;

  FUNCTION fn_round (p_value IN NUMBER) RETURN NUMBER IS
  BEGIN
    RETURN ROUND(p_value, 2);
  END fn_round;

  PROCEDURE p_log (p_code IN VARCHAR2, p_product IN VARCHAR2, p_base IN NUMBER, p_fee IN NUMBER) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
  BEGIN
    IF NVL(p_fee, 0) = 0 THEN
      RETURN;
    END IF;
    INSERT INTO LEDGER.FEE_LOG (TARIFF_CODE, PRODUCT_CODE, BASE_AMOUNT, FEE_AMOUNT)
    VALUES (p_code, p_product, p_base, p_fee);
    COMMIT;
  END p_log;

  FUNCTION fn_month_to_date (p_product IN VARCHAR2, p_txn_date IN DATE) RETURN NUMBER IS
    l_total NUMBER;
  BEGIN
    SELECT NVL(SUM(FEE_AMOUNT), 0)
      INTO l_total
      FROM LEDGER.FEE_LOG
     WHERE PRODUCT_CODE = p_product
       AND CALCULATED_AT >= TRUNC(p_txn_date, 'MM');
    RETURN l_total;
  END fn_month_to_date;

  -- --------------------------------------------------------------------------------------------
  -- T001  Incoming international payment
  --        group PAY, applies to retail products, channel branch, rest of world, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T001 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 500;
    c_band2_limit CONSTANT NUMBER := 2500;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' OR p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 7.25);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 7.15);
    ELSE
      RETURN fn_round(l_units * 7.05);
    END IF;
  END fn_fee_T001;

  -- --------------------------------------------------------------------------------------------
  -- T002  Unarranged overdraft
  --        group OD, applies to premium products, channel branch, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T002 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- p_amount is the overdrawn balance at end of day (positive number).
    c_ear_pct    CONSTANT NUMBER := 0.50;
    c_month_cap  CONSTANT NUMBER := 35.00;
    l_daily      NUMBER;
  BEGIN
    IF p_amount <= 0 OR p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    l_daily := fn_round(p_amount * c_ear_pct / 100 / 365);
    IF fn_month_to_date(p_product, p_txn_date) + l_daily > c_month_cap THEN
      l_daily := GREATEST(c_month_cap - fn_month_to_date(p_product, p_txn_date), 0);
    END IF;
    RETURN l_daily;
  END fn_fee_T002;

  -- --------------------------------------------------------------------------------------------
  -- T003  Electronic payment in
  --        group BUS, applies to business products, channel branch, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T003 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.50;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T003', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T003;

  -- --------------------------------------------------------------------------------------------
  -- T004  Credit card cash advance
  --        group CARD, applies to retail products, channel phone, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T004 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_rate_pct CONSTANT NUMBER := 3.02;
    c_min_fee  CONSTANT NUMBER := 0.00;
    c_max_fee  CONSTANT NUMBER := 25.00;
    l_fee      NUMBER;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;  -- earlier rate row applies
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    l_fee := fn_round(p_amount * c_rate_pct / 100);
    l_fee := LEAST(l_fee, c_max_fee);
    p_log('T004', p_product, p_amount, l_fee);
    RETURN l_fee;
  END fn_fee_T004;

  -- --------------------------------------------------------------------------------------------
  -- T005  Paper statement copy
  --        group ACC, applies to retail products, channel app, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T005 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 5.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T005', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T005;

  -- --------------------------------------------------------------------------------------------
  -- T006  Unpaid cheque returned
  --        group RET, applies to all products, channel app, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T006 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 8.00;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T006', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T006;

  -- --------------------------------------------------------------------------------------------
  -- T007  Cash withdrawn at counter, per GBP 100
  --        group BUS, applies to business products, channel app, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T007 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 2000;
    c_band2_limit CONSTANT NUMBER := 10000;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' OR p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 1.70);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 1.60);
    ELSE
      RETURN fn_round(l_units * 1.50);
    END IF;
  END fn_fee_T007;

  -- --------------------------------------------------------------------------------------------
  -- T008  International payment SWIFT (SHA)
  --        group PAY, applies to premium products, channel online, EEA, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T008 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 14.75;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T008', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T008;

  -- --------------------------------------------------------------------------------------------
  -- T009  Status enquiry
  --        group ACC, applies to all products, channel phone, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T009 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 12.25;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T009', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T009;

  -- --------------------------------------------------------------------------------------------
  -- T010  Unpaid cheque returned
  --        group RET, applies to savings products, channel phone, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T010 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 8.25;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T010', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T010;

  -- --------------------------------------------------------------------------------------------
  -- T011  Cash withdrawn at counter, per GBP 100
  --        group BUS, applies to business products, channel branch, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T011 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 2000;
    c_band2_limit CONSTANT NUMBER := 10000;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' OR p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 0.70);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 0.60);
    ELSE
      RETURN fn_round(l_units * 0.50);
    END IF;
  END fn_fee_T011;

  -- --------------------------------------------------------------------------------------------
  -- T012  Non-sterling card purchase
  --        group CARD, applies to retail products, channel any, outside UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T012 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_rate_pct CONSTANT NUMBER := 2.75;  -- of the sterling value of the purchase
    l_fee      NUMBER;
  BEGIN
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    l_fee := fn_round(p_amount * c_rate_pct / 100);
    p_log('T012', p_product, p_amount, l_fee);
    RETURN l_fee;
  END fn_fee_T012;

  -- --------------------------------------------------------------------------------------------
  -- T013  Arranged overdraft interest
  --        group OD, applies to premium products, channel phone, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T013 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- p_amount is the overdrawn balance at end of day (positive number).
    c_ear_pct    CONSTANT NUMBER := 39.90;
    c_month_cap  CONSTANT NUMBER := 50.00;
    l_daily      NUMBER;
  BEGIN
    IF p_amount <= 0 OR p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    l_daily := fn_round(p_amount * c_ear_pct / 100 / 365);
    IF fn_month_to_date(p_product, p_txn_date) + l_daily > c_month_cap THEN
      l_daily := GREATEST(c_month_cap - fn_month_to_date(p_product, p_txn_date), 0);
    END IF;
    RETURN l_daily;
  END fn_fee_T013;

  -- --------------------------------------------------------------------------------------------
  -- T014  Cheque paid in
  --        group BUS, applies to business products, channel any, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T014 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 1.45;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T014', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T014;

  -- --------------------------------------------------------------------------------------------
  -- T015  Card replacement (lost or stolen)
  --        group CARD, applies to all products, channel phone, EEA, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T015 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 1.00;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T015', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T015;

  -- --------------------------------------------------------------------------------------------
  -- T016  Paper statement copy
  --        group ACC, applies to premium products, channel phone, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T016 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 5.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    p_log('T016', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T016;

  -- --------------------------------------------------------------------------------------------
  -- T017  Arranged overdraft interest
  --        group OD, applies to premium products, channel online, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T017 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- p_amount is the overdrawn balance at end of day (positive number).
    c_ear_pct    CONSTANT NUMBER := 39.95;
    c_month_cap  CONSTANT NUMBER := 35.00;
    l_daily      NUMBER;
  BEGIN
    IF p_amount <= 0 OR p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    l_daily := fn_round(p_amount * c_ear_pct / 100 / 365);
    IF fn_month_to_date(p_product, p_txn_date) + l_daily > c_month_cap THEN
      l_daily := GREATEST(c_month_cap - fn_month_to_date(p_product, p_txn_date), 0);
    END IF;
    RETURN l_daily;
  END fn_fee_T017;

  -- --------------------------------------------------------------------------------------------
  -- T018  Electronic payment in
  --        group BUS, applies to business products, channel online, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T018 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.25;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T018', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T018;

  -- --------------------------------------------------------------------------------------------
  -- T019  CHAPS outward payment
  --        group PAY, applies to premium products, channel branch, rest of world, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T019 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 25.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T019', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T019;

  -- --------------------------------------------------------------------------------------------
  -- T020  Banker's draft
  --        group ACC, applies to business products, channel app, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T020 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 10.00;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T020', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T020;

  -- --------------------------------------------------------------------------------------------
  -- T021  Stopped cheque
  --        group RET, applies to premium products, channel any, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T021 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 9.75;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T021', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T021;

  -- --------------------------------------------------------------------------------------------
  -- T022  Monthly account fee
  --        group BUS, applies to business products, channel branch, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T022 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 6.50;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T022', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T022;

  -- --------------------------------------------------------------------------------------------
  -- T023  International payment SWIFT (SHA)
  --        group PAY, applies to all products, channel online, EEA, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T023 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 15.50;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T023', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T023;

  -- --------------------------------------------------------------------------------------------
  -- T024  Safe custody item
  --        group ACC, applies to business products, channel app, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T024 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 40.25;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T024', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T024;

  -- --------------------------------------------------------------------------------------------
  -- T025  Cash paid in, per GBP 100
  --        group BUS, applies to business products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T025 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 2000;
    c_band2_limit CONSTANT NUMBER := 10000;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' OR p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 0.45);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 0.35);
    ELSE
      RETURN fn_round(l_units * 0.25);
    END IF;
  END fn_fee_T025;

  -- --------------------------------------------------------------------------------------------
  -- T026  Non-sterling cash withdrawal
  --        group CARD, applies to business products, channel online, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T026 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_rate_pct CONSTANT NUMBER := 2.99;
    c_min_fee  CONSTANT NUMBER := 2.00;
    c_max_fee  CONSTANT NUMBER := 25.00;
    l_fee      NUMBER;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;  -- earlier rate row applies
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_fee := fn_round(p_amount * c_rate_pct / 100);
    l_fee := GREATEST(l_fee, c_min_fee);
    l_fee := LEAST(l_fee, c_max_fee);
    p_log('T026', p_product, p_amount, l_fee);
    RETURN l_fee;
  END fn_fee_T026;

  -- --------------------------------------------------------------------------------------------
  -- T027  SEPA credit transfer
  --        group PAY, applies to retail products, channel phone, rest of world, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T027 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 4.50;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T027', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T027;

  -- --------------------------------------------------------------------------------------------
  -- T028  Arranged overdraft interest
  --        group OD, applies to retail products, channel app, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T028 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- p_amount is the overdrawn balance at end of day (positive number).
    c_ear_pct    CONSTANT NUMBER := 39.90;
    c_month_cap  CONSTANT NUMBER := 25.00;
    l_daily      NUMBER;
  BEGIN
    IF p_amount <= 0 OR p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    l_daily := fn_round(p_amount * c_ear_pct / 100 / 365);
    IF fn_month_to_date(p_product, p_txn_date) + l_daily > c_month_cap THEN
      l_daily := GREATEST(c_month_cap - fn_month_to_date(p_product, p_txn_date), 0);
    END IF;
    RETURN l_daily;
  END fn_fee_T028;

  -- --------------------------------------------------------------------------------------------
  -- T029  Cheque paid in
  --        group BUS, applies to business products, channel any, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T029 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 1.45;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T029', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T029;

  -- --------------------------------------------------------------------------------------------
  -- T030  Credit card cash advance
  --        group CARD, applies to premium products, channel branch, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T030 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_rate_pct CONSTANT NUMBER := 3.10;
    c_min_fee  CONSTANT NUMBER := 2.00;
    c_max_fee  CONSTANT NUMBER := 50.00;
    l_fee      NUMBER;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;  -- earlier rate row applies
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    l_fee := fn_round(p_amount * c_rate_pct / 100);
    l_fee := GREATEST(l_fee, c_min_fee);
    l_fee := LEAST(l_fee, c_max_fee);
    p_log('T030', p_product, p_amount, l_fee);
    RETURN l_fee;
  END fn_fee_T030;

  -- --------------------------------------------------------------------------------------------
  -- T031  Incoming international payment
  --        group PAY, applies to retail products, channel phone, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T031 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 500;
    c_band2_limit CONSTANT NUMBER := 2500;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' OR p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 7.00);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 6.90);
    ELSE
      RETURN fn_round(l_units * 6.80);
    END IF;
  END fn_fee_T031;

  -- --------------------------------------------------------------------------------------------
  -- T032  Unpaid cheque returned
  --        group RET, applies to retail products, channel phone, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T032 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 8.25;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T032', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T032;

  -- --------------------------------------------------------------------------------------------
  -- T033  Electronic payment out
  --        group BUS, applies to business products, channel any, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T033 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.35;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T033', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T033;

  -- --------------------------------------------------------------------------------------------
  -- T034  International payment SWIFT (SHA)
  --        group PAY, applies to premium products, channel phone, rest of world, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T034 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 15.00;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    p_log('T034', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T034;

  -- --------------------------------------------------------------------------------------------
  -- T035  Banker's draft
  --        group ACC, applies to premium products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T035 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 10.50;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    p_log('T035', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T035;

  -- --------------------------------------------------------------------------------------------
  -- T036  Cash paid in, per GBP 100
  --        group BUS, applies to business products, channel any, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T036 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 2000;
    c_band2_limit CONSTANT NUMBER := 10000;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' OR p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 0.70);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 0.60);
    ELSE
      RETURN fn_round(l_units * 0.50);
    END IF;
  END fn_fee_T036;

  -- --------------------------------------------------------------------------------------------
  -- T037  Card replacement (lost or stolen)
  --        group CARD, applies to savings products, channel any, EEA, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T037 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.25;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T037', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T037;

  -- --------------------------------------------------------------------------------------------
  -- T038  Recall of a sent payment
  --        group PAY, applies to savings products, channel app, rest of world, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T038 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 20.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T038', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T038;

  -- --------------------------------------------------------------------------------------------
  -- T039  Arranged overdraft interest
  --        group OD, applies to premium products, channel branch, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T039 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- p_amount is the overdrawn balance at end of day (positive number).
    c_ear_pct    CONSTANT NUMBER := 39.88;
    c_month_cap  CONSTANT NUMBER := 25.00;
    l_daily      NUMBER;
  BEGIN
    IF p_amount <= 0 OR p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    l_daily := fn_round(p_amount * c_ear_pct / 100 / 365);
    IF fn_month_to_date(p_product, p_txn_date) + l_daily > c_month_cap THEN
      l_daily := GREATEST(c_month_cap - fn_month_to_date(p_product, p_txn_date), 0);
    END IF;
    RETURN l_daily;
  END fn_fee_T039;

  -- --------------------------------------------------------------------------------------------
  -- T040  Electronic payment in
  --        group BUS, applies to business products, channel any, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T040 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T040', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T040;

  -- --------------------------------------------------------------------------------------------
  -- T041  Express card delivery
  --        group CARD, applies to retail products, channel branch, rest of world, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T041 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 16.00;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    p_log('T041', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T041;

  -- --------------------------------------------------------------------------------------------
  -- T042  Recall of a sent payment
  --        group PAY, applies to savings products, channel branch, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T042 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 20.50;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T042', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T042;

  -- --------------------------------------------------------------------------------------------
  -- T043  Arranged overdraft interest
  --        group OD, applies to premium products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T043 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- p_amount is the overdrawn balance at end of day (positive number).
    c_ear_pct    CONSTANT NUMBER := 39.90;
    c_month_cap  CONSTANT NUMBER := 35.00;
    l_daily      NUMBER;
  BEGIN
    IF p_amount <= 0 OR p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    l_daily := fn_round(p_amount * c_ear_pct / 100 / 365);
    IF fn_month_to_date(p_product, p_txn_date) + l_daily > c_month_cap THEN
      l_daily := GREATEST(c_month_cap - fn_month_to_date(p_product, p_txn_date), 0);
    END IF;
    RETURN l_daily;
  END fn_fee_T043;

  -- --------------------------------------------------------------------------------------------
  -- T044  Electronic payment out
  --        group BUS, applies to business products, channel branch, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T044 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.35;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T044', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T044;

  -- --------------------------------------------------------------------------------------------
  -- T045  CHAPS outward payment
  --        group PAY, applies to business products, channel branch, EEA, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T045 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 25.50;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T045', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T045;

  -- --------------------------------------------------------------------------------------------
  -- T046  Banker's draft
  --        group ACC, applies to premium products, channel online, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T046 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 10.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T046', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T046;

  -- --------------------------------------------------------------------------------------------
  -- T047  Unpaid cheque returned
  --        group RET, applies to retail products, channel any, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T047 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 8.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    p_log('T047', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T047;

  -- --------------------------------------------------------------------------------------------
  -- T048  Cash withdrawn at counter, per GBP 100
  --        group BUS, applies to business products, channel app, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T048 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 2000;
    c_band2_limit CONSTANT NUMBER := 10000;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' OR p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 0.45);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 0.35);
    ELSE
      RETURN fn_round(l_units * 0.25);
    END IF;
  END fn_fee_T048;

  -- --------------------------------------------------------------------------------------------
  -- T049  International payment SWIFT (SHA)
  --        group PAY, applies to retail products, channel any, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T049 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 15.00;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T049', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T049;

  -- --------------------------------------------------------------------------------------------
  -- T050  Status enquiry
  --        group ACC, applies to all products, channel any, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T050 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 12.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T050', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T050;

  -- --------------------------------------------------------------------------------------------
  -- T051  Cash paid in, per GBP 100
  --        group BUS, applies to business products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T051 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 1000;
    c_band2_limit CONSTANT NUMBER := 5000;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' OR p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 0.70);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 0.60);
    ELSE
      RETURN fn_round(l_units * 0.50);
    END IF;
  END fn_fee_T051;

  -- --------------------------------------------------------------------------------------------
  -- T052  Non-sterling cash withdrawal
  --        group CARD, applies to retail products, channel app, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T052 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_rate_pct CONSTANT NUMBER := 2.99;
    c_min_fee  CONSTANT NUMBER := 3.00;
    c_max_fee  CONSTANT NUMBER := 50.00;
    l_fee      NUMBER;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;  -- earlier rate row applies
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    l_fee := fn_round(p_amount * c_rate_pct / 100);
    l_fee := GREATEST(l_fee, c_min_fee);
    l_fee := LEAST(l_fee, c_max_fee);
    p_log('T052', p_product, p_amount, l_fee);
    RETURN l_fee;
  END fn_fee_T052;

  -- --------------------------------------------------------------------------------------------
  -- T053  SEPA credit transfer
  --        group PAY, applies to premium products, channel app, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T053 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 3.75;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    p_log('T053', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T053;

  -- --------------------------------------------------------------------------------------------
  -- T054  Safe custody item
  --        group ACC, applies to all products, channel any, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T054 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 40.50;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T054', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T054;

  -- --------------------------------------------------------------------------------------------
  -- T055  Cheque paid in
  --        group BUS, applies to business products, channel online, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T055 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.45;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T055', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T055;

  -- --------------------------------------------------------------------------------------------
  -- T056  Credit card cash advance
  --        group CARD, applies to business products, channel any, rest of world, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T056 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_rate_pct CONSTANT NUMBER := 3.10;
    c_min_fee  CONSTANT NUMBER := 3.00;
    c_max_fee  CONSTANT NUMBER := 25.00;
    l_fee      NUMBER;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;  -- earlier rate row applies
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_fee := fn_round(p_amount * c_rate_pct / 100);
    l_fee := GREATEST(l_fee, c_min_fee);
    l_fee := LEAST(l_fee, c_max_fee);
    p_log('T056', p_product, p_amount, l_fee);
    RETURN l_fee;
  END fn_fee_T056;

  -- --------------------------------------------------------------------------------------------
  -- T057  Incoming international payment
  --        group PAY, applies to premium products, channel any, rest of world, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T057 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 2000;
    c_band2_limit CONSTANT NUMBER := 10000;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' OR p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 6.75);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 6.65);
    ELSE
      RETURN fn_round(l_units * 6.55);
    END IF;
  END fn_fee_T057;

  -- --------------------------------------------------------------------------------------------
  -- T058  Returned direct debit
  --        group RET, applies to all products, channel branch, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T058 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.00;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T058', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T058;

  -- --------------------------------------------------------------------------------------------
  -- T059  Cash withdrawn at counter, per GBP 100
  --        group BUS, applies to business products, channel phone, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T059 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 1000;
    c_band2_limit CONSTANT NUMBER := 5000;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' OR p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 1.20);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 1.10);
    ELSE
      RETURN fn_round(l_units * 1.00);
    END IF;
  END fn_fee_T059;

  -- --------------------------------------------------------------------------------------------
  -- T060  International payment SWIFT (OUR)
  --        group PAY, applies to premium products, channel branch, rest of world, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T060 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 30.25;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    p_log('T060', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T060;

  -- --------------------------------------------------------------------------------------------
  -- T061  Audit letter
  --        group ACC, applies to all products, channel branch, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T061 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 31.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T061', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T061;

  -- --------------------------------------------------------------------------------------------
  -- T062  Stopped cheque
  --        group RET, applies to retail products, channel branch, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T062 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 10.00;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T062', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T062;

  -- --------------------------------------------------------------------------------------------
  -- T063  Cash withdrawn at counter, per GBP 100
  --        group BUS, applies to business products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T063 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 1000;
    c_band2_limit CONSTANT NUMBER := 5000;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' OR p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 0.70);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 0.60);
    ELSE
      RETURN fn_round(l_units * 0.50);
    END IF;
  END fn_fee_T063;

  -- --------------------------------------------------------------------------------------------
  -- T064  Recall of a sent payment
  --        group PAY, applies to all products, channel phone, EEA, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T064 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 19.75;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T064', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T064;

  -- --------------------------------------------------------------------------------------------
  -- T065  Safe custody item
  --        group ACC, applies to retail products, channel phone, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T065 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 40.25;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T065', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T065;

  -- --------------------------------------------------------------------------------------------
  -- T066  Cash paid in, per GBP 100
  --        group BUS, applies to business products, channel online, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T066 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 500;
    c_band2_limit CONSTANT NUMBER := 2500;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' OR p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 0.70);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 0.60);
    ELSE
      RETURN fn_round(l_units * 0.50);
    END IF;
  END fn_fee_T066;

  -- --------------------------------------------------------------------------------------------
  -- T067  Express card delivery
  --        group CARD, applies to savings products, channel any, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T067 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 16.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T067', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T067;

  -- --------------------------------------------------------------------------------------------
  -- T068  Recall of a sent payment
  --        group PAY, applies to all products, channel branch, rest of world, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T068 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 20.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T068', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T068;

  -- --------------------------------------------------------------------------------------------
  -- T069  Returned direct debit
  --        group RET, applies to all products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T069 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T069', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T069;

  -- --------------------------------------------------------------------------------------------
  -- T070  Electronic payment in
  --        group BUS, applies to business products, channel online, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T070 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.75;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T070', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T070;

  -- --------------------------------------------------------------------------------------------
  -- T071  International payment SWIFT (SHA)
  --        group PAY, applies to savings products, channel app, rest of world, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T071 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 15.50;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T071', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T071;

  -- --------------------------------------------------------------------------------------------
  -- T072  Banker's draft
  --        group ACC, applies to savings products, channel app, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T072 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 9.75;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T072', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T072;

  -- --------------------------------------------------------------------------------------------
  -- T073  Stopped cheque
  --        group RET, applies to all products, channel online, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T073 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 10.50;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T073', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T073;

  -- --------------------------------------------------------------------------------------------
  -- T074  Non-sterling cash withdrawal
  --        group CARD, applies to business products, channel any, rest of world, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T074 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_rate_pct CONSTANT NUMBER := 2.99;
    c_min_fee  CONSTANT NUMBER := 0.00;
    c_max_fee  CONSTANT NUMBER := 50.00;
    l_fee      NUMBER;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;  -- earlier rate row applies
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_fee := fn_round(p_amount * c_rate_pct / 100);
    l_fee := LEAST(l_fee, c_max_fee);
    p_log('T074', p_product, p_amount, l_fee);
    RETURN l_fee;
  END fn_fee_T074;

  -- --------------------------------------------------------------------------------------------
  -- T075  International payment SWIFT (OUR)
  --        group PAY, applies to savings products, channel any, EEA, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T075 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 29.75;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T075', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T075;

  -- --------------------------------------------------------------------------------------------
  -- T076  Status enquiry
  --        group ACC, applies to all products, channel any, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T076 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 12.50;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T076', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T076;

  -- --------------------------------------------------------------------------------------------
  -- T077  Cash paid in, per GBP 100
  --        group BUS, applies to business products, channel app, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T077 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 1000;
    c_band2_limit CONSTANT NUMBER := 5000;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' OR p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 0.70);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 0.60);
    ELSE
      RETURN fn_round(l_units * 0.50);
    END IF;
  END fn_fee_T077;

  -- --------------------------------------------------------------------------------------------
  -- T078  Express card delivery
  --        group CARD, applies to all products, channel app, rest of world, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T078 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 16.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T078', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T078;

  -- --------------------------------------------------------------------------------------------
  -- T079  SEPA credit transfer
  --        group PAY, applies to savings products, channel online, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T079 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 4.50;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T079', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T079;

  -- --------------------------------------------------------------------------------------------
  -- T080  Safe custody item
  --        group ACC, applies to all products, channel phone, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T080 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 40.25;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T080', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T080;

  -- --------------------------------------------------------------------------------------------
  -- T081  Electronic payment in
  --        group BUS, applies to business products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T081 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.50;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T081', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T081;

  -- --------------------------------------------------------------------------------------------
  -- T082  CHAPS outward payment
  --        group PAY, applies to retail products, channel online, rest of world, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T082 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 25.25;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    p_log('T082', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T082;

  -- --------------------------------------------------------------------------------------------
  -- T083  Banker's draft
  --        group ACC, applies to premium products, channel any, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T083 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 10.00;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    p_log('T083', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T083;

  -- --------------------------------------------------------------------------------------------
  -- T084  Unarranged overdraft
  --        group OD, applies to retail products, channel online, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T084 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- p_amount is the overdrawn balance at end of day (positive number).
    c_ear_pct    CONSTANT NUMBER := 1.00;
    c_month_cap  CONSTANT NUMBER := 25.00;
    l_daily      NUMBER;
  BEGIN
    IF p_amount <= 0 OR p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    l_daily := fn_round(p_amount * c_ear_pct / 100 / 365);
    IF fn_month_to_date(p_product, p_txn_date) + l_daily > c_month_cap THEN
      l_daily := GREATEST(c_month_cap - fn_month_to_date(p_product, p_txn_date), 0);
    END IF;
    RETURN l_daily;
  END fn_fee_T084;

  -- --------------------------------------------------------------------------------------------
  -- T085  Cash withdrawn at counter, per GBP 100
  --        group BUS, applies to business products, channel phone, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T085 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 2000;
    c_band2_limit CONSTANT NUMBER := 10000;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' OR p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 0.70);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 0.60);
    ELSE
      RETURN fn_round(l_units * 0.50);
    END IF;
  END fn_fee_T085;

  -- --------------------------------------------------------------------------------------------
  -- T086  CHAPS outward payment
  --        group PAY, applies to all products, channel branch, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T086 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 25.25;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T086', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T086;

  -- --------------------------------------------------------------------------------------------
  -- T087  Audit letter
  --        group ACC, applies to all products, channel branch, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T087 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 30.25;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T087', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T087;

  -- --------------------------------------------------------------------------------------------
  -- T088  Cash paid in, per GBP 100
  --        group BUS, applies to business products, channel online, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T088 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 500;
    c_band2_limit CONSTANT NUMBER := 2500;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' OR p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 0.70);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 0.60);
    ELSE
      RETURN fn_round(l_units * 0.50);
    END IF;
  END fn_fee_T088;

  -- --------------------------------------------------------------------------------------------
  -- T089  Cash withdrawn at counter, per GBP 100
  --        group BUS, applies to business products, channel phone, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T089 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 500;
    c_band2_limit CONSTANT NUMBER := 2500;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' OR p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 1.70);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 1.60);
    ELSE
      RETURN fn_round(l_units * 1.50);
    END IF;
  END fn_fee_T089;

  -- --------------------------------------------------------------------------------------------
  -- T090  International payment SWIFT (OUR)
  --        group PAY, applies to savings products, channel any, EEA, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T090 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 30.00;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T090', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T090;

  -- --------------------------------------------------------------------------------------------
  -- T091  Audit letter
  --        group ACC, applies to business products, channel phone, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T091 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 30.25;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T091', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T091;

  -- --------------------------------------------------------------------------------------------
  -- T092  Cheque paid in
  --        group BUS, applies to business products, channel any, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T092 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 1.45;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T092', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T092;

  -- --------------------------------------------------------------------------------------------
  -- T093  Express card delivery
  --        group CARD, applies to business products, channel branch, EEA, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T093 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 15.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T093', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T093;

  -- --------------------------------------------------------------------------------------------
  -- T094  Recall of a sent payment
  --        group PAY, applies to business products, channel phone, rest of world, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T094 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 19.75;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T094', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T094;

  -- --------------------------------------------------------------------------------------------
  -- T095  Unarranged overdraft
  --        group OD, applies to retail products, channel app, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T095 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- p_amount is the overdrawn balance at end of day (positive number).
    c_ear_pct    CONSTANT NUMBER := 0.00;
    c_month_cap  CONSTANT NUMBER := 35.00;
    l_daily      NUMBER;
  BEGIN
    IF p_amount <= 0 OR p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    l_daily := fn_round(p_amount * c_ear_pct / 100 / 365);
    IF fn_month_to_date(p_product, p_txn_date) + l_daily > c_month_cap THEN
      l_daily := GREATEST(c_month_cap - fn_month_to_date(p_product, p_txn_date), 0);
    END IF;
    RETURN l_daily;
  END fn_fee_T095;

  -- --------------------------------------------------------------------------------------------
  -- T096  Electronic payment in
  --        group BUS, applies to business products, channel phone, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T096 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.25;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T096', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T096;

  -- --------------------------------------------------------------------------------------------
  -- T097  International payment SWIFT (SHA)
  --        group PAY, applies to all products, channel any, EEA, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T097 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 14.75;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T097', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T097;

  -- --------------------------------------------------------------------------------------------
  -- T098  Paper statement copy
  --        group ACC, applies to retail products, channel online, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T098 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 5.25;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    p_log('T098', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T098;

  -- --------------------------------------------------------------------------------------------
  -- T099  Returned direct debit
  --        group RET, applies to premium products, channel branch, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T099 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T099', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T099;

  -- --------------------------------------------------------------------------------------------
  -- T100  Cash withdrawn at counter, per GBP 100
  --        group BUS, applies to business products, channel branch, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T100 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 1000;
    c_band2_limit CONSTANT NUMBER := 5000;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' OR p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 1.20);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 1.10);
    ELSE
      RETURN fn_round(l_units * 1.00);
    END IF;
  END fn_fee_T100;

  -- --------------------------------------------------------------------------------------------
  -- T101  International payment SWIFT (SHA)
  --        group PAY, applies to savings products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T101 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 15.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T101', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T101;

  -- --------------------------------------------------------------------------------------------
  -- T102  Safe custody item
  --        group ACC, applies to business products, channel app, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T102 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 41.00;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T102', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T102;

  -- --------------------------------------------------------------------------------------------
  -- T103  Stopped cheque
  --        group RET, applies to premium products, channel phone, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T103 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 10.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    p_log('T103', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T103;

  -- --------------------------------------------------------------------------------------------
  -- T104  Card replacement (lost or stolen)
  --        group CARD, applies to retail products, channel branch, EEA, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T104 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.25;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    p_log('T104', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T104;

  -- --------------------------------------------------------------------------------------------
  -- T105  Incoming international payment
  --        group PAY, applies to retail products, channel phone, rest of world, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T105 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 500;
    c_band2_limit CONSTANT NUMBER := 2500;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' OR p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 7.00);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 6.90);
    ELSE
      RETURN fn_round(l_units * 6.80);
    END IF;
  END fn_fee_T105;

  -- --------------------------------------------------------------------------------------------
  -- T106  Unarranged overdraft
  --        group OD, applies to retail products, channel online, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T106 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- p_amount is the overdrawn balance at end of day (positive number).
    c_ear_pct    CONSTANT NUMBER := 0.50;
    c_month_cap  CONSTANT NUMBER := 35.00;
    l_daily      NUMBER;
  BEGIN
    IF p_amount <= 0 OR p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    l_daily := fn_round(p_amount * c_ear_pct / 100 / 365);
    IF fn_month_to_date(p_product, p_txn_date) + l_daily > c_month_cap THEN
      l_daily := GREATEST(c_month_cap - fn_month_to_date(p_product, p_txn_date), 0);
    END IF;
    RETURN l_daily;
  END fn_fee_T106;

  -- --------------------------------------------------------------------------------------------
  -- T107  Cheque paid in
  --        group BUS, applies to business products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T107 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.20;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T107', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T107;

  -- --------------------------------------------------------------------------------------------
  -- T108  CHAPS outward payment
  --        group PAY, applies to all products, channel any, rest of world, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T108 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 25.25;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T108', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T108;

  -- --------------------------------------------------------------------------------------------
  -- T109  Paper statement copy
  --        group ACC, applies to savings products, channel branch, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T109 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 4.75;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T109', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T109;

  -- --------------------------------------------------------------------------------------------
  -- T110  Unarranged overdraft
  --        group OD, applies to retail products, channel branch, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T110 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- p_amount is the overdrawn balance at end of day (positive number).
    c_ear_pct    CONSTANT NUMBER := 0.00;
    c_month_cap  CONSTANT NUMBER := 25.00;
    l_daily      NUMBER;
  BEGIN
    IF p_amount <= 0 OR p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    l_daily := fn_round(p_amount * c_ear_pct / 100 / 365);
    IF fn_month_to_date(p_product, p_txn_date) + l_daily > c_month_cap THEN
      l_daily := GREATEST(c_month_cap - fn_month_to_date(p_product, p_txn_date), 0);
    END IF;
    RETURN l_daily;
  END fn_fee_T110;

  -- --------------------------------------------------------------------------------------------
  -- T111  Cash withdrawn at counter, per GBP 100
  --        group BUS, applies to business products, channel online, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T111 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 1000;
    c_band2_limit CONSTANT NUMBER := 5000;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' OR p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 0.70);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 0.60);
    ELSE
      RETURN fn_round(l_units * 0.50);
    END IF;
  END fn_fee_T111;

  -- --------------------------------------------------------------------------------------------
  -- T112  CHAPS outward payment
  --        group PAY, applies to business products, channel app, EEA, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T112 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 25.00;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T112', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T112;

  -- --------------------------------------------------------------------------------------------
  -- T113  Status enquiry
  --        group ACC, applies to all products, channel phone, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T113 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 11.75;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T113', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T113;

  -- --------------------------------------------------------------------------------------------
  -- T114  Unpaid cheque returned
  --        group RET, applies to all products, channel phone, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T114 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 8.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T114', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T114;

  -- --------------------------------------------------------------------------------------------
  -- T115  Card replacement (lost or stolen)
  --        group CARD, applies to all products, channel app, EEA, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T115 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.25;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T115', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T115;

  -- --------------------------------------------------------------------------------------------
  -- T116  Recall of a sent payment
  --        group PAY, applies to all products, channel phone, EEA, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T116 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 21.00;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T116', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T116;

  -- --------------------------------------------------------------------------------------------
  -- T117  Safe custody item
  --        group ACC, applies to all products, channel phone, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T117 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 40.50;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T117', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T117;

  -- --------------------------------------------------------------------------------------------
  -- T118  Cash paid in, per GBP 100
  --        group BUS, applies to business products, channel any, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T118 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 2000;
    c_band2_limit CONSTANT NUMBER := 10000;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' OR p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 0.95);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 0.85);
    ELSE
      RETURN fn_round(l_units * 0.75);
    END IF;
  END fn_fee_T118;

  -- --------------------------------------------------------------------------------------------
  -- T119  Credit card cash advance
  --        group CARD, applies to all products, channel app, EEA, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T119 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_rate_pct CONSTANT NUMBER := 3.00;
    c_min_fee  CONSTANT NUMBER := 3.00;
    c_max_fee  CONSTANT NUMBER := 0.00;
    l_fee      NUMBER;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;  -- earlier rate row applies
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    l_fee := fn_round(p_amount * c_rate_pct / 100);
    l_fee := GREATEST(l_fee, c_min_fee);
    p_log('T119', p_product, p_amount, l_fee);
    RETURN l_fee;
  END fn_fee_T119;

  -- --------------------------------------------------------------------------------------------
  -- T120  Paper statement copy
  --        group ACC, applies to premium products, channel app, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T120 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 4.75;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    p_log('T120', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T120;

  -- --------------------------------------------------------------------------------------------
  -- T121  Arranged overdraft interest
  --        group OD, applies to premium products, channel app, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T121 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- p_amount is the overdrawn balance at end of day (positive number).
    c_ear_pct    CONSTANT NUMBER := 39.90;
    c_month_cap  CONSTANT NUMBER := 50.00;
    l_daily      NUMBER;
  BEGIN
    IF p_amount <= 0 OR p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    l_daily := fn_round(p_amount * c_ear_pct / 100 / 365);
    IF fn_month_to_date(p_product, p_txn_date) + l_daily > c_month_cap THEN
      l_daily := GREATEST(c_month_cap - fn_month_to_date(p_product, p_txn_date), 0);
    END IF;
    RETURN l_daily;
  END fn_fee_T121;

  -- --------------------------------------------------------------------------------------------
  -- T122  Monthly account fee
  --        group BUS, applies to business products, channel phone, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T122 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 6.50;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T122', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T122;

  -- --------------------------------------------------------------------------------------------
  -- T123  Credit card cash advance
  --        group CARD, applies to all products, channel branch, rest of world, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T123 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_rate_pct CONSTANT NUMBER := 3.10;
    c_min_fee  CONSTANT NUMBER := 3.00;
    c_max_fee  CONSTANT NUMBER := 50.00;
    l_fee      NUMBER;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;  -- earlier rate row applies
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    l_fee := fn_round(p_amount * c_rate_pct / 100);
    l_fee := GREATEST(l_fee, c_min_fee);
    l_fee := LEAST(l_fee, c_max_fee);
    p_log('T123', p_product, p_amount, l_fee);
    RETURN l_fee;
  END fn_fee_T123;

  -- --------------------------------------------------------------------------------------------
  -- T124  Paper statement copy
  --        group ACC, applies to all products, channel branch, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T124 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 5.00;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T124', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T124;

  -- --------------------------------------------------------------------------------------------
  -- T125  Returned direct debit
  --        group RET, applies to savings products, channel any, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T125 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 1.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T125', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T125;

  -- --------------------------------------------------------------------------------------------
  -- T126  Non-sterling cash withdrawal
  --        group CARD, applies to retail products, channel app, EEA, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T126 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_rate_pct CONSTANT NUMBER := 3.09;
    c_min_fee  CONSTANT NUMBER := 0.00;
    c_max_fee  CONSTANT NUMBER := 0.00;
    l_fee      NUMBER;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;  -- earlier rate row applies
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    l_fee := fn_round(p_amount * c_rate_pct / 100);
    p_log('T126', p_product, p_amount, l_fee);
    RETURN l_fee;
  END fn_fee_T126;

  -- --------------------------------------------------------------------------------------------
  -- T127  International payment SWIFT (OUR)
  --        group PAY, applies to savings products, channel branch, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T127 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 31.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T127', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T127;

  -- --------------------------------------------------------------------------------------------
  -- T128  Audit letter
  --        group ACC, applies to savings products, channel branch, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T128 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 29.75;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T128', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T128;

  -- --------------------------------------------------------------------------------------------
  -- T129  Cheque paid in
  --        group BUS, applies to business products, channel app, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T129 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.95;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T129', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T129;

  -- --------------------------------------------------------------------------------------------
  -- T130  Card replacement (lost or stolen)
  --        group CARD, applies to business products, channel any, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T130 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T130', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T130;

  -- --------------------------------------------------------------------------------------------
  -- T131  Incoming international payment
  --        group PAY, applies to retail products, channel online, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T131 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 500;
    c_band2_limit CONSTANT NUMBER := 2500;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' OR p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 7.50);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 7.40);
    ELSE
      RETURN fn_round(l_units * 7.30);
    END IF;
  END fn_fee_T131;

  -- --------------------------------------------------------------------------------------------
  -- T132  Unarranged overdraft
  --        group OD, applies to retail products, channel phone, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T132 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- p_amount is the overdrawn balance at end of day (positive number).
    c_ear_pct    CONSTANT NUMBER := 0.50;
    c_month_cap  CONSTANT NUMBER := 35.00;
    l_daily      NUMBER;
  BEGIN
    IF p_amount <= 0 OR p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    l_daily := fn_round(p_amount * c_ear_pct / 100 / 365);
    IF fn_month_to_date(p_product, p_txn_date) + l_daily > c_month_cap THEN
      l_daily := GREATEST(c_month_cap - fn_month_to_date(p_product, p_txn_date), 0);
    END IF;
    RETURN l_daily;
  END fn_fee_T132;

  -- --------------------------------------------------------------------------------------------
  -- T133  Cheque paid in
  --        group BUS, applies to business products, channel branch, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T133 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.20;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T133', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T133;

  -- --------------------------------------------------------------------------------------------
  -- T134  Express card delivery
  --        group CARD, applies to all products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T134 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 16.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T134', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T134;

  -- --------------------------------------------------------------------------------------------
  -- T135  Banker's draft
  --        group ACC, applies to premium products, channel phone, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T135 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 10.25;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T135', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T135;

  -- --------------------------------------------------------------------------------------------
  -- T136  Unpaid cheque returned
  --        group RET, applies to business products, channel phone, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T136 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 8.25;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T136', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T136;

  -- --------------------------------------------------------------------------------------------
  -- T137  Monthly account fee
  --        group BUS, applies to business products, channel app, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T137 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 6.25;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T137', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T137;

  -- --------------------------------------------------------------------------------------------
  -- T138  CHAPS outward payment
  --        group PAY, applies to premium products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T138 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 25.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T138', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T138;

  -- --------------------------------------------------------------------------------------------
  -- T139  Audit letter
  --        group ACC, applies to business products, channel any, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T139 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 30.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T139', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T139;

  -- --------------------------------------------------------------------------------------------
  -- T140  Cash paid in, per GBP 100
  --        group BUS, applies to business products, channel app, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T140 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 500;
    c_band2_limit CONSTANT NUMBER := 2500;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' OR p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 0.45);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 0.35);
    ELSE
      RETURN fn_round(l_units * 0.25);
    END IF;
  END fn_fee_T140;

  -- --------------------------------------------------------------------------------------------
  -- T141  Cash withdrawn at counter, per GBP 100
  --        group BUS, applies to business products, channel phone, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T141 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 1000;
    c_band2_limit CONSTANT NUMBER := 5000;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' OR p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 0.45);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 0.35);
    ELSE
      RETURN fn_round(l_units * 0.25);
    END IF;
  END fn_fee_T141;

  -- --------------------------------------------------------------------------------------------
  -- T142  SEPA credit transfer
  --        group PAY, applies to retail products, channel app, EEA, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T142 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 4.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    p_log('T142', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T142;

  -- --------------------------------------------------------------------------------------------
  -- T143  Arranged overdraft interest
  --        group OD, applies to premium products, channel any, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T143 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- p_amount is the overdrawn balance at end of day (positive number).
    c_ear_pct    CONSTANT NUMBER := 39.90;
    c_month_cap  CONSTANT NUMBER := 50.00;
    l_daily      NUMBER;
  BEGIN
    IF p_amount <= 0 OR p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    l_daily := fn_round(p_amount * c_ear_pct / 100 / 365);
    IF fn_month_to_date(p_product, p_txn_date) + l_daily > c_month_cap THEN
      l_daily := GREATEST(c_month_cap - fn_month_to_date(p_product, p_txn_date), 0);
    END IF;
    RETURN l_daily;
  END fn_fee_T143;

  -- --------------------------------------------------------------------------------------------
  -- T144  Electronic payment in
  --        group BUS, applies to business products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T144 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.50;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T144', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T144;

  -- --------------------------------------------------------------------------------------------
  -- T145  Card replacement (lost or stolen)
  --        group CARD, applies to all products, channel branch, rest of world, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T145 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.25;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T145', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T145;

  -- --------------------------------------------------------------------------------------------
  -- T146  Recall of a sent payment
  --        group PAY, applies to retail products, channel app, rest of world, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T146 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 21.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    p_log('T146', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T146;

  -- --------------------------------------------------------------------------------------------
  -- T147  Unarranged overdraft
  --        group OD, applies to premium products, channel branch, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T147 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- p_amount is the overdrawn balance at end of day (positive number).
    c_ear_pct    CONSTANT NUMBER := 1.00;
    c_month_cap  CONSTANT NUMBER := 50.00;
    l_daily      NUMBER;
  BEGIN
    IF p_amount <= 0 OR p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    l_daily := fn_round(p_amount * c_ear_pct / 100 / 365);
    IF fn_month_to_date(p_product, p_txn_date) + l_daily > c_month_cap THEN
      l_daily := GREATEST(c_month_cap - fn_month_to_date(p_product, p_txn_date), 0);
    END IF;
    RETURN l_daily;
  END fn_fee_T147;

  -- --------------------------------------------------------------------------------------------
  -- T148  Monthly account fee
  --        group BUS, applies to business products, channel online, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T148 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 7.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T148', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T148;

  -- --------------------------------------------------------------------------------------------
  -- T149  CHAPS outward payment
  --        group PAY, applies to savings products, channel branch, EEA, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T149 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 24.75;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T149', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T149;

  -- --------------------------------------------------------------------------------------------
  -- T150  Banker's draft
  --        group ACC, applies to business products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T150 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 10.25;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T150', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T150;

  -- --------------------------------------------------------------------------------------------
  -- T151  Stopped cheque
  --        group RET, applies to savings products, channel branch, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T151 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 11.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T151', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T151;

  -- --------------------------------------------------------------------------------------------
  -- T152  Cash withdrawn at counter, per GBP 100
  --        group BUS, applies to business products, channel branch, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T152 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 500;
    c_band2_limit CONSTANT NUMBER := 2500;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' OR p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 0.70);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 0.60);
    ELSE
      RETURN fn_round(l_units * 0.50);
    END IF;
  END fn_fee_T152;

  -- --------------------------------------------------------------------------------------------
  -- T153  International payment SWIFT (OUR)
  --        group PAY, applies to savings products, channel any, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T153 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 30.50;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T153', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T153;

  -- --------------------------------------------------------------------------------------------
  -- T154  Safe custody item
  --        group ACC, applies to all products, channel online, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T154 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 40.25;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T154', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T154;

  -- --------------------------------------------------------------------------------------------
  -- T155  Cheque paid in
  --        group BUS, applies to business products, channel app, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T155 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.45;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T155', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T155;

  -- --------------------------------------------------------------------------------------------
  -- T156  Card replacement (lost or stolen)
  --        group CARD, applies to business products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T156 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 1.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T156', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T156;

  -- --------------------------------------------------------------------------------------------
  -- T157  SEPA credit transfer
  --        group PAY, applies to premium products, channel branch, EEA, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T157 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 3.75;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T157', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T157;

  -- --------------------------------------------------------------------------------------------
  -- T158  Arranged overdraft interest
  --        group OD, applies to retail products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T158 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- p_amount is the overdrawn balance at end of day (positive number).
    c_ear_pct    CONSTANT NUMBER := 39.95;
    c_month_cap  CONSTANT NUMBER := 35.00;
    l_daily      NUMBER;
  BEGIN
    IF p_amount <= 0 OR p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    l_daily := fn_round(p_amount * c_ear_pct / 100 / 365);
    IF fn_month_to_date(p_product, p_txn_date) + l_daily > c_month_cap THEN
      l_daily := GREATEST(c_month_cap - fn_month_to_date(p_product, p_txn_date), 0);
    END IF;
    RETURN l_daily;
  END fn_fee_T158;

  -- --------------------------------------------------------------------------------------------
  -- T159  Electronic payment in
  --        group BUS, applies to business products, channel phone, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T159 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.00;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T159', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T159;

  -- --------------------------------------------------------------------------------------------
  -- T160  CHAPS outward payment
  --        group PAY, applies to retail products, channel any, EEA, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T160 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 25.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    p_log('T160', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T160;

  -- --------------------------------------------------------------------------------------------
  -- T161  Banker's draft
  --        group ACC, applies to premium products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T161 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 9.75;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T161', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T161;

  -- --------------------------------------------------------------------------------------------
  -- T162  Returned direct debit
  --        group RET, applies to retail products, channel app, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T162 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.50;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T162', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T162;

  -- --------------------------------------------------------------------------------------------
  -- T163  Monthly account fee
  --        group BUS, applies to business products, channel branch, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T163 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 6.25;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T163', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T163;

  -- --------------------------------------------------------------------------------------------
  -- T164  International payment SWIFT (OUR)
  --        group PAY, applies to savings products, channel app, EEA, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T164 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 31.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T164', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T164;

  -- --------------------------------------------------------------------------------------------
  -- T165  Audit letter
  --        group ACC, applies to business products, channel online, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T165 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 30.25;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T165', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T165;

  -- --------------------------------------------------------------------------------------------
  -- T166  Cash paid in, per GBP 100
  --        group BUS, applies to business products, channel online, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T166 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 2000;
    c_band2_limit CONSTANT NUMBER := 10000;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' OR p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 0.95);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 0.85);
    ELSE
      RETURN fn_round(l_units * 0.75);
    END IF;
  END fn_fee_T166;

  -- --------------------------------------------------------------------------------------------
  -- T167  Non-sterling cash withdrawal
  --        group CARD, applies to retail products, channel online, rest of world, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T167 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_rate_pct CONSTANT NUMBER := 2.99;
    c_min_fee  CONSTANT NUMBER := 3.00;
    c_max_fee  CONSTANT NUMBER := 25.00;
    l_fee      NUMBER;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;  -- earlier rate row applies
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    l_fee := fn_round(p_amount * c_rate_pct / 100);
    l_fee := GREATEST(l_fee, c_min_fee);
    l_fee := LEAST(l_fee, c_max_fee);
    p_log('T167', p_product, p_amount, l_fee);
    RETURN l_fee;
  END fn_fee_T167;

  -- --------------------------------------------------------------------------------------------
  -- T168  SEPA credit transfer
  --        group PAY, applies to savings products, channel phone, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T168 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 3.25;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T168', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T168;

  -- --------------------------------------------------------------------------------------------
  -- T169  Safe custody item
  --        group ACC, applies to savings products, channel online, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T169 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 40.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T169', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T169;

  -- --------------------------------------------------------------------------------------------
  -- T170  Cheque paid in
  --        group BUS, applies to business products, channel branch, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T170 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.45;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T170', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T170;

  -- --------------------------------------------------------------------------------------------
  -- T171  Credit card cash advance
  --        group CARD, applies to premium products, channel phone, EEA, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T171 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_rate_pct CONSTANT NUMBER := 2.98;
    c_min_fee  CONSTANT NUMBER := 3.00;
    c_max_fee  CONSTANT NUMBER := 0.00;
    l_fee      NUMBER;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;  -- earlier rate row applies
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    l_fee := fn_round(p_amount * c_rate_pct / 100);
    l_fee := GREATEST(l_fee, c_min_fee);
    p_log('T171', p_product, p_amount, l_fee);
    RETURN l_fee;
  END fn_fee_T171;

  -- --------------------------------------------------------------------------------------------
  -- T172  Recall of a sent payment
  --        group PAY, applies to all products, channel branch, rest of world, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T172 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 20.50;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T172', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T172;

  -- --------------------------------------------------------------------------------------------
  -- T173  Returned direct debit
  --        group RET, applies to savings products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T173 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.25;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T173', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T173;

  -- --------------------------------------------------------------------------------------------
  -- T174  Electronic payment in
  --        group BUS, applies to business products, channel branch, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T174 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T174', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T174;

  -- --------------------------------------------------------------------------------------------
  -- T175  Credit card cash advance
  --        group CARD, applies to business products, channel branch, rest of world, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T175 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_rate_pct CONSTANT NUMBER := 3.10;
    c_min_fee  CONSTANT NUMBER := 3.00;
    c_max_fee  CONSTANT NUMBER := 0.00;
    l_fee      NUMBER;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;  -- earlier rate row applies
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_fee := fn_round(p_amount * c_rate_pct / 100);
    l_fee := GREATEST(l_fee, c_min_fee);
    p_log('T175', p_product, p_amount, l_fee);
    RETURN l_fee;
  END fn_fee_T175;

  -- --------------------------------------------------------------------------------------------
  -- T176  Banker's draft
  --        group ACC, applies to savings products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T176 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 10.25;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T176', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T176;

  -- --------------------------------------------------------------------------------------------
  -- T177  Returned direct debit
  --        group RET, applies to all products, channel app, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T177 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.50;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T177', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T177;

  -- --------------------------------------------------------------------------------------------
  -- T178  Non-sterling cash withdrawal
  --        group CARD, applies to retail products, channel phone, EEA, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T178 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_rate_pct CONSTANT NUMBER := 2.99;
    c_min_fee  CONSTANT NUMBER := 3.00;
    c_max_fee  CONSTANT NUMBER := 0.00;
    l_fee      NUMBER;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;  -- earlier rate row applies
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    l_fee := fn_round(p_amount * c_rate_pct / 100);
    l_fee := GREATEST(l_fee, c_min_fee);
    p_log('T178', p_product, p_amount, l_fee);
    RETURN l_fee;
  END fn_fee_T178;

  -- --------------------------------------------------------------------------------------------
  -- T179  International payment SWIFT (SHA)
  --        group PAY, applies to premium products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T179 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 15.50;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T179', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T179;

  -- --------------------------------------------------------------------------------------------
  -- T180  Audit letter
  --        group ACC, applies to savings products, channel online, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T180 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 30.25;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T180', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T180;

  -- --------------------------------------------------------------------------------------------
  -- T181  Cheque paid in
  --        group BUS, applies to business products, channel online, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T181 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.70;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T181', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T181;

  -- --------------------------------------------------------------------------------------------
  -- T182  Express card delivery
  --        group CARD, applies to business products, channel online, rest of world, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T182 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 15.00;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T182', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T182;

  -- --------------------------------------------------------------------------------------------
  -- T183  Recall of a sent payment
  --        group PAY, applies to retail products, channel branch, EEA, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T183 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 20.25;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T183', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T183;

  -- --------------------------------------------------------------------------------------------
  -- T184  Unarranged overdraft
  --        group OD, applies to retail products, channel any, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T184 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- p_amount is the overdrawn balance at end of day (positive number).
    c_ear_pct    CONSTANT NUMBER := 0.00;
    c_month_cap  CONSTANT NUMBER := 50.00;
    l_daily      NUMBER;
  BEGIN
    IF p_amount <= 0 OR p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    l_daily := fn_round(p_amount * c_ear_pct / 100 / 365);
    IF fn_month_to_date(p_product, p_txn_date) + l_daily > c_month_cap THEN
      l_daily := GREATEST(c_month_cap - fn_month_to_date(p_product, p_txn_date), 0);
    END IF;
    RETURN l_daily;
  END fn_fee_T184;

  -- --------------------------------------------------------------------------------------------
  -- T185  Electronic payment out
  --        group BUS, applies to business products, channel any, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T185 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 1.35;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T185', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T185;

  -- --------------------------------------------------------------------------------------------
  -- T186  Credit card cash advance
  --        group CARD, applies to premium products, channel phone, rest of world, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T186 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_rate_pct CONSTANT NUMBER := 3.00;
    c_min_fee  CONSTANT NUMBER := 0.00;
    c_max_fee  CONSTANT NUMBER := 25.00;
    l_fee      NUMBER;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;  -- earlier rate row applies
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    l_fee := fn_round(p_amount * c_rate_pct / 100);
    l_fee := LEAST(l_fee, c_max_fee);
    p_log('T186', p_product, p_amount, l_fee);
    RETURN l_fee;
  END fn_fee_T186;

  -- --------------------------------------------------------------------------------------------
  -- T187  Banker's draft
  --        group ACC, applies to savings products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T187 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 10.50;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T187', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T187;

  -- --------------------------------------------------------------------------------------------
  -- T188  Unarranged overdraft
  --        group OD, applies to premium products, channel phone, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T188 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- p_amount is the overdrawn balance at end of day (positive number).
    c_ear_pct    CONSTANT NUMBER := 0.00;
    c_month_cap  CONSTANT NUMBER := 25.00;
    l_daily      NUMBER;
  BEGIN
    IF p_amount <= 0 OR p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    l_daily := fn_round(p_amount * c_ear_pct / 100 / 365);
    IF fn_month_to_date(p_product, p_txn_date) + l_daily > c_month_cap THEN
      l_daily := GREATEST(c_month_cap - fn_month_to_date(p_product, p_txn_date), 0);
    END IF;
    RETURN l_daily;
  END fn_fee_T188;

  -- --------------------------------------------------------------------------------------------
  -- T189  Electronic payment out
  --        group BUS, applies to business products, channel branch, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T189 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.10;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T189', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T189;

  -- --------------------------------------------------------------------------------------------
  -- T190  International payment SWIFT (SHA)
  --        group PAY, applies to savings products, channel phone, EEA, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T190 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 15.25;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T190', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T190;

  -- --------------------------------------------------------------------------------------------
  -- T191  Banker's draft
  --        group ACC, applies to retail products, channel any, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T191 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 11.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    p_log('T191', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T191;

  -- --------------------------------------------------------------------------------------------
  -- T192  Stopped cheque
  --        group RET, applies to business products, channel app, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T192 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 10.00;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T192', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T192;

  -- --------------------------------------------------------------------------------------------
  -- T193  Cash withdrawn at counter, per GBP 100
  --        group BUS, applies to business products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T193 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 500;
    c_band2_limit CONSTANT NUMBER := 2500;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' OR p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 0.95);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 0.85);
    ELSE
      RETURN fn_round(l_units * 0.75);
    END IF;
  END fn_fee_T193;

  -- --------------------------------------------------------------------------------------------
  -- T194  SEPA credit transfer
  --        group PAY, applies to all products, channel any, EEA, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T194 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 4.50;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T194', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T194;

  -- --------------------------------------------------------------------------------------------
  -- T195  Arranged overdraft interest
  --        group OD, applies to premium products, channel any, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T195 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- p_amount is the overdrawn balance at end of day (positive number).
    c_ear_pct    CONSTANT NUMBER := 39.90;
    c_month_cap  CONSTANT NUMBER := 35.00;
    l_daily      NUMBER;
  BEGIN
    IF p_amount <= 0 OR p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    l_daily := fn_round(p_amount * c_ear_pct / 100 / 365);
    IF fn_month_to_date(p_product, p_txn_date) + l_daily > c_month_cap THEN
      l_daily := GREATEST(c_month_cap - fn_month_to_date(p_product, p_txn_date), 0);
    END IF;
    RETURN l_daily;
  END fn_fee_T195;

  -- --------------------------------------------------------------------------------------------
  -- T196  Cheque paid in
  --        group BUS, applies to business products, channel app, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T196 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.20;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T196', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T196;

  -- --------------------------------------------------------------------------------------------
  -- T197  Express card delivery
  --        group CARD, applies to savings products, channel online, EEA, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T197 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 15.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T197', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T197;

  -- --------------------------------------------------------------------------------------------
  -- T198  Incoming international payment
  --        group PAY, applies to savings products, channel app, rest of world, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T198 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 500;
    c_band2_limit CONSTANT NUMBER := 2500;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' OR p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 8.00);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 7.90);
    ELSE
      RETURN fn_round(l_units * 7.80);
    END IF;
  END fn_fee_T198;

  -- --------------------------------------------------------------------------------------------
  -- T199  Unarranged overdraft
  --        group OD, applies to premium products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T199 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- p_amount is the overdrawn balance at end of day (positive number).
    c_ear_pct    CONSTANT NUMBER := 0.50;
    c_month_cap  CONSTANT NUMBER := 25.00;
    l_daily      NUMBER;
  BEGIN
    IF p_amount <= 0 OR p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    l_daily := fn_round(p_amount * c_ear_pct / 100 / 365);
    IF fn_month_to_date(p_product, p_txn_date) + l_daily > c_month_cap THEN
      l_daily := GREATEST(c_month_cap - fn_month_to_date(p_product, p_txn_date), 0);
    END IF;
    RETURN l_daily;
  END fn_fee_T199;

  -- --------------------------------------------------------------------------------------------
  -- T200  Monthly account fee
  --        group BUS, applies to business products, channel branch, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T200 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 7.50;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T200', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T200;

  -- --------------------------------------------------------------------------------------------
  -- T201  International payment SWIFT (SHA)
  --        group PAY, applies to premium products, channel any, EEA, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T201 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 16.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    p_log('T201', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T201;

  -- --------------------------------------------------------------------------------------------
  -- T202  Paper statement copy
  --        group ACC, applies to premium products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T202 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 4.75;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    p_log('T202', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T202;

  -- --------------------------------------------------------------------------------------------
  -- T203  Stopped cheque
  --        group RET, applies to all products, channel online, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T203 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 10.50;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T203', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T203;

  -- --------------------------------------------------------------------------------------------
  -- T204  Monthly account fee
  --        group BUS, applies to business products, channel any, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T204 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 6.50;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T204', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T204;

  -- --------------------------------------------------------------------------------------------
  -- T205  International payment SWIFT (OUR)
  --        group PAY, applies to business products, channel branch, EEA, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T205 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 30.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T205', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T205;

  -- --------------------------------------------------------------------------------------------
  -- T206  Status enquiry
  --        group ACC, applies to retail products, channel phone, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T206 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 12.00;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T206', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T206;

  -- --------------------------------------------------------------------------------------------
  -- T207  Stopped cheque
  --        group RET, applies to savings products, channel phone, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T207 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 11.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T207', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T207;

  -- --------------------------------------------------------------------------------------------
  -- T208  Card replacement (lost or stolen)
  --        group CARD, applies to business products, channel app, EEA, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T208 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T208', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T208;

  -- --------------------------------------------------------------------------------------------
  -- T209  Recall of a sent payment
  --        group PAY, applies to premium products, channel branch, EEA, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T209 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 20.50;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    p_log('T209', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T209;

  -- --------------------------------------------------------------------------------------------
  -- T210  Unarranged overdraft
  --        group OD, applies to retail products, channel online, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T210 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- p_amount is the overdrawn balance at end of day (positive number).
    c_ear_pct    CONSTANT NUMBER := 0.50;
    c_month_cap  CONSTANT NUMBER := 50.00;
    l_daily      NUMBER;
  BEGIN
    IF p_amount <= 0 OR p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    l_daily := fn_round(p_amount * c_ear_pct / 100 / 365);
    IF fn_month_to_date(p_product, p_txn_date) + l_daily > c_month_cap THEN
      l_daily := GREATEST(c_month_cap - fn_month_to_date(p_product, p_txn_date), 0);
    END IF;
    RETURN l_daily;
  END fn_fee_T210;

  -- --------------------------------------------------------------------------------------------
  -- T211  Electronic payment out
  --        group BUS, applies to business products, channel branch, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T211 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 1.35;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T211', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T211;

  -- --------------------------------------------------------------------------------------------
  -- T212  CHAPS outward payment
  --        group PAY, applies to business products, channel phone, rest of world, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T212 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 24.75;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T212', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T212;

  -- --------------------------------------------------------------------------------------------
  -- T213  Paper statement copy
  --        group ACC, applies to business products, channel phone, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T213 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 5.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T213', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T213;

  -- --------------------------------------------------------------------------------------------
  -- T214  Unpaid cheque returned
  --        group RET, applies to premium products, channel phone, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T214 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 8.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    p_log('T214', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T214;

  -- --------------------------------------------------------------------------------------------
  -- T215  Monthly account fee
  --        group BUS, applies to business products, channel online, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T215 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 6.50;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T215', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T215;

  -- --------------------------------------------------------------------------------------------
  -- T216  International payment SWIFT (OUR)
  --        group PAY, applies to premium products, channel any, EEA, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T216 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 30.25;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    p_log('T216', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T216;

  -- --------------------------------------------------------------------------------------------
  -- T217  Audit letter
  --        group ACC, applies to savings products, channel app, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T217 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 30.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T217', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T217;

  -- --------------------------------------------------------------------------------------------
  -- T218  Stopped cheque
  --        group RET, applies to savings products, channel any, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T218 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 10.25;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T218', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T218;

  -- --------------------------------------------------------------------------------------------
  -- T219  Cash withdrawn at counter, per GBP 100
  --        group BUS, applies to business products, channel branch, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T219 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 2000;
    c_band2_limit CONSTANT NUMBER := 10000;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' OR p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 1.20);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 1.10);
    ELSE
      RETURN fn_round(l_units * 1.00);
    END IF;
  END fn_fee_T219;

  -- --------------------------------------------------------------------------------------------
  -- T220  SEPA credit transfer
  --        group PAY, applies to retail products, channel any, rest of world, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T220 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 3.75;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    p_log('T220', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T220;

  -- --------------------------------------------------------------------------------------------
  -- T221  Arranged overdraft interest
  --        group OD, applies to retail products, channel any, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T221 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- p_amount is the overdrawn balance at end of day (positive number).
    c_ear_pct    CONSTANT NUMBER := 39.88;
    c_month_cap  CONSTANT NUMBER := 35.00;
    l_daily      NUMBER;
  BEGIN
    IF p_amount <= 0 OR p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    l_daily := fn_round(p_amount * c_ear_pct / 100 / 365);
    IF fn_month_to_date(p_product, p_txn_date) + l_daily > c_month_cap THEN
      l_daily := GREATEST(c_month_cap - fn_month_to_date(p_product, p_txn_date), 0);
    END IF;
    RETURN l_daily;
  END fn_fee_T221;

  -- --------------------------------------------------------------------------------------------
  -- T222  Cheque paid in
  --        group BUS, applies to business products, channel any, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T222 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.45;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T222', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T222;

  -- --------------------------------------------------------------------------------------------
  -- T223  Credit card cash advance
  --        group CARD, applies to savings products, channel app, rest of world, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T223 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_rate_pct CONSTANT NUMBER := 3.00;
    c_min_fee  CONSTANT NUMBER := 2.00;
    c_max_fee  CONSTANT NUMBER := 25.00;
    l_fee      NUMBER;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;  -- earlier rate row applies
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    l_fee := fn_round(p_amount * c_rate_pct / 100);
    l_fee := GREATEST(l_fee, c_min_fee);
    l_fee := LEAST(l_fee, c_max_fee);
    p_log('T223', p_product, p_amount, l_fee);
    RETURN l_fee;
  END fn_fee_T223;

  -- --------------------------------------------------------------------------------------------
  -- T224  Recall of a sent payment
  --        group PAY, applies to retail products, channel app, rest of world, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T224 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 19.75;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    p_log('T224', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T224;

  -- --------------------------------------------------------------------------------------------
  -- T225  Arranged overdraft interest
  --        group OD, applies to retail products, channel app, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T225 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- p_amount is the overdrawn balance at end of day (positive number).
    c_ear_pct    CONSTANT NUMBER := 39.95;
    c_month_cap  CONSTANT NUMBER := 35.00;
    l_daily      NUMBER;
  BEGIN
    IF p_amount <= 0 OR p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    l_daily := fn_round(p_amount * c_ear_pct / 100 / 365);
    IF fn_month_to_date(p_product, p_txn_date) + l_daily > c_month_cap THEN
      l_daily := GREATEST(c_month_cap - fn_month_to_date(p_product, p_txn_date), 0);
    END IF;
    RETURN l_daily;
  END fn_fee_T225;

  -- --------------------------------------------------------------------------------------------
  -- T226  Electronic payment in
  --        group BUS, applies to business products, channel any, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T226 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.75;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T226', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T226;

  -- --------------------------------------------------------------------------------------------
  -- T227  CHAPS outward payment
  --        group PAY, applies to business products, channel phone, EEA, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T227 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 25.25;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T227', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T227;

  -- --------------------------------------------------------------------------------------------
  -- T228  Paper statement copy
  --        group ACC, applies to all products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T228 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 6.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T228', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T228;

  -- --------------------------------------------------------------------------------------------
  -- T229  Returned direct debit
  --        group RET, applies to all products, channel branch, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T229 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 1.00;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T229', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T229;

  -- --------------------------------------------------------------------------------------------
  -- T230  Non-sterling cash withdrawal
  --        group CARD, applies to all products, channel any, EEA, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T230 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_rate_pct CONSTANT NUMBER := 2.99;
    c_min_fee  CONSTANT NUMBER := 1.50;
    c_max_fee  CONSTANT NUMBER := 25.00;
    l_fee      NUMBER;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;  -- earlier rate row applies
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    l_fee := fn_round(p_amount * c_rate_pct / 100);
    l_fee := GREATEST(l_fee, c_min_fee);
    l_fee := LEAST(l_fee, c_max_fee);
    p_log('T230', p_product, p_amount, l_fee);
    RETURN l_fee;
  END fn_fee_T230;

  -- --------------------------------------------------------------------------------------------
  -- T231  International payment SWIFT (OUR)
  --        group PAY, applies to all products, channel any, rest of world, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T231 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 31.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T231', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T231;

  -- --------------------------------------------------------------------------------------------
  -- T232  Safe custody item
  --        group ACC, applies to retail products, channel online, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T232 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 40.25;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T232', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T232;

  -- --------------------------------------------------------------------------------------------
  -- T233  Cheque paid in
  --        group BUS, applies to business products, channel any, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T233 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.95;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T233', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T233;

  -- --------------------------------------------------------------------------------------------
  -- T234  Card replacement (lost or stolen)
  --        group CARD, applies to retail products, channel online, rest of world, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T234 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 1.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    p_log('T234', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T234;

  -- --------------------------------------------------------------------------------------------
  -- T235  Incoming international payment
  --        group PAY, applies to savings products, channel app, EEA, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T235 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 2000;
    c_band2_limit CONSTANT NUMBER := 10000;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' OR p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 7.00);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 6.90);
    ELSE
      RETURN fn_round(l_units * 6.80);
    END IF;
  END fn_fee_T235;

  -- --------------------------------------------------------------------------------------------
  -- T236  Arranged overdraft interest
  --        group OD, applies to retail products, channel branch, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T236 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- p_amount is the overdrawn balance at end of day (positive number).
    c_ear_pct    CONSTANT NUMBER := 39.95;
    c_month_cap  CONSTANT NUMBER := 50.00;
    l_daily      NUMBER;
  BEGIN
    IF p_amount <= 0 OR p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    l_daily := fn_round(p_amount * c_ear_pct / 100 / 365);
    IF fn_month_to_date(p_product, p_txn_date) + l_daily > c_month_cap THEN
      l_daily := GREATEST(c_month_cap - fn_month_to_date(p_product, p_txn_date), 0);
    END IF;
    RETURN l_daily;
  END fn_fee_T236;

  -- --------------------------------------------------------------------------------------------
  -- T237  Cheque paid in
  --        group BUS, applies to business products, channel phone, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T237 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.20;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T237', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T237;

  -- --------------------------------------------------------------------------------------------
  -- T238  Credit card cash advance
  --        group CARD, applies to savings products, channel any, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T238 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_rate_pct CONSTANT NUMBER := 3.05;
    c_min_fee  CONSTANT NUMBER := 0.00;
    c_max_fee  CONSTANT NUMBER := 0.00;
    l_fee      NUMBER;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;  -- earlier rate row applies
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    l_fee := fn_round(p_amount * c_rate_pct / 100);
    p_log('T238', p_product, p_amount, l_fee);
    RETURN l_fee;
  END fn_fee_T238;

  -- --------------------------------------------------------------------------------------------
  -- T239  Paper statement copy
  --        group ACC, applies to business products, channel app, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T239 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 5.25;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T239', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T239;

  -- --------------------------------------------------------------------------------------------
  -- T240  Unarranged overdraft
  --        group OD, applies to retail products, channel any, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T240 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- p_amount is the overdrawn balance at end of day (positive number).
    c_ear_pct    CONSTANT NUMBER := 1.00;
    c_month_cap  CONSTANT NUMBER := 25.00;
    l_daily      NUMBER;
  BEGIN
    IF p_amount <= 0 OR p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    l_daily := fn_round(p_amount * c_ear_pct / 100 / 365);
    IF fn_month_to_date(p_product, p_txn_date) + l_daily > c_month_cap THEN
      l_daily := GREATEST(c_month_cap - fn_month_to_date(p_product, p_txn_date), 0);
    END IF;
    RETURN l_daily;
  END fn_fee_T240;

  -- --------------------------------------------------------------------------------------------
  -- T241  Electronic payment out
  --        group BUS, applies to business products, channel branch, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T241 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.35;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T241', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T241;

  -- --------------------------------------------------------------------------------------------
  -- T242  International payment SWIFT (OUR)
  --        group PAY, applies to retail products, channel phone, EEA, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T242 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 31.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    p_log('T242', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T242;

  -- --------------------------------------------------------------------------------------------
  -- T243  Status enquiry
  --        group ACC, applies to retail products, channel any, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T243 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 11.75;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T243', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T243;

  -- --------------------------------------------------------------------------------------------
  -- T244  Stopped cheque
  --        group RET, applies to savings products, channel any, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T244 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 10.25;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T244', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T244;

  -- --------------------------------------------------------------------------------------------
  -- T245  Cash withdrawn at counter, per GBP 100
  --        group BUS, applies to business products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T245 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 2000;
    c_band2_limit CONSTANT NUMBER := 10000;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' OR p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 1.70);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 1.60);
    ELSE
      RETURN fn_round(l_units * 1.50);
    END IF;
  END fn_fee_T245;

  -- --------------------------------------------------------------------------------------------
  -- T246  International payment SWIFT (OUR)
  --        group PAY, applies to savings products, channel any, rest of world, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T246 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 29.75;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T246', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T246;

  -- --------------------------------------------------------------------------------------------
  -- T247  Arranged overdraft interest
  --        group OD, applies to retail products, channel app, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T247 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- p_amount is the overdrawn balance at end of day (positive number).
    c_ear_pct    CONSTANT NUMBER := 40.00;
    c_month_cap  CONSTANT NUMBER := 50.00;
    l_daily      NUMBER;
  BEGIN
    IF p_amount <= 0 OR p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    l_daily := fn_round(p_amount * c_ear_pct / 100 / 365);
    IF fn_month_to_date(p_product, p_txn_date) + l_daily > c_month_cap THEN
      l_daily := GREATEST(c_month_cap - fn_month_to_date(p_product, p_txn_date), 0);
    END IF;
    RETURN l_daily;
  END fn_fee_T247;

  -- --------------------------------------------------------------------------------------------
  -- T248  Electronic payment in
  --        group BUS, applies to business products, channel branch, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T248 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.25;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T248', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T248;

  -- --------------------------------------------------------------------------------------------
  -- T249  Express card delivery
  --        group CARD, applies to retail products, channel any, rest of world, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T249 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 16.00;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T249', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T249;

  -- --------------------------------------------------------------------------------------------
  -- T250  Recall of a sent payment
  --        group PAY, applies to retail products, channel phone, EEA, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T250 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 20.00;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    p_log('T250', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T250;

  -- --------------------------------------------------------------------------------------------
  -- T251  Unarranged overdraft
  --        group OD, applies to premium products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T251 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- p_amount is the overdrawn balance at end of day (positive number).
    c_ear_pct    CONSTANT NUMBER := 0.00;
    c_month_cap  CONSTANT NUMBER := 25.00;
    l_daily      NUMBER;
  BEGIN
    IF p_amount <= 0 OR p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    l_daily := fn_round(p_amount * c_ear_pct / 100 / 365);
    IF fn_month_to_date(p_product, p_txn_date) + l_daily > c_month_cap THEN
      l_daily := GREATEST(c_month_cap - fn_month_to_date(p_product, p_txn_date), 0);
    END IF;
    RETURN l_daily;
  END fn_fee_T251;

  -- --------------------------------------------------------------------------------------------
  -- T252  Electronic payment out
  --        group BUS, applies to business products, channel app, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T252 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.35;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T252', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T252;

  -- --------------------------------------------------------------------------------------------
  -- T253  International payment SWIFT (SHA)
  --        group PAY, applies to business products, channel online, EEA, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T253 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 15.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T253', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T253;

  -- --------------------------------------------------------------------------------------------
  -- T254  Banker's draft
  --        group ACC, applies to retail products, channel online, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T254 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 10.25;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    p_log('T254', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T254;

  -- --------------------------------------------------------------------------------------------
  -- T255  Returned direct debit
  --        group RET, applies to all products, channel app, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T255 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 1.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T255', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T255;

  -- --------------------------------------------------------------------------------------------
  -- T256  Non-sterling cash withdrawal
  --        group CARD, applies to premium products, channel online, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T256 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_rate_pct CONSTANT NUMBER := 3.04;
    c_min_fee  CONSTANT NUMBER := 1.50;
    c_max_fee  CONSTANT NUMBER := 50.00;
    l_fee      NUMBER;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;  -- earlier rate row applies
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    l_fee := fn_round(p_amount * c_rate_pct / 100);
    l_fee := GREATEST(l_fee, c_min_fee);
    l_fee := LEAST(l_fee, c_max_fee);
    p_log('T256', p_product, p_amount, l_fee);
    RETURN l_fee;
  END fn_fee_T256;

  -- --------------------------------------------------------------------------------------------
  -- T257  SEPA credit transfer
  --        group PAY, applies to business products, channel phone, EEA, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T257 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 4.50;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T257', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T257;

  -- --------------------------------------------------------------------------------------------
  -- T258  Status enquiry
  --        group ACC, applies to savings products, channel phone, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T258 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 12.25;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T258', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T258;

  -- --------------------------------------------------------------------------------------------
  -- T259  Cheque paid in
  --        group BUS, applies to business products, channel app, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T259 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.45;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T259', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T259;

  -- --------------------------------------------------------------------------------------------
  -- T260  Card replacement (lost or stolen)
  --        group CARD, applies to retail products, channel online, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T260 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 1.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T260', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T260;

  -- --------------------------------------------------------------------------------------------
  -- T261  Recall of a sent payment
  --        group PAY, applies to savings products, channel app, EEA, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T261 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 20.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T261', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T261;

  -- --------------------------------------------------------------------------------------------
  -- T262  Arranged overdraft interest
  --        group OD, applies to retail products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T262 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- p_amount is the overdrawn balance at end of day (positive number).
    c_ear_pct    CONSTANT NUMBER := 39.95;
    c_month_cap  CONSTANT NUMBER := 35.00;
    l_daily      NUMBER;
  BEGIN
    IF p_amount <= 0 OR p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    l_daily := fn_round(p_amount * c_ear_pct / 100 / 365);
    IF fn_month_to_date(p_product, p_txn_date) + l_daily > c_month_cap THEN
      l_daily := GREATEST(c_month_cap - fn_month_to_date(p_product, p_txn_date), 0);
    END IF;
    RETURN l_daily;
  END fn_fee_T262;

  -- --------------------------------------------------------------------------------------------
  -- T263  Cheque paid in
  --        group BUS, applies to business products, channel branch, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T263 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.70;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T263', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T263;

  -- --------------------------------------------------------------------------------------------
  -- T264  Express card delivery
  --        group CARD, applies to savings products, channel any, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T264 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 14.75;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T264', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T264;

  -- --------------------------------------------------------------------------------------------
  -- T265  Incoming international payment
  --        group PAY, applies to savings products, channel branch, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T265 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 500;
    c_band2_limit CONSTANT NUMBER := 2500;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' OR p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 8.00);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 7.90);
    ELSE
      RETURN fn_round(l_units * 7.80);
    END IF;
  END fn_fee_T265;

  -- --------------------------------------------------------------------------------------------
  -- T266  Returned direct debit
  --        group RET, applies to business products, channel any, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T266 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T266', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T266;

  -- --------------------------------------------------------------------------------------------
  -- T267  Monthly account fee
  --        group BUS, applies to business products, channel any, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T267 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 6.50;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T267', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T267;

  -- --------------------------------------------------------------------------------------------
  -- T268  International payment SWIFT (SHA)
  --        group PAY, applies to retail products, channel any, rest of world, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T268 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 14.75;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T268', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T268;

  -- --------------------------------------------------------------------------------------------
  -- T269  Status enquiry
  --        group ACC, applies to business products, channel any, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T269 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 12.25;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T269', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T269;

  -- --------------------------------------------------------------------------------------------
  -- T270  Stopped cheque
  --        group RET, applies to premium products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T270 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 10.50;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    p_log('T270', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T270;

  -- --------------------------------------------------------------------------------------------
  -- T271  Non-sterling cash withdrawal
  --        group CARD, applies to savings products, channel phone, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T271 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_rate_pct CONSTANT NUMBER := 3.02;
    c_min_fee  CONSTANT NUMBER := 3.00;
    c_max_fee  CONSTANT NUMBER := 0.00;
    l_fee      NUMBER;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;  -- earlier rate row applies
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    l_fee := fn_round(p_amount * c_rate_pct / 100);
    l_fee := GREATEST(l_fee, c_min_fee);
    p_log('T271', p_product, p_amount, l_fee);
    RETURN l_fee;
  END fn_fee_T271;

  -- --------------------------------------------------------------------------------------------
  -- T272  Recall of a sent payment
  --        group PAY, applies to all products, channel phone, EEA, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T272 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 20.00;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T272', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T272;

  -- --------------------------------------------------------------------------------------------
  -- T273  Audit letter
  --        group ACC, applies to all products, channel any, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T273 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 30.00;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T273', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T273;

  -- --------------------------------------------------------------------------------------------
  -- T274  Cash paid in, per GBP 100
  --        group BUS, applies to business products, channel app, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T274 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 2000;
    c_band2_limit CONSTANT NUMBER := 10000;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' OR p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 0.95);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 0.85);
    ELSE
      RETURN fn_round(l_units * 0.75);
    END IF;
  END fn_fee_T274;

  -- --------------------------------------------------------------------------------------------
  -- T275  Card replacement (lost or stolen)
  --        group CARD, applies to business products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T275 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 1.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T275', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T275;

  -- --------------------------------------------------------------------------------------------
  -- T276  Incoming international payment
  --        group PAY, applies to savings products, channel branch, rest of world, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T276 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 1000;
    c_band2_limit CONSTANT NUMBER := 5000;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' OR p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 7.50);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 7.40);
    ELSE
      RETURN fn_round(l_units * 7.30);
    END IF;
  END fn_fee_T276;

  -- --------------------------------------------------------------------------------------------
  -- T277  Arranged overdraft interest
  --        group OD, applies to retail products, channel branch, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T277 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- p_amount is the overdrawn balance at end of day (positive number).
    c_ear_pct    CONSTANT NUMBER := 39.88;
    c_month_cap  CONSTANT NUMBER := 25.00;
    l_daily      NUMBER;
  BEGIN
    IF p_amount <= 0 OR p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    l_daily := fn_round(p_amount * c_ear_pct / 100 / 365);
    IF fn_month_to_date(p_product, p_txn_date) + l_daily > c_month_cap THEN
      l_daily := GREATEST(c_month_cap - fn_month_to_date(p_product, p_txn_date), 0);
    END IF;
    RETURN l_daily;
  END fn_fee_T277;

  -- --------------------------------------------------------------------------------------------
  -- T278  Electronic payment in
  --        group BUS, applies to business products, channel branch, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T278 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.50;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T278', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T278;

  -- --------------------------------------------------------------------------------------------
  -- T279  International payment SWIFT (SHA)
  --        group PAY, applies to retail products, channel branch, rest of world, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T279 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 15.50;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T279', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T279;

  -- --------------------------------------------------------------------------------------------
  -- T280  Banker's draft
  --        group ACC, applies to premium products, channel phone, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T280 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 10.50;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T280', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T280;

  -- --------------------------------------------------------------------------------------------
  -- T281  Returned direct debit
  --        group RET, applies to business products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T281 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T281', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T281;

  -- --------------------------------------------------------------------------------------------
  -- T282  Non-sterling cash withdrawal
  --        group CARD, applies to savings products, channel any, rest of world, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T282 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_rate_pct CONSTANT NUMBER := 2.99;
    c_min_fee  CONSTANT NUMBER := 0.00;
    c_max_fee  CONSTANT NUMBER := 0.00;
    l_fee      NUMBER;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;  -- earlier rate row applies
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    l_fee := fn_round(p_amount * c_rate_pct / 100);
    p_log('T282', p_product, p_amount, l_fee);
    RETURN l_fee;
  END fn_fee_T282;

  -- --------------------------------------------------------------------------------------------
  -- T283  International payment SWIFT (OUR)
  --        group PAY, applies to savings products, channel phone, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T283 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 31.00;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T283', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T283;

  -- --------------------------------------------------------------------------------------------
  -- T284  Status enquiry
  --        group ACC, applies to savings products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T284 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 12.25;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T284', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T284;

  -- --------------------------------------------------------------------------------------------
  -- T285  Cash paid in, per GBP 100
  --        group BUS, applies to business products, channel app, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T285 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 500;
    c_band2_limit CONSTANT NUMBER := 2500;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' OR p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 1.70);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 1.60);
    ELSE
      RETURN fn_round(l_units * 1.50);
    END IF;
  END fn_fee_T285;

  -- --------------------------------------------------------------------------------------------
  -- T286  Express card delivery
  --        group CARD, applies to premium products, channel phone, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T286 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 15.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T286', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T286;

  -- --------------------------------------------------------------------------------------------
  -- T287  Recall of a sent payment
  --        group PAY, applies to business products, channel branch, rest of world, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T287 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 20.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T287', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T287;

  -- --------------------------------------------------------------------------------------------
  -- T288  Unarranged overdraft
  --        group OD, applies to retail products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T288 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- p_amount is the overdrawn balance at end of day (positive number).
    c_ear_pct    CONSTANT NUMBER := 1.00;
    c_month_cap  CONSTANT NUMBER := 35.00;
    l_daily      NUMBER;
  BEGIN
    IF p_amount <= 0 OR p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    l_daily := fn_round(p_amount * c_ear_pct / 100 / 365);
    IF fn_month_to_date(p_product, p_txn_date) + l_daily > c_month_cap THEN
      l_daily := GREATEST(c_month_cap - fn_month_to_date(p_product, p_txn_date), 0);
    END IF;
    RETURN l_daily;
  END fn_fee_T288;

  -- --------------------------------------------------------------------------------------------
  -- T289  Cheque paid in
  --        group BUS, applies to business products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T289 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 1.45;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T289', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T289;

  -- --------------------------------------------------------------------------------------------
  -- T290  Express card delivery
  --        group CARD, applies to premium products, channel online, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T290 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 15.50;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T290', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T290;

  -- --------------------------------------------------------------------------------------------
  -- T291  Banker's draft
  --        group ACC, applies to business products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T291 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 10.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T291', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T291;

  -- --------------------------------------------------------------------------------------------
  -- T292  Unpaid cheque returned
  --        group RET, applies to premium products, channel any, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T292 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 7.75;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T292', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T292;

  -- --------------------------------------------------------------------------------------------
  -- T293  Electronic payment out
  --        group BUS, applies to business products, channel any, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T293 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.60;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T293', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T293;

  -- --------------------------------------------------------------------------------------------
  -- T294  CHAPS outward payment
  --        group PAY, applies to business products, channel branch, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T294 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 24.75;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T294', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T294;

  -- --------------------------------------------------------------------------------------------
  -- T295  Status enquiry
  --        group ACC, applies to all products, channel any, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T295 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 11.75;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T295', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T295;

  -- --------------------------------------------------------------------------------------------
  -- T296  Stopped cheque
  --        group RET, applies to all products, channel phone, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T296 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 10.00;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T296', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T296;

  -- --------------------------------------------------------------------------------------------
  -- T297  Cash withdrawn at counter, per GBP 100
  --        group BUS, applies to business products, channel app, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T297 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 500;
    c_band2_limit CONSTANT NUMBER := 2500;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' OR p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 0.70);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 0.60);
    ELSE
      RETURN fn_round(l_units * 0.50);
    END IF;
  END fn_fee_T297;

  -- --------------------------------------------------------------------------------------------
  -- T298  SEPA credit transfer
  --        group PAY, applies to retail products, channel online, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T298 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 3.25;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    p_log('T298', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T298;

  -- --------------------------------------------------------------------------------------------
  -- T299  Arranged overdraft interest
  --        group OD, applies to premium products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T299 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- p_amount is the overdrawn balance at end of day (positive number).
    c_ear_pct    CONSTANT NUMBER := 39.90;
    c_month_cap  CONSTANT NUMBER := 35.00;
    l_daily      NUMBER;
  BEGIN
    IF p_amount <= 0 OR p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    l_daily := fn_round(p_amount * c_ear_pct / 100 / 365);
    IF fn_month_to_date(p_product, p_txn_date) + l_daily > c_month_cap THEN
      l_daily := GREATEST(c_month_cap - fn_month_to_date(p_product, p_txn_date), 0);
    END IF;
    RETURN l_daily;
  END fn_fee_T299;

  -- --------------------------------------------------------------------------------------------
  -- T300  Cheque paid in
  --        group BUS, applies to business products, channel any, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T300 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.70;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T300', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T300;

  -- --------------------------------------------------------------------------------------------
  -- T301  Credit card cash advance
  --        group CARD, applies to all products, channel app, rest of world, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T301 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_rate_pct CONSTANT NUMBER := 3.00;
    c_min_fee  CONSTANT NUMBER := 0.00;
    c_max_fee  CONSTANT NUMBER := 0.00;
    l_fee      NUMBER;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;  -- earlier rate row applies
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    l_fee := fn_round(p_amount * c_rate_pct / 100);
    p_log('T301', p_product, p_amount, l_fee);
    RETURN l_fee;
  END fn_fee_T301;

  -- --------------------------------------------------------------------------------------------
  -- T302  Recall of a sent payment
  --        group PAY, applies to savings products, channel branch, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T302 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 19.75;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T302', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T302;

  -- --------------------------------------------------------------------------------------------
  -- T303  Unarranged overdraft
  --        group OD, applies to retail products, channel phone, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T303 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- p_amount is the overdrawn balance at end of day (positive number).
    c_ear_pct    CONSTANT NUMBER := 0.00;
    c_month_cap  CONSTANT NUMBER := 50.00;
    l_daily      NUMBER;
  BEGIN
    IF p_amount <= 0 OR p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    l_daily := fn_round(p_amount * c_ear_pct / 100 / 365);
    IF fn_month_to_date(p_product, p_txn_date) + l_daily > c_month_cap THEN
      l_daily := GREATEST(c_month_cap - fn_month_to_date(p_product, p_txn_date), 0);
    END IF;
    RETURN l_daily;
  END fn_fee_T303;

  -- --------------------------------------------------------------------------------------------
  -- T304  Electronic payment in
  --        group BUS, applies to business products, channel online, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T304 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 1.25;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T304', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T304;

  -- --------------------------------------------------------------------------------------------
  -- T305  International payment SWIFT (SHA)
  --        group PAY, applies to business products, channel app, rest of world, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T305 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 16.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T305', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T305;

  -- --------------------------------------------------------------------------------------------
  -- T306  Status enquiry
  --        group ACC, applies to premium products, channel branch, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T306 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 12.00;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    p_log('T306', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T306;

  -- --------------------------------------------------------------------------------------------
  -- T307  Returned direct debit
  --        group RET, applies to premium products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T307 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 1.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    p_log('T307', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T307;

  -- --------------------------------------------------------------------------------------------
  -- T308  Non-sterling cash withdrawal
  --        group CARD, applies to premium products, channel app, EEA, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T308 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_rate_pct CONSTANT NUMBER := 2.99;
    c_min_fee  CONSTANT NUMBER := 1.50;
    c_max_fee  CONSTANT NUMBER := 0.00;
    l_fee      NUMBER;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;  -- earlier rate row applies
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    l_fee := fn_round(p_amount * c_rate_pct / 100);
    l_fee := GREATEST(l_fee, c_min_fee);
    p_log('T308', p_product, p_amount, l_fee);
    RETURN l_fee;
  END fn_fee_T308;

  -- --------------------------------------------------------------------------------------------
  -- T309  International payment SWIFT (SHA)
  --        group PAY, applies to business products, channel any, EEA, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T309 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 15.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T309', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T309;

  -- --------------------------------------------------------------------------------------------
  -- T310  Status enquiry
  --        group ACC, applies to business products, channel any, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T310 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 12.25;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T310', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T310;

  -- --------------------------------------------------------------------------------------------
  -- T311  Stopped cheque
  --        group RET, applies to retail products, channel phone, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T311 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 10.50;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T311', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T311;

  -- --------------------------------------------------------------------------------------------
  -- T312  Card replacement (lost or stolen)
  --        group CARD, applies to savings products, channel app, rest of world, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T312 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.50;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T312', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T312;

  -- --------------------------------------------------------------------------------------------
  -- T313  Incoming international payment
  --        group PAY, applies to savings products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T313 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 500;
    c_band2_limit CONSTANT NUMBER := 2500;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' OR p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 7.25);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 7.15);
    ELSE
      RETURN fn_round(l_units * 7.05);
    END IF;
  END fn_fee_T313;

  -- --------------------------------------------------------------------------------------------
  -- T314  Unarranged overdraft
  --        group OD, applies to premium products, channel phone, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T314 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- p_amount is the overdrawn balance at end of day (positive number).
    c_ear_pct    CONSTANT NUMBER := 0.00;
    c_month_cap  CONSTANT NUMBER := 35.00;
    l_daily      NUMBER;
  BEGIN
    IF p_amount <= 0 OR p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    l_daily := fn_round(p_amount * c_ear_pct / 100 / 365);
    IF fn_month_to_date(p_product, p_txn_date) + l_daily > c_month_cap THEN
      l_daily := GREATEST(c_month_cap - fn_month_to_date(p_product, p_txn_date), 0);
    END IF;
    RETURN l_daily;
  END fn_fee_T314;

  -- --------------------------------------------------------------------------------------------
  -- T315  Cheque paid in
  --        group BUS, applies to business products, channel online, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T315 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.45;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T315', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T315;

  -- --------------------------------------------------------------------------------------------
  -- T316  Express card delivery
  --        group CARD, applies to savings products, channel any, EEA, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T316 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 15.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T316', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T316;

  -- --------------------------------------------------------------------------------------------
  -- T317  Paper statement copy
  --        group ACC, applies to savings products, channel any, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T317 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 5.50;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T317', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T317;

  -- --------------------------------------------------------------------------------------------
  -- T318  Unpaid cheque returned
  --        group RET, applies to premium products, channel online, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T318 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 8.25;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T318', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T318;

  -- --------------------------------------------------------------------------------------------
  -- T319  Cash withdrawn at counter, per GBP 100
  --        group BUS, applies to business products, channel online, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T319 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 500;
    c_band2_limit CONSTANT NUMBER := 2500;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' OR p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 0.70);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 0.60);
    ELSE
      RETURN fn_round(l_units * 0.50);
    END IF;
  END fn_fee_T319;

  -- --------------------------------------------------------------------------------------------
  -- T320  International payment SWIFT (SHA)
  --        group PAY, applies to retail products, channel any, EEA, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T320 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 15.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T320', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T320;

  -- --------------------------------------------------------------------------------------------
  -- T321  Banker's draft
  --        group ACC, applies to all products, channel app, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T321 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 9.75;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T321', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T321;

  -- --------------------------------------------------------------------------------------------
  -- T322  Unpaid cheque returned
  --        group RET, applies to savings products, channel phone, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T322 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 8.00;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T322', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T322;

  -- --------------------------------------------------------------------------------------------
  -- T323  Card replacement (lost or stolen)
  --        group CARD, applies to retail products, channel any, EEA, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T323 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.00;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T323', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T323;

  -- --------------------------------------------------------------------------------------------
  -- T324  International payment SWIFT (OUR)
  --        group PAY, applies to business products, channel app, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T324 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 30.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T324', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T324;

  -- --------------------------------------------------------------------------------------------
  -- T325  Safe custody item
  --        group ACC, applies to business products, channel app, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T325 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 40.25;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T325', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T325;

  -- --------------------------------------------------------------------------------------------
  -- T326  Cheque paid in
  --        group BUS, applies to business products, channel any, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T326 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 1.45;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T326', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T326;

  -- --------------------------------------------------------------------------------------------
  -- T327  Credit card cash advance
  --        group CARD, applies to all products, channel branch, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T327 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_rate_pct CONSTANT NUMBER := 3.00;
    c_min_fee  CONSTANT NUMBER := 3.00;
    c_max_fee  CONSTANT NUMBER := 25.00;
    l_fee      NUMBER;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;  -- earlier rate row applies
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    l_fee := fn_round(p_amount * c_rate_pct / 100);
    l_fee := GREATEST(l_fee, c_min_fee);
    l_fee := LEAST(l_fee, c_max_fee);
    p_log('T327', p_product, p_amount, l_fee);
    RETURN l_fee;
  END fn_fee_T327;

  -- --------------------------------------------------------------------------------------------
  -- T328  Paper statement copy
  --        group ACC, applies to savings products, channel online, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T328 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 5.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T328', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T328;

  -- --------------------------------------------------------------------------------------------
  -- T329  Returned direct debit
  --        group RET, applies to business products, channel app, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T329 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 1.00;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T329', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T329;

  -- --------------------------------------------------------------------------------------------
  -- T330  Electronic payment out
  --        group BUS, applies to business products, channel branch, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T330 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 1.35;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T330', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T330;

  -- --------------------------------------------------------------------------------------------
  -- T331  Credit card cash advance
  --        group CARD, applies to savings products, channel any, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T331 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_rate_pct CONSTANT NUMBER := 3.00;
    c_min_fee  CONSTANT NUMBER := 2.00;
    c_max_fee  CONSTANT NUMBER := 50.00;
    l_fee      NUMBER;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;  -- earlier rate row applies
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    l_fee := fn_round(p_amount * c_rate_pct / 100);
    l_fee := GREATEST(l_fee, c_min_fee);
    l_fee := LEAST(l_fee, c_max_fee);
    p_log('T331', p_product, p_amount, l_fee);
    RETURN l_fee;
  END fn_fee_T331;

  -- --------------------------------------------------------------------------------------------
  -- T332  Status enquiry
  --        group ACC, applies to retail products, channel any, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T332 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 12.00;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T332', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T332;

  -- --------------------------------------------------------------------------------------------
  -- T333  Returned direct debit
  --        group RET, applies to savings products, channel online, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T333 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T333', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T333;

  -- --------------------------------------------------------------------------------------------
  -- T334  Cash withdrawn at counter, per GBP 100
  --        group BUS, applies to business products, channel app, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T334 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 2000;
    c_band2_limit CONSTANT NUMBER := 10000;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' OR p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 0.45);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 0.35);
    ELSE
      RETURN fn_round(l_units * 0.25);
    END IF;
  END fn_fee_T334;

  -- --------------------------------------------------------------------------------------------
  -- T335  SEPA credit transfer
  --        group PAY, applies to business products, channel any, rest of world, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T335 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 3.75;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T335', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T335;

  -- --------------------------------------------------------------------------------------------
  -- T336  Safe custody item
  --        group ACC, applies to all products, channel any, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T336 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 40.50;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T336', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T336;

  -- --------------------------------------------------------------------------------------------
  -- T337  Cheque paid in
  --        group BUS, applies to business products, channel phone, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T337 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.20;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T337', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T337;

  -- --------------------------------------------------------------------------------------------
  -- T338  Non-sterling cash withdrawal
  --        group CARD, applies to premium products, channel branch, rest of world, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T338 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_rate_pct CONSTANT NUMBER := 3.09;
    c_min_fee  CONSTANT NUMBER := 0.00;
    c_max_fee  CONSTANT NUMBER := 0.00;
    l_fee      NUMBER;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;  -- earlier rate row applies
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    l_fee := fn_round(p_amount * c_rate_pct / 100);
    p_log('T338', p_product, p_amount, l_fee);
    RETURN l_fee;
  END fn_fee_T338;

  -- --------------------------------------------------------------------------------------------
  -- T339  Recall of a sent payment
  --        group PAY, applies to business products, channel online, EEA, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T339 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 20.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T339', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T339;

  -- --------------------------------------------------------------------------------------------
  -- T340  Unarranged overdraft
  --        group OD, applies to premium products, channel branch, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T340 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- p_amount is the overdrawn balance at end of day (positive number).
    c_ear_pct    CONSTANT NUMBER := 0.00;
    c_month_cap  CONSTANT NUMBER := 25.00;
    l_daily      NUMBER;
  BEGIN
    IF p_amount <= 0 OR p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    l_daily := fn_round(p_amount * c_ear_pct / 100 / 365);
    IF fn_month_to_date(p_product, p_txn_date) + l_daily > c_month_cap THEN
      l_daily := GREATEST(c_month_cap - fn_month_to_date(p_product, p_txn_date), 0);
    END IF;
    RETURN l_daily;
  END fn_fee_T340;

  -- --------------------------------------------------------------------------------------------
  -- T341  Electronic payment out
  --        group BUS, applies to business products, channel phone, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T341 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.10;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T341', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T341;

  -- --------------------------------------------------------------------------------------------
  -- T342  CHAPS outward payment
  --        group PAY, applies to retail products, channel app, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T342 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 26.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    p_log('T342', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T342;

  -- --------------------------------------------------------------------------------------------
  -- T343  Incoming international payment
  --        group PAY, applies to all products, channel branch, EEA, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T343 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 500;
    c_band2_limit CONSTANT NUMBER := 2500;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' OR p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 7.50);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 7.40);
    ELSE
      RETURN fn_round(l_units * 7.30);
    END IF;
  END fn_fee_T343;

  -- --------------------------------------------------------------------------------------------
  -- T344  Unpaid cheque returned
  --        group RET, applies to retail products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T344 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 8.50;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T344', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T344;

  -- --------------------------------------------------------------------------------------------
  -- T345  Cash withdrawn at counter, per GBP 100
  --        group BUS, applies to business products, channel branch, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T345 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 2000;
    c_band2_limit CONSTANT NUMBER := 10000;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' OR p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 0.70);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 0.60);
    ELSE
      RETURN fn_round(l_units * 0.50);
    END IF;
  END fn_fee_T345;

  -- --------------------------------------------------------------------------------------------
  -- T346  CHAPS outward payment
  --        group PAY, applies to retail products, channel app, EEA, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T346 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 25.50;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T346', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T346;

  -- --------------------------------------------------------------------------------------------
  -- T347  Banker's draft
  --        group ACC, applies to premium products, channel any, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T347 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 10.25;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T347', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T347;

  -- --------------------------------------------------------------------------------------------
  -- T348  Unpaid cheque returned
  --        group RET, applies to retail products, channel online, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T348 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 7.75;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    p_log('T348', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T348;

  -- --------------------------------------------------------------------------------------------
  -- T349  Cash withdrawn at counter, per GBP 100
  --        group BUS, applies to business products, channel branch, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T349 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 500;
    c_band2_limit CONSTANT NUMBER := 2500;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' OR p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 0.70);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 0.60);
    ELSE
      RETURN fn_round(l_units * 0.50);
    END IF;
  END fn_fee_T349;

  -- --------------------------------------------------------------------------------------------
  -- T350  International payment SWIFT (OUR)
  --        group PAY, applies to business products, channel any, EEA, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T350 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 29.75;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T350', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T350;

  -- --------------------------------------------------------------------------------------------
  -- T351  Arranged overdraft interest
  --        group OD, applies to retail products, channel any, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T351 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- p_amount is the overdrawn balance at end of day (positive number).
    c_ear_pct    CONSTANT NUMBER := 39.90;
    c_month_cap  CONSTANT NUMBER := 25.00;
    l_daily      NUMBER;
  BEGIN
    IF p_amount <= 0 OR p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    l_daily := fn_round(p_amount * c_ear_pct / 100 / 365);
    IF fn_month_to_date(p_product, p_txn_date) + l_daily > c_month_cap THEN
      l_daily := GREATEST(c_month_cap - fn_month_to_date(p_product, p_txn_date), 0);
    END IF;
    RETURN l_daily;
  END fn_fee_T351;

  -- --------------------------------------------------------------------------------------------
  -- T352  Electronic payment in
  --        group BUS, applies to business products, channel online, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T352 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.25;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T352', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T352;

  -- --------------------------------------------------------------------------------------------
  -- T353  Credit card cash advance
  --        group CARD, applies to all products, channel app, EEA, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T353 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_rate_pct CONSTANT NUMBER := 3.00;
    c_min_fee  CONSTANT NUMBER := 0.00;
    c_max_fee  CONSTANT NUMBER := 50.00;
    l_fee      NUMBER;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;  -- earlier rate row applies
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    l_fee := fn_round(p_amount * c_rate_pct / 100);
    l_fee := LEAST(l_fee, c_max_fee);
    p_log('T353', p_product, p_amount, l_fee);
    RETURN l_fee;
  END fn_fee_T353;

  -- --------------------------------------------------------------------------------------------
  -- T354  Paper statement copy
  --        group ACC, applies to premium products, channel app, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T354 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 5.00;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T354', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T354;

  -- --------------------------------------------------------------------------------------------
  -- T355  Returned direct debit
  --        group RET, applies to retail products, channel phone, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T355 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 1.00;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T355', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T355;

  -- --------------------------------------------------------------------------------------------
  -- T356  Electronic payment in
  --        group BUS, applies to business products, channel app, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T356 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T356', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T356;

  -- --------------------------------------------------------------------------------------------
  -- T357  CHAPS outward payment
  --        group PAY, applies to all products, channel any, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T357 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 25.25;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T357', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T357;

  -- --------------------------------------------------------------------------------------------
  -- T358  Paper statement copy
  --        group ACC, applies to premium products, channel online, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T358 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 5.00;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T358', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T358;

  -- --------------------------------------------------------------------------------------------
  -- T359  Unpaid cheque returned
  --        group RET, applies to savings products, channel phone, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T359 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 9.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T359', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T359;

  -- --------------------------------------------------------------------------------------------
  -- T360  Non-sterling cash withdrawal
  --        group CARD, applies to business products, channel any, rest of world, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T360 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_rate_pct CONSTANT NUMBER := 3.04;
    c_min_fee  CONSTANT NUMBER := 2.00;
    c_max_fee  CONSTANT NUMBER := 0.00;
    l_fee      NUMBER;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;  -- earlier rate row applies
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_fee := fn_round(p_amount * c_rate_pct / 100);
    l_fee := GREATEST(l_fee, c_min_fee);
    p_log('T360', p_product, p_amount, l_fee);
    RETURN l_fee;
  END fn_fee_T360;

  -- --------------------------------------------------------------------------------------------
  -- T361  International payment SWIFT (SHA)
  --        group PAY, applies to retail products, channel online, EEA, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T361 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 16.00;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    p_log('T361', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T361;

  -- --------------------------------------------------------------------------------------------
  -- T362  Status enquiry
  --        group ACC, applies to premium products, channel online, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T362 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 12.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T362', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T362;

  -- --------------------------------------------------------------------------------------------
  -- T363  Cash paid in, per GBP 100
  --        group BUS, applies to business products, channel any, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T363 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 2000;
    c_band2_limit CONSTANT NUMBER := 10000;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' OR p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 0.70);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 0.60);
    ELSE
      RETURN fn_round(l_units * 0.50);
    END IF;
  END fn_fee_T363;

  -- --------------------------------------------------------------------------------------------
  -- T364  Express card delivery
  --        group CARD, applies to retail products, channel app, EEA, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T364 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 14.75;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    p_log('T364', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T364;

  -- --------------------------------------------------------------------------------------------
  -- T365  SEPA credit transfer
  --        group PAY, applies to business products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T365 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 3.75;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T365', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T365;

  -- --------------------------------------------------------------------------------------------
  -- T366  Unarranged overdraft
  --        group OD, applies to premium products, channel phone, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T366 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- p_amount is the overdrawn balance at end of day (positive number).
    c_ear_pct    CONSTANT NUMBER := 0.00;
    c_month_cap  CONSTANT NUMBER := 50.00;
    l_daily      NUMBER;
  BEGIN
    IF p_amount <= 0 OR p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    l_daily := fn_round(p_amount * c_ear_pct / 100 / 365);
    IF fn_month_to_date(p_product, p_txn_date) + l_daily > c_month_cap THEN
      l_daily := GREATEST(c_month_cap - fn_month_to_date(p_product, p_txn_date), 0);
    END IF;
    RETURN l_daily;
  END fn_fee_T366;

  -- --------------------------------------------------------------------------------------------
  -- T367  Electronic payment in
  --        group BUS, applies to business products, channel online, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T367 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.50;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T367', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T367;

  -- --------------------------------------------------------------------------------------------
  -- T368  Express card delivery
  --        group CARD, applies to premium products, channel phone, EEA, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T368 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 14.75;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    p_log('T368', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T368;

  -- --------------------------------------------------------------------------------------------
  -- T369  Banker's draft
  --        group ACC, applies to all products, channel app, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T369 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 9.75;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T369', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T369;

  -- --------------------------------------------------------------------------------------------
  -- T370  Unpaid cheque returned
  --        group RET, applies to savings products, channel branch, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T370 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 8.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T370', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T370;

  -- --------------------------------------------------------------------------------------------
  -- T371  Monthly account fee
  --        group BUS, applies to business products, channel online, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T371 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 6.75;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T371', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T371;

  -- --------------------------------------------------------------------------------------------
  -- T372  International payment SWIFT (OUR)
  --        group PAY, applies to premium products, channel online, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T372 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 31.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    p_log('T372', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T372;

  -- --------------------------------------------------------------------------------------------
  -- T373  Status enquiry
  --        group ACC, applies to business products, channel any, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T373 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 12.00;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T373', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T373;

  -- --------------------------------------------------------------------------------------------
  -- T374  Stopped cheque
  --        group RET, applies to savings products, channel app, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T374 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 10.00;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T374', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T374;

  -- --------------------------------------------------------------------------------------------
  -- T375  Cash withdrawn at counter, per GBP 100
  --        group BUS, applies to business products, channel app, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T375 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 500;
    c_band2_limit CONSTANT NUMBER := 2500;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' OR p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 0.70);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 0.60);
    ELSE
      RETURN fn_round(l_units * 0.50);
    END IF;
  END fn_fee_T375;

  -- --------------------------------------------------------------------------------------------
  -- T376  International payment SWIFT (OUR)
  --        group PAY, applies to premium products, channel online, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T376 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 29.75;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T376', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T376;

  -- --------------------------------------------------------------------------------------------
  -- T377  Arranged overdraft interest
  --        group OD, applies to retail products, channel branch, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T377 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- p_amount is the overdrawn balance at end of day (positive number).
    c_ear_pct    CONSTANT NUMBER := 39.90;
    c_month_cap  CONSTANT NUMBER := 35.00;
    l_daily      NUMBER;
  BEGIN
    IF p_amount <= 0 OR p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    l_daily := fn_round(p_amount * c_ear_pct / 100 / 365);
    IF fn_month_to_date(p_product, p_txn_date) + l_daily > c_month_cap THEN
      l_daily := GREATEST(c_month_cap - fn_month_to_date(p_product, p_txn_date), 0);
    END IF;
    RETURN l_daily;
  END fn_fee_T377;

  -- --------------------------------------------------------------------------------------------
  -- T378  Cheque paid in
  --        group BUS, applies to business products, channel online, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T378 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.70;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T378', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T378;

  -- --------------------------------------------------------------------------------------------
  -- T379  Card replacement (lost or stolen)
  --        group CARD, applies to savings products, channel phone, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T379 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.25;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T379', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T379;

  -- --------------------------------------------------------------------------------------------
  -- T380  Paper statement copy
  --        group ACC, applies to business products, channel app, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T380 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 5.25;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T380', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T380;

  -- --------------------------------------------------------------------------------------------
  -- T381  Unarranged overdraft
  --        group OD, applies to retail products, channel branch, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T381 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- p_amount is the overdrawn balance at end of day (positive number).
    c_ear_pct    CONSTANT NUMBER := 0.00;
    c_month_cap  CONSTANT NUMBER := 25.00;
    l_daily      NUMBER;
  BEGIN
    IF p_amount <= 0 OR p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    l_daily := fn_round(p_amount * c_ear_pct / 100 / 365);
    IF fn_month_to_date(p_product, p_txn_date) + l_daily > c_month_cap THEN
      l_daily := GREATEST(c_month_cap - fn_month_to_date(p_product, p_txn_date), 0);
    END IF;
    RETURN l_daily;
  END fn_fee_T381;

  -- --------------------------------------------------------------------------------------------
  -- T382  Electronic payment out
  --        group BUS, applies to business products, channel phone, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T382 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.60;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T382', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T382;

  -- --------------------------------------------------------------------------------------------
  -- T383  CHAPS outward payment
  --        group PAY, applies to all products, channel online, EEA, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T383 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 25.00;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T383', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T383;

  -- --------------------------------------------------------------------------------------------
  -- T384  Paper statement copy
  --        group ACC, applies to business products, channel branch, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T384 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 5.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T384', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T384;

  -- --------------------------------------------------------------------------------------------
  -- T385  Unpaid cheque returned
  --        group RET, applies to savings products, channel phone, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T385 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 9.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T385', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T385;

  -- --------------------------------------------------------------------------------------------
  -- T386  Monthly account fee
  --        group BUS, applies to business products, channel any, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T386 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 7.50;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T386', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T386;

  -- --------------------------------------------------------------------------------------------
  -- T387  SEPA credit transfer
  --        group PAY, applies to premium products, channel app, rest of world, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T387 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 3.25;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T387', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T387;

  -- --------------------------------------------------------------------------------------------
  -- T388  Safe custody item
  --        group ACC, applies to retail products, channel online, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T388 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 39.75;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    p_log('T388', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T388;

  -- --------------------------------------------------------------------------------------------
  -- T389  Stopped cheque
  --        group RET, applies to retail products, channel any, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T389 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 10.00;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T389', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T389;

  -- --------------------------------------------------------------------------------------------
  -- T390  Card replacement (lost or stolen)
  --        group CARD, applies to savings products, channel app, EEA, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T390 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T390', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T390;

  -- --------------------------------------------------------------------------------------------
  -- T391  SEPA credit transfer
  --        group PAY, applies to savings products, channel any, EEA, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T391 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 4.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T391', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T391;

  -- --------------------------------------------------------------------------------------------
  -- T392  Safe custody item
  --        group ACC, applies to savings products, channel online, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T392 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 40.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T392', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T392;

  -- --------------------------------------------------------------------------------------------
  -- T393  Electronic payment out
  --        group BUS, applies to business products, channel branch, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T393 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 1.35;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T393', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T393;

  -- --------------------------------------------------------------------------------------------
  -- T394  Credit card cash advance
  --        group CARD, applies to business products, channel any, rest of world, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T394 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_rate_pct CONSTANT NUMBER := 2.98;
    c_min_fee  CONSTANT NUMBER := 0.00;
    c_max_fee  CONSTANT NUMBER := 50.00;
    l_fee      NUMBER;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;  -- earlier rate row applies
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_fee := fn_round(p_amount * c_rate_pct / 100);
    l_fee := LEAST(l_fee, c_max_fee);
    p_log('T394', p_product, p_amount, l_fee);
    RETURN l_fee;
  END fn_fee_T394;

  -- --------------------------------------------------------------------------------------------
  -- T395  Banker's draft
  --        group ACC, applies to savings products, channel branch, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T395 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 10.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T395', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T395;

  -- --------------------------------------------------------------------------------------------
  -- T396  Unpaid cheque returned
  --        group RET, applies to all products, channel any, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T396 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 8.00;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T396', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T396;

  -- --------------------------------------------------------------------------------------------
  -- T397  Cash withdrawn at counter, per GBP 100
  --        group BUS, applies to business products, channel phone, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T397 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 500;
    c_band2_limit CONSTANT NUMBER := 2500;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' OR p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 0.70);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 0.60);
    ELSE
      RETURN fn_round(l_units * 0.50);
    END IF;
  END fn_fee_T397;

  -- --------------------------------------------------------------------------------------------
  -- T398  CHAPS outward payment
  --        group PAY, applies to premium products, channel phone, EEA, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T398 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 25.50;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    p_log('T398', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T398;

  -- --------------------------------------------------------------------------------------------
  -- T399  Banker's draft
  --        group ACC, applies to savings products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T399 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 10.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T399', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T399;

  -- --------------------------------------------------------------------------------------------
  -- T400  Unpaid cheque returned
  --        group RET, applies to all products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T400 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 8.25;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T400', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T400;

  -- --------------------------------------------------------------------------------------------
  -- T401  Cash withdrawn at counter, per GBP 100
  --        group BUS, applies to business products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T401 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 2000;
    c_band2_limit CONSTANT NUMBER := 10000;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' OR p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 0.70);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 0.60);
    ELSE
      RETURN fn_round(l_units * 0.50);
    END IF;
  END fn_fee_T401;

  -- --------------------------------------------------------------------------------------------
  -- T402  SEPA credit transfer
  --        group PAY, applies to savings products, channel online, rest of world, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T402 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 4.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T402', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T402;

  -- --------------------------------------------------------------------------------------------
  -- T403  Audit letter
  --        group ACC, applies to savings products, channel phone, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T403 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 30.50;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T403', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T403;

  -- --------------------------------------------------------------------------------------------
  -- T404  Cash paid in, per GBP 100
  --        group BUS, applies to business products, channel app, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T404 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 2000;
    c_band2_limit CONSTANT NUMBER := 10000;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' OR p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 0.70);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 0.60);
    ELSE
      RETURN fn_round(l_units * 0.50);
    END IF;
  END fn_fee_T404;

  -- --------------------------------------------------------------------------------------------
  -- T405  Credit card cash advance
  --        group CARD, applies to premium products, channel online, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T405 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_rate_pct CONSTANT NUMBER := 3.00;
    c_min_fee  CONSTANT NUMBER := 1.50;
    c_max_fee  CONSTANT NUMBER := 0.00;
    l_fee      NUMBER;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;  -- earlier rate row applies
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    l_fee := fn_round(p_amount * c_rate_pct / 100);
    l_fee := GREATEST(l_fee, c_min_fee);
    p_log('T405', p_product, p_amount, l_fee);
    RETURN l_fee;
  END fn_fee_T405;

  -- --------------------------------------------------------------------------------------------
  -- T406  Paper statement copy
  --        group ACC, applies to all products, channel any, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T406 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 4.75;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T406', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T406;

  -- --------------------------------------------------------------------------------------------
  -- T407  Arranged overdraft interest
  --        group OD, applies to retail products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T407 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- p_amount is the overdrawn balance at end of day (positive number).
    c_ear_pct    CONSTANT NUMBER := 39.90;
    c_month_cap  CONSTANT NUMBER := 35.00;
    l_daily      NUMBER;
  BEGIN
    IF p_amount <= 0 OR p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    l_daily := fn_round(p_amount * c_ear_pct / 100 / 365);
    IF fn_month_to_date(p_product, p_txn_date) + l_daily > c_month_cap THEN
      l_daily := GREATEST(c_month_cap - fn_month_to_date(p_product, p_txn_date), 0);
    END IF;
    RETURN l_daily;
  END fn_fee_T407;

  -- --------------------------------------------------------------------------------------------
  -- T408  Electronic payment out
  --        group BUS, applies to business products, channel online, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T408 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.35;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T408', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T408;

  -- --------------------------------------------------------------------------------------------
  -- T409  CHAPS outward payment
  --        group PAY, applies to savings products, channel any, EEA, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T409 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 25.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T409', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T409;

  -- --------------------------------------------------------------------------------------------
  -- T410  Status enquiry
  --        group ACC, applies to retail products, channel branch, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T410 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 13.00;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T410', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T410;

  -- --------------------------------------------------------------------------------------------
  -- T411  Returned direct debit
  --        group RET, applies to retail products, channel phone, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T411 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.50;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T411', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T411;

  -- --------------------------------------------------------------------------------------------
  -- T412  Cash withdrawn at counter, per GBP 100
  --        group BUS, applies to business products, channel app, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T412 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 2000;
    c_band2_limit CONSTANT NUMBER := 10000;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' OR p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 1.70);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 1.60);
    ELSE
      RETURN fn_round(l_units * 1.50);
    END IF;
  END fn_fee_T412;

  -- --------------------------------------------------------------------------------------------
  -- T413  International payment SWIFT (OUR)
  --        group PAY, applies to retail products, channel online, rest of world, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T413 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 29.75;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    p_log('T413', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T413;

  -- --------------------------------------------------------------------------------------------
  -- T414  Audit letter
  --        group ACC, applies to retail products, channel branch, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T414 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 30.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T414', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T414;

  -- --------------------------------------------------------------------------------------------
  -- T415  Cash paid in, per GBP 100
  --        group BUS, applies to business products, channel any, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T415 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 2000;
    c_band2_limit CONSTANT NUMBER := 10000;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' OR p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 0.70);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 0.60);
    ELSE
      RETURN fn_round(l_units * 0.50);
    END IF;
  END fn_fee_T415;

  -- --------------------------------------------------------------------------------------------
  -- T416  Non-sterling cash withdrawal
  --        group CARD, applies to savings products, channel any, rest of world, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T416 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_rate_pct CONSTANT NUMBER := 3.04;
    c_min_fee  CONSTANT NUMBER := 1.50;
    c_max_fee  CONSTANT NUMBER := 25.00;
    l_fee      NUMBER;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;  -- earlier rate row applies
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    l_fee := fn_round(p_amount * c_rate_pct / 100);
    l_fee := GREATEST(l_fee, c_min_fee);
    l_fee := LEAST(l_fee, c_max_fee);
    p_log('T416', p_product, p_amount, l_fee);
    RETURN l_fee;
  END fn_fee_T416;

  -- --------------------------------------------------------------------------------------------
  -- T417  Non-sterling card purchase - Student Account
  --        group CARD, applies to student products, channel any, outside UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T417 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- Student Account holders pay no non-sterling purchase fee (0.00%), from 01-APR-2026.
    -- Agreed in the 2026 student pricing review; replaces T012 for product STU only.
    c_rate_pct CONSTANT NUMBER := 0.00;
  BEGIN
    IF p_product <> 'STU' THEN
      RETURN NULL;  -- not a student account: T012 applies
    END IF;
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN fn_fee_T012(p_product, p_amount, p_txn_date);
    END IF;
    p_log('T417', p_product, p_amount, fn_round(p_amount * c_rate_pct / 100));
    RETURN fn_round(p_amount * c_rate_pct / 100);
  END fn_fee_T417;

  -- --------------------------------------------------------------------------------------------
  -- T418  Arranged overdraft interest
  --        group OD, applies to retail products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T418 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- p_amount is the overdrawn balance at end of day (positive number).
    c_ear_pct    CONSTANT NUMBER := 39.88;
    c_month_cap  CONSTANT NUMBER := 50.00;
    l_daily      NUMBER;
  BEGIN
    IF p_amount <= 0 OR p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    l_daily := fn_round(p_amount * c_ear_pct / 100 / 365);
    IF fn_month_to_date(p_product, p_txn_date) + l_daily > c_month_cap THEN
      l_daily := GREATEST(c_month_cap - fn_month_to_date(p_product, p_txn_date), 0);
    END IF;
    RETURN l_daily;
  END fn_fee_T418;

  -- --------------------------------------------------------------------------------------------
  -- T419  Cheque paid in
  --        group BUS, applies to business products, channel any, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T419 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 1.45;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T419', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T419;

  -- --------------------------------------------------------------------------------------------
  -- T420  Express card delivery
  --        group CARD, applies to business products, channel phone, rest of world, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T420 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 15.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T420', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T420;

  -- --------------------------------------------------------------------------------------------
  -- T421  Paper statement copy
  --        group ACC, applies to retail products, channel branch, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T421 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 5.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    p_log('T421', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T421;

  -- --------------------------------------------------------------------------------------------
  -- T422  Unarranged overdraft
  --        group OD, applies to retail products, channel branch, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T422 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- p_amount is the overdrawn balance at end of day (positive number).
    c_ear_pct    CONSTANT NUMBER := 0.00;
    c_month_cap  CONSTANT NUMBER := 35.00;
    l_daily      NUMBER;
  BEGIN
    IF p_amount <= 0 OR p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    l_daily := fn_round(p_amount * c_ear_pct / 100 / 365);
    IF fn_month_to_date(p_product, p_txn_date) + l_daily > c_month_cap THEN
      l_daily := GREATEST(c_month_cap - fn_month_to_date(p_product, p_txn_date), 0);
    END IF;
    RETURN l_daily;
  END fn_fee_T422;

  -- --------------------------------------------------------------------------------------------
  -- T423  Cash withdrawn at counter, per GBP 100
  --        group BUS, applies to business products, channel app, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T423 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 500;
    c_band2_limit CONSTANT NUMBER := 2500;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' OR p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 0.45);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 0.35);
    ELSE
      RETURN fn_round(l_units * 0.25);
    END IF;
  END fn_fee_T423;

  -- --------------------------------------------------------------------------------------------
  -- T424  International payment SWIFT (OUR)
  --        group PAY, applies to all products, channel any, EEA, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T424 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 29.75;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T424', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T424;

  -- --------------------------------------------------------------------------------------------
  -- T425  Banker's draft
  --        group ACC, applies to savings products, channel any, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T425 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 11.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T425', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T425;

  -- --------------------------------------------------------------------------------------------
  -- T426  Cash paid in, per GBP 100
  --        group BUS, applies to business products, channel app, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T426 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 2000;
    c_band2_limit CONSTANT NUMBER := 10000;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' OR p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 0.70);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 0.60);
    ELSE
      RETURN fn_round(l_units * 0.50);
    END IF;
  END fn_fee_T426;

  -- --------------------------------------------------------------------------------------------
  -- T427  Cash withdrawn at counter, per GBP 100
  --        group BUS, applies to business products, channel any, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T427 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 2000;
    c_band2_limit CONSTANT NUMBER := 10000;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' OR p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 1.70);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 1.60);
    ELSE
      RETURN fn_round(l_units * 1.50);
    END IF;
  END fn_fee_T427;

  -- --------------------------------------------------------------------------------------------
  -- T428  Recall of a sent payment
  --        group PAY, applies to premium products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T428 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 20.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T428', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T428;

  -- --------------------------------------------------------------------------------------------
  -- T429  Safe custody item
  --        group ACC, applies to premium products, channel any, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T429 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 40.00;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    p_log('T429', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T429;

  -- --------------------------------------------------------------------------------------------
  -- T430  Electronic payment in
  --        group BUS, applies to business products, channel phone, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T430 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.50;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T430', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T430;

  -- --------------------------------------------------------------------------------------------
  -- T431  Express card delivery
  --        group CARD, applies to retail products, channel phone, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T431 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 15.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T431', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T431;

  -- --------------------------------------------------------------------------------------------
  -- T432  Recall of a sent payment
  --        group PAY, applies to premium products, channel phone, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T432 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 20.25;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    p_log('T432', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T432;

  -- --------------------------------------------------------------------------------------------
  -- T433  Unarranged overdraft
  --        group OD, applies to retail products, channel phone, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T433 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- p_amount is the overdrawn balance at end of day (positive number).
    c_ear_pct    CONSTANT NUMBER := 0.00;
    c_month_cap  CONSTANT NUMBER := 35.00;
    l_daily      NUMBER;
  BEGIN
    IF p_amount <= 0 OR p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    l_daily := fn_round(p_amount * c_ear_pct / 100 / 365);
    IF fn_month_to_date(p_product, p_txn_date) + l_daily > c_month_cap THEN
      l_daily := GREATEST(c_month_cap - fn_month_to_date(p_product, p_txn_date), 0);
    END IF;
    RETURN l_daily;
  END fn_fee_T433;

  -- --------------------------------------------------------------------------------------------
  -- T434  Electronic payment out
  --        group BUS, applies to business products, channel branch, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T434 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.10;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T434', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T434;

  -- --------------------------------------------------------------------------------------------
  -- T435  International payment SWIFT (SHA)
  --        group PAY, applies to savings products, channel online, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T435 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 16.00;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T435', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T435;

  -- --------------------------------------------------------------------------------------------
  -- T436  Status enquiry
  --        group ACC, applies to retail products, channel any, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T436 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 12.50;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T436', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T436;

  -- --------------------------------------------------------------------------------------------
  -- T437  Returned direct debit
  --        group RET, applies to business products, channel phone, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T437 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 0.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T437', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T437;

  -- --------------------------------------------------------------------------------------------
  -- T438  Non-sterling cash withdrawal
  --        group CARD, applies to business products, channel branch, rest of world, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T438 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_rate_pct CONSTANT NUMBER := 3.04;
    c_min_fee  CONSTANT NUMBER := 0.00;
    c_max_fee  CONSTANT NUMBER := 0.00;
    l_fee      NUMBER;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;  -- earlier rate row applies
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_fee := fn_round(p_amount * c_rate_pct / 100);
    p_log('T438', p_product, p_amount, l_fee);
    RETURN l_fee;
  END fn_fee_T438;

  -- --------------------------------------------------------------------------------------------
  -- T439  International payment SWIFT (SHA)
  --        group PAY, applies to premium products, channel any, EEA, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T439 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 15.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T439', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T439;

  -- --------------------------------------------------------------------------------------------
  -- T440  Audit letter
  --        group ACC, applies to savings products, channel branch, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T440 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 31.00;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T440', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T440;

  -- --------------------------------------------------------------------------------------------
  -- T441  Cash paid in, per GBP 100
  --        group BUS, applies to business products, channel any, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T441 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 500;
    c_band2_limit CONSTANT NUMBER := 2500;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' OR p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 0.45);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 0.35);
    ELSE
      RETURN fn_round(l_units * 0.25);
    END IF;
  END fn_fee_T441;

  -- --------------------------------------------------------------------------------------------
  -- T442  Express card delivery
  --        group CARD, applies to all products, channel app, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T442 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 15.25;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T442', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T442;

  -- --------------------------------------------------------------------------------------------
  -- T443  Incoming international payment
  --        group PAY, applies to premium products, channel any, rest of world, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T443 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 2000;
    c_band2_limit CONSTANT NUMBER := 10000;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' OR p_product NOT IN ('CPL') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 7.50);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 7.40);
    ELSE
      RETURN fn_round(l_units * 7.30);
    END IF;
  END fn_fee_T443;

  -- --------------------------------------------------------------------------------------------
  -- T444  Arranged overdraft interest
  --        group OD, applies to retail products, channel online, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T444 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- p_amount is the overdrawn balance at end of day (positive number).
    c_ear_pct    CONSTANT NUMBER := 40.00;
    c_month_cap  CONSTANT NUMBER := 35.00;
    l_daily      NUMBER;
  BEGIN
    IF p_amount <= 0 OR p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    l_daily := fn_round(p_amount * c_ear_pct / 100 / 365);
    IF fn_month_to_date(p_product, p_txn_date) + l_daily > c_month_cap THEN
      l_daily := GREATEST(c_month_cap - fn_month_to_date(p_product, p_txn_date), 0);
    END IF;
    RETURN l_daily;
  END fn_fee_T444;

  -- --------------------------------------------------------------------------------------------
  -- T445  Electronic payment in
  --        group BUS, applies to business products, channel branch, UK, effective 01-APR-2024
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T445 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 1.25;
  BEGIN
    IF p_txn_date < DATE '2024-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    p_log('T445', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T445;

  -- --------------------------------------------------------------------------------------------
  -- T446  Express card delivery
  --        group CARD, applies to all products, channel any, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T446 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 16.00;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('CUR', 'CPL', 'STU', 'SAV', 'ISA', 'FIX', 'BUS', 'JNR') THEN
      RETURN 0;
    END IF;
    IF p_product = 'JNR' THEN
      RETURN 0;  -- never charge junior accounts
    END IF;
    p_log('T446', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T446;

  -- --------------------------------------------------------------------------------------------
  -- T447  Paper statement copy
  --        group ACC, applies to savings products, channel any, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T447 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 4.75;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('SAV', 'ISA', 'FIX', 'JNR') THEN
      RETURN 0;
    END IF;
    p_log('T447', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T447;

  -- --------------------------------------------------------------------------------------------
  -- T448  Unarranged overdraft
  --        group OD, applies to retail products, channel any, UK, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T448 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    -- p_amount is the overdrawn balance at end of day (positive number).
    c_ear_pct    CONSTANT NUMBER := 0.25;
    c_month_cap  CONSTANT NUMBER := 50.00;
    l_daily      NUMBER;
  BEGIN
    IF p_amount <= 0 OR p_product NOT IN ('CUR', 'CPL', 'STU') THEN
      RETURN 0;
    END IF;
    l_daily := fn_round(p_amount * c_ear_pct / 100 / 365);
    IF fn_month_to_date(p_product, p_txn_date) + l_daily > c_month_cap THEN
      l_daily := GREATEST(c_month_cap - fn_month_to_date(p_product, p_txn_date), 0);
    END IF;
    RETURN l_daily;
  END fn_fee_T448;

  -- --------------------------------------------------------------------------------------------
  -- T449  Cash withdrawn at counter, per GBP 100
  --        group BUS, applies to business products, channel branch, UK, effective 01-APR-2025
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T449 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_band1_limit CONSTANT NUMBER := 2000;
    c_band2_limit CONSTANT NUMBER := 10000;
    l_units       NUMBER;
  BEGIN
    IF p_txn_date < DATE '2025-04-01' OR p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    l_units := CEIL(p_amount / 100);
    IF p_amount <= c_band1_limit THEN
      RETURN fn_round(l_units * 0.70);
    ELSIF p_amount <= c_band2_limit THEN
      RETURN fn_round(l_units * 0.60);
    ELSE
      RETURN fn_round(l_units * 0.50);
    END IF;
  END fn_fee_T449;

  -- --------------------------------------------------------------------------------------------
  -- T450  International payment SWIFT (SHA)
  --        group PAY, applies to business products, channel any, EEA, effective 01-APR-2026
  -- --------------------------------------------------------------------------------------------
  FUNCTION fn_fee_T450 (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE)
    RETURN NUMBER
  IS
    c_fee CONSTANT NUMBER := 14.75;
  BEGIN
    IF p_txn_date < DATE '2026-04-01' THEN
      RETURN NULL;
    END IF;
    IF p_product NOT IN ('BUS') THEN
      RETURN 0;
    END IF;
    IF p_product = 'CPL' THEN
      RETURN 0;  -- Current Plus: included in the package
    END IF;
    p_log('T450', p_product, p_amount, c_fee);
    RETURN c_fee;
  END fn_fee_T450;

  ==============================================================================================
  -- Card foreign-exchange fee: picks the right tariff for the product.
  ==============================================================================================
  FUNCTION fn_card_fx_fee (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE) RETURN NUMBER IS
    l_fee NUMBER;
  BEGIN
    l_fee := fn_fee_T417(p_product, p_amount, p_txn_date);  -- students first
    IF l_fee IS NULL THEN
      l_fee := fn_fee_T012(p_product, p_amount, p_txn_date);
    END IF;
    RETURN l_fee;
  END fn_card_fx_fee;

  FUNCTION fn_tariff_count RETURN PLS_INTEGER IS
  BEGIN
    RETURN c_tariff_count;
  END fn_tariff_count;

  FUNCTION fn_fee (
    p_tariff_code IN VARCHAR2,
    p_product     IN VARCHAR2,
    p_amount      IN NUMBER,
    p_txn_date    IN DATE DEFAULT TRUNC(SYSDATE)
  ) RETURN NUMBER IS
  BEGIN
    CASE p_tariff_code
      WHEN 'T001' THEN
        RETURN fn_fee_T001(p_product, p_amount, p_txn_date);
      WHEN 'T002' THEN
        RETURN fn_fee_T002(p_product, p_amount, p_txn_date);
      WHEN 'T003' THEN
        RETURN fn_fee_T003(p_product, p_amount, p_txn_date);
      WHEN 'T004' THEN
        RETURN fn_fee_T004(p_product, p_amount, p_txn_date);
      WHEN 'T005' THEN
        RETURN fn_fee_T005(p_product, p_amount, p_txn_date);
      WHEN 'T006' THEN
        RETURN fn_fee_T006(p_product, p_amount, p_txn_date);
      WHEN 'T007' THEN
        RETURN fn_fee_T007(p_product, p_amount, p_txn_date);
      WHEN 'T008' THEN
        RETURN fn_fee_T008(p_product, p_amount, p_txn_date);
      WHEN 'T009' THEN
        RETURN fn_fee_T009(p_product, p_amount, p_txn_date);
      WHEN 'T010' THEN
        RETURN fn_fee_T010(p_product, p_amount, p_txn_date);
      WHEN 'T011' THEN
        RETURN fn_fee_T011(p_product, p_amount, p_txn_date);
      WHEN 'T012' THEN
        RETURN fn_fee_T012(p_product, p_amount, p_txn_date);
      WHEN 'T013' THEN
        RETURN fn_fee_T013(p_product, p_amount, p_txn_date);
      WHEN 'T014' THEN
        RETURN fn_fee_T014(p_product, p_amount, p_txn_date);
      WHEN 'T015' THEN
        RETURN fn_fee_T015(p_product, p_amount, p_txn_date);
      WHEN 'T016' THEN
        RETURN fn_fee_T016(p_product, p_amount, p_txn_date);
      WHEN 'T017' THEN
        RETURN fn_fee_T017(p_product, p_amount, p_txn_date);
      WHEN 'T018' THEN
        RETURN fn_fee_T018(p_product, p_amount, p_txn_date);
      WHEN 'T019' THEN
        RETURN fn_fee_T019(p_product, p_amount, p_txn_date);
      WHEN 'T020' THEN
        RETURN fn_fee_T020(p_product, p_amount, p_txn_date);
      WHEN 'T021' THEN
        RETURN fn_fee_T021(p_product, p_amount, p_txn_date);
      WHEN 'T022' THEN
        RETURN fn_fee_T022(p_product, p_amount, p_txn_date);
      WHEN 'T023' THEN
        RETURN fn_fee_T023(p_product, p_amount, p_txn_date);
      WHEN 'T024' THEN
        RETURN fn_fee_T024(p_product, p_amount, p_txn_date);
      WHEN 'T025' THEN
        RETURN fn_fee_T025(p_product, p_amount, p_txn_date);
      WHEN 'T026' THEN
        RETURN fn_fee_T026(p_product, p_amount, p_txn_date);
      WHEN 'T027' THEN
        RETURN fn_fee_T027(p_product, p_amount, p_txn_date);
      WHEN 'T028' THEN
        RETURN fn_fee_T028(p_product, p_amount, p_txn_date);
      WHEN 'T029' THEN
        RETURN fn_fee_T029(p_product, p_amount, p_txn_date);
      WHEN 'T030' THEN
        RETURN fn_fee_T030(p_product, p_amount, p_txn_date);
      WHEN 'T031' THEN
        RETURN fn_fee_T031(p_product, p_amount, p_txn_date);
      WHEN 'T032' THEN
        RETURN fn_fee_T032(p_product, p_amount, p_txn_date);
      WHEN 'T033' THEN
        RETURN fn_fee_T033(p_product, p_amount, p_txn_date);
      WHEN 'T034' THEN
        RETURN fn_fee_T034(p_product, p_amount, p_txn_date);
      WHEN 'T035' THEN
        RETURN fn_fee_T035(p_product, p_amount, p_txn_date);
      WHEN 'T036' THEN
        RETURN fn_fee_T036(p_product, p_amount, p_txn_date);
      WHEN 'T037' THEN
        RETURN fn_fee_T037(p_product, p_amount, p_txn_date);
      WHEN 'T038' THEN
        RETURN fn_fee_T038(p_product, p_amount, p_txn_date);
      WHEN 'T039' THEN
        RETURN fn_fee_T039(p_product, p_amount, p_txn_date);
      WHEN 'T040' THEN
        RETURN fn_fee_T040(p_product, p_amount, p_txn_date);
      WHEN 'T041' THEN
        RETURN fn_fee_T041(p_product, p_amount, p_txn_date);
      WHEN 'T042' THEN
        RETURN fn_fee_T042(p_product, p_amount, p_txn_date);
      WHEN 'T043' THEN
        RETURN fn_fee_T043(p_product, p_amount, p_txn_date);
      WHEN 'T044' THEN
        RETURN fn_fee_T044(p_product, p_amount, p_txn_date);
      WHEN 'T045' THEN
        RETURN fn_fee_T045(p_product, p_amount, p_txn_date);
      WHEN 'T046' THEN
        RETURN fn_fee_T046(p_product, p_amount, p_txn_date);
      WHEN 'T047' THEN
        RETURN fn_fee_T047(p_product, p_amount, p_txn_date);
      WHEN 'T048' THEN
        RETURN fn_fee_T048(p_product, p_amount, p_txn_date);
      WHEN 'T049' THEN
        RETURN fn_fee_T049(p_product, p_amount, p_txn_date);
      WHEN 'T050' THEN
        RETURN fn_fee_T050(p_product, p_amount, p_txn_date);
      WHEN 'T051' THEN
        RETURN fn_fee_T051(p_product, p_amount, p_txn_date);
      WHEN 'T052' THEN
        RETURN fn_fee_T052(p_product, p_amount, p_txn_date);
      WHEN 'T053' THEN
        RETURN fn_fee_T053(p_product, p_amount, p_txn_date);
      WHEN 'T054' THEN
        RETURN fn_fee_T054(p_product, p_amount, p_txn_date);
      WHEN 'T055' THEN
        RETURN fn_fee_T055(p_product, p_amount, p_txn_date);
      WHEN 'T056' THEN
        RETURN fn_fee_T056(p_product, p_amount, p_txn_date);
      WHEN 'T057' THEN
        RETURN fn_fee_T057(p_product, p_amount, p_txn_date);
      WHEN 'T058' THEN
        RETURN fn_fee_T058(p_product, p_amount, p_txn_date);
      WHEN 'T059' THEN
        RETURN fn_fee_T059(p_product, p_amount, p_txn_date);
      WHEN 'T060' THEN
        RETURN fn_fee_T060(p_product, p_amount, p_txn_date);
      WHEN 'T061' THEN
        RETURN fn_fee_T061(p_product, p_amount, p_txn_date);
      WHEN 'T062' THEN
        RETURN fn_fee_T062(p_product, p_amount, p_txn_date);
      WHEN 'T063' THEN
        RETURN fn_fee_T063(p_product, p_amount, p_txn_date);
      WHEN 'T064' THEN
        RETURN fn_fee_T064(p_product, p_amount, p_txn_date);
      WHEN 'T065' THEN
        RETURN fn_fee_T065(p_product, p_amount, p_txn_date);
      WHEN 'T066' THEN
        RETURN fn_fee_T066(p_product, p_amount, p_txn_date);
      WHEN 'T067' THEN
        RETURN fn_fee_T067(p_product, p_amount, p_txn_date);
      WHEN 'T068' THEN
        RETURN fn_fee_T068(p_product, p_amount, p_txn_date);
      WHEN 'T069' THEN
        RETURN fn_fee_T069(p_product, p_amount, p_txn_date);
      WHEN 'T070' THEN
        RETURN fn_fee_T070(p_product, p_amount, p_txn_date);
      WHEN 'T071' THEN
        RETURN fn_fee_T071(p_product, p_amount, p_txn_date);
      WHEN 'T072' THEN
        RETURN fn_fee_T072(p_product, p_amount, p_txn_date);
      WHEN 'T073' THEN
        RETURN fn_fee_T073(p_product, p_amount, p_txn_date);
      WHEN 'T074' THEN
        RETURN fn_fee_T074(p_product, p_amount, p_txn_date);
      WHEN 'T075' THEN
        RETURN fn_fee_T075(p_product, p_amount, p_txn_date);
      WHEN 'T076' THEN
        RETURN fn_fee_T076(p_product, p_amount, p_txn_date);
      WHEN 'T077' THEN
        RETURN fn_fee_T077(p_product, p_amount, p_txn_date);
      WHEN 'T078' THEN
        RETURN fn_fee_T078(p_product, p_amount, p_txn_date);
      WHEN 'T079' THEN
        RETURN fn_fee_T079(p_product, p_amount, p_txn_date);
      WHEN 'T080' THEN
        RETURN fn_fee_T080(p_product, p_amount, p_txn_date);
      WHEN 'T081' THEN
        RETURN fn_fee_T081(p_product, p_amount, p_txn_date);
      WHEN 'T082' THEN
        RETURN fn_fee_T082(p_product, p_amount, p_txn_date);
      WHEN 'T083' THEN
        RETURN fn_fee_T083(p_product, p_amount, p_txn_date);
      WHEN 'T084' THEN
        RETURN fn_fee_T084(p_product, p_amount, p_txn_date);
      WHEN 'T085' THEN
        RETURN fn_fee_T085(p_product, p_amount, p_txn_date);
      WHEN 'T086' THEN
        RETURN fn_fee_T086(p_product, p_amount, p_txn_date);
      WHEN 'T087' THEN
        RETURN fn_fee_T087(p_product, p_amount, p_txn_date);
      WHEN 'T088' THEN
        RETURN fn_fee_T088(p_product, p_amount, p_txn_date);
      WHEN 'T089' THEN
        RETURN fn_fee_T089(p_product, p_amount, p_txn_date);
      WHEN 'T090' THEN
        RETURN fn_fee_T090(p_product, p_amount, p_txn_date);
      WHEN 'T091' THEN
        RETURN fn_fee_T091(p_product, p_amount, p_txn_date);
      WHEN 'T092' THEN
        RETURN fn_fee_T092(p_product, p_amount, p_txn_date);
      WHEN 'T093' THEN
        RETURN fn_fee_T093(p_product, p_amount, p_txn_date);
      WHEN 'T094' THEN
        RETURN fn_fee_T094(p_product, p_amount, p_txn_date);
      WHEN 'T095' THEN
        RETURN fn_fee_T095(p_product, p_amount, p_txn_date);
      WHEN 'T096' THEN
        RETURN fn_fee_T096(p_product, p_amount, p_txn_date);
      WHEN 'T097' THEN
        RETURN fn_fee_T097(p_product, p_amount, p_txn_date);
      WHEN 'T098' THEN
        RETURN fn_fee_T098(p_product, p_amount, p_txn_date);
      WHEN 'T099' THEN
        RETURN fn_fee_T099(p_product, p_amount, p_txn_date);
      WHEN 'T100' THEN
        RETURN fn_fee_T100(p_product, p_amount, p_txn_date);
      WHEN 'T101' THEN
        RETURN fn_fee_T101(p_product, p_amount, p_txn_date);
      WHEN 'T102' THEN
        RETURN fn_fee_T102(p_product, p_amount, p_txn_date);
      WHEN 'T103' THEN
        RETURN fn_fee_T103(p_product, p_amount, p_txn_date);
      WHEN 'T104' THEN
        RETURN fn_fee_T104(p_product, p_amount, p_txn_date);
      WHEN 'T105' THEN
        RETURN fn_fee_T105(p_product, p_amount, p_txn_date);
      WHEN 'T106' THEN
        RETURN fn_fee_T106(p_product, p_amount, p_txn_date);
      WHEN 'T107' THEN
        RETURN fn_fee_T107(p_product, p_amount, p_txn_date);
      WHEN 'T108' THEN
        RETURN fn_fee_T108(p_product, p_amount, p_txn_date);
      WHEN 'T109' THEN
        RETURN fn_fee_T109(p_product, p_amount, p_txn_date);
      WHEN 'T110' THEN
        RETURN fn_fee_T110(p_product, p_amount, p_txn_date);
      WHEN 'T111' THEN
        RETURN fn_fee_T111(p_product, p_amount, p_txn_date);
      WHEN 'T112' THEN
        RETURN fn_fee_T112(p_product, p_amount, p_txn_date);
      WHEN 'T113' THEN
        RETURN fn_fee_T113(p_product, p_amount, p_txn_date);
      WHEN 'T114' THEN
        RETURN fn_fee_T114(p_product, p_amount, p_txn_date);
      WHEN 'T115' THEN
        RETURN fn_fee_T115(p_product, p_amount, p_txn_date);
      WHEN 'T116' THEN
        RETURN fn_fee_T116(p_product, p_amount, p_txn_date);
      WHEN 'T117' THEN
        RETURN fn_fee_T117(p_product, p_amount, p_txn_date);
      WHEN 'T118' THEN
        RETURN fn_fee_T118(p_product, p_amount, p_txn_date);
      WHEN 'T119' THEN
        RETURN fn_fee_T119(p_product, p_amount, p_txn_date);
      WHEN 'T120' THEN
        RETURN fn_fee_T120(p_product, p_amount, p_txn_date);
      WHEN 'T121' THEN
        RETURN fn_fee_T121(p_product, p_amount, p_txn_date);
      WHEN 'T122' THEN
        RETURN fn_fee_T122(p_product, p_amount, p_txn_date);
      WHEN 'T123' THEN
        RETURN fn_fee_T123(p_product, p_amount, p_txn_date);
      WHEN 'T124' THEN
        RETURN fn_fee_T124(p_product, p_amount, p_txn_date);
      WHEN 'T125' THEN
        RETURN fn_fee_T125(p_product, p_amount, p_txn_date);
      WHEN 'T126' THEN
        RETURN fn_fee_T126(p_product, p_amount, p_txn_date);
      WHEN 'T127' THEN
        RETURN fn_fee_T127(p_product, p_amount, p_txn_date);
      WHEN 'T128' THEN
        RETURN fn_fee_T128(p_product, p_amount, p_txn_date);
      WHEN 'T129' THEN
        RETURN fn_fee_T129(p_product, p_amount, p_txn_date);
      WHEN 'T130' THEN
        RETURN fn_fee_T130(p_product, p_amount, p_txn_date);
      WHEN 'T131' THEN
        RETURN fn_fee_T131(p_product, p_amount, p_txn_date);
      WHEN 'T132' THEN
        RETURN fn_fee_T132(p_product, p_amount, p_txn_date);
      WHEN 'T133' THEN
        RETURN fn_fee_T133(p_product, p_amount, p_txn_date);
      WHEN 'T134' THEN
        RETURN fn_fee_T134(p_product, p_amount, p_txn_date);
      WHEN 'T135' THEN
        RETURN fn_fee_T135(p_product, p_amount, p_txn_date);
      WHEN 'T136' THEN
        RETURN fn_fee_T136(p_product, p_amount, p_txn_date);
      WHEN 'T137' THEN
        RETURN fn_fee_T137(p_product, p_amount, p_txn_date);
      WHEN 'T138' THEN
        RETURN fn_fee_T138(p_product, p_amount, p_txn_date);
      WHEN 'T139' THEN
        RETURN fn_fee_T139(p_product, p_amount, p_txn_date);
      WHEN 'T140' THEN
        RETURN fn_fee_T140(p_product, p_amount, p_txn_date);
      WHEN 'T141' THEN
        RETURN fn_fee_T141(p_product, p_amount, p_txn_date);
      WHEN 'T142' THEN
        RETURN fn_fee_T142(p_product, p_amount, p_txn_date);
      WHEN 'T143' THEN
        RETURN fn_fee_T143(p_product, p_amount, p_txn_date);
      WHEN 'T144' THEN
        RETURN fn_fee_T144(p_product, p_amount, p_txn_date);
      WHEN 'T145' THEN
        RETURN fn_fee_T145(p_product, p_amount, p_txn_date);
      WHEN 'T146' THEN
        RETURN fn_fee_T146(p_product, p_amount, p_txn_date);
      WHEN 'T147' THEN
        RETURN fn_fee_T147(p_product, p_amount, p_txn_date);
      WHEN 'T148' THEN
        RETURN fn_fee_T148(p_product, p_amount, p_txn_date);
      WHEN 'T149' THEN
        RETURN fn_fee_T149(p_product, p_amount, p_txn_date);
      WHEN 'T150' THEN
        RETURN fn_fee_T150(p_product, p_amount, p_txn_date);
      WHEN 'T151' THEN
        RETURN fn_fee_T151(p_product, p_amount, p_txn_date);
      WHEN 'T152' THEN
        RETURN fn_fee_T152(p_product, p_amount, p_txn_date);
      WHEN 'T153' THEN
        RETURN fn_fee_T153(p_product, p_amount, p_txn_date);
      WHEN 'T154' THEN
        RETURN fn_fee_T154(p_product, p_amount, p_txn_date);
      WHEN 'T155' THEN
        RETURN fn_fee_T155(p_product, p_amount, p_txn_date);
      WHEN 'T156' THEN
        RETURN fn_fee_T156(p_product, p_amount, p_txn_date);
      WHEN 'T157' THEN
        RETURN fn_fee_T157(p_product, p_amount, p_txn_date);
      WHEN 'T158' THEN
        RETURN fn_fee_T158(p_product, p_amount, p_txn_date);
      WHEN 'T159' THEN
        RETURN fn_fee_T159(p_product, p_amount, p_txn_date);
      WHEN 'T160' THEN
        RETURN fn_fee_T160(p_product, p_amount, p_txn_date);
      WHEN 'T161' THEN
        RETURN fn_fee_T161(p_product, p_amount, p_txn_date);
      WHEN 'T162' THEN
        RETURN fn_fee_T162(p_product, p_amount, p_txn_date);
      WHEN 'T163' THEN
        RETURN fn_fee_T163(p_product, p_amount, p_txn_date);
      WHEN 'T164' THEN
        RETURN fn_fee_T164(p_product, p_amount, p_txn_date);
      WHEN 'T165' THEN
        RETURN fn_fee_T165(p_product, p_amount, p_txn_date);
      WHEN 'T166' THEN
        RETURN fn_fee_T166(p_product, p_amount, p_txn_date);
      WHEN 'T167' THEN
        RETURN fn_fee_T167(p_product, p_amount, p_txn_date);
      WHEN 'T168' THEN
        RETURN fn_fee_T168(p_product, p_amount, p_txn_date);
      WHEN 'T169' THEN
        RETURN fn_fee_T169(p_product, p_amount, p_txn_date);
      WHEN 'T170' THEN
        RETURN fn_fee_T170(p_product, p_amount, p_txn_date);
      WHEN 'T171' THEN
        RETURN fn_fee_T171(p_product, p_amount, p_txn_date);
      WHEN 'T172' THEN
        RETURN fn_fee_T172(p_product, p_amount, p_txn_date);
      WHEN 'T173' THEN
        RETURN fn_fee_T173(p_product, p_amount, p_txn_date);
      WHEN 'T174' THEN
        RETURN fn_fee_T174(p_product, p_amount, p_txn_date);
      WHEN 'T175' THEN
        RETURN fn_fee_T175(p_product, p_amount, p_txn_date);
      WHEN 'T176' THEN
        RETURN fn_fee_T176(p_product, p_amount, p_txn_date);
      WHEN 'T177' THEN
        RETURN fn_fee_T177(p_product, p_amount, p_txn_date);
      WHEN 'T178' THEN
        RETURN fn_fee_T178(p_product, p_amount, p_txn_date);
      WHEN 'T179' THEN
        RETURN fn_fee_T179(p_product, p_amount, p_txn_date);
      WHEN 'T180' THEN
        RETURN fn_fee_T180(p_product, p_amount, p_txn_date);
      WHEN 'T181' THEN
        RETURN fn_fee_T181(p_product, p_amount, p_txn_date);
      WHEN 'T182' THEN
        RETURN fn_fee_T182(p_product, p_amount, p_txn_date);
      WHEN 'T183' THEN
        RETURN fn_fee_T183(p_product, p_amount, p_txn_date);
      WHEN 'T184' THEN
        RETURN fn_fee_T184(p_product, p_amount, p_txn_date);
      WHEN 'T185' THEN
        RETURN fn_fee_T185(p_product, p_amount, p_txn_date);
      WHEN 'T186' THEN
        RETURN fn_fee_T186(p_product, p_amount, p_txn_date);
      WHEN 'T187' THEN
        RETURN fn_fee_T187(p_product, p_amount, p_txn_date);
      WHEN 'T188' THEN
        RETURN fn_fee_T188(p_product, p_amount, p_txn_date);
      WHEN 'T189' THEN
        RETURN fn_fee_T189(p_product, p_amount, p_txn_date);
      WHEN 'T190' THEN
        RETURN fn_fee_T190(p_product, p_amount, p_txn_date);
      WHEN 'T191' THEN
        RETURN fn_fee_T191(p_product, p_amount, p_txn_date);
      WHEN 'T192' THEN
        RETURN fn_fee_T192(p_product, p_amount, p_txn_date);
      WHEN 'T193' THEN
        RETURN fn_fee_T193(p_product, p_amount, p_txn_date);
      WHEN 'T194' THEN
        RETURN fn_fee_T194(p_product, p_amount, p_txn_date);
      WHEN 'T195' THEN
        RETURN fn_fee_T195(p_product, p_amount, p_txn_date);
      WHEN 'T196' THEN
        RETURN fn_fee_T196(p_product, p_amount, p_txn_date);
      WHEN 'T197' THEN
        RETURN fn_fee_T197(p_product, p_amount, p_txn_date);
      WHEN 'T198' THEN
        RETURN fn_fee_T198(p_product, p_amount, p_txn_date);
      WHEN 'T199' THEN
        RETURN fn_fee_T199(p_product, p_amount, p_txn_date);
      WHEN 'T200' THEN
        RETURN fn_fee_T200(p_product, p_amount, p_txn_date);
      WHEN 'T201' THEN
        RETURN fn_fee_T201(p_product, p_amount, p_txn_date);
      WHEN 'T202' THEN
        RETURN fn_fee_T202(p_product, p_amount, p_txn_date);
      WHEN 'T203' THEN
        RETURN fn_fee_T203(p_product, p_amount, p_txn_date);
      WHEN 'T204' THEN
        RETURN fn_fee_T204(p_product, p_amount, p_txn_date);
      WHEN 'T205' THEN
        RETURN fn_fee_T205(p_product, p_amount, p_txn_date);
      WHEN 'T206' THEN
        RETURN fn_fee_T206(p_product, p_amount, p_txn_date);
      WHEN 'T207' THEN
        RETURN fn_fee_T207(p_product, p_amount, p_txn_date);
      WHEN 'T208' THEN
        RETURN fn_fee_T208(p_product, p_amount, p_txn_date);
      WHEN 'T209' THEN
        RETURN fn_fee_T209(p_product, p_amount, p_txn_date);
      WHEN 'T210' THEN
        RETURN fn_fee_T210(p_product, p_amount, p_txn_date);
      WHEN 'T211' THEN
        RETURN fn_fee_T211(p_product, p_amount, p_txn_date);
      WHEN 'T212' THEN
        RETURN fn_fee_T212(p_product, p_amount, p_txn_date);
      WHEN 'T213' THEN
        RETURN fn_fee_T213(p_product, p_amount, p_txn_date);
      WHEN 'T214' THEN
        RETURN fn_fee_T214(p_product, p_amount, p_txn_date);
      WHEN 'T215' THEN
        RETURN fn_fee_T215(p_product, p_amount, p_txn_date);
      WHEN 'T216' THEN
        RETURN fn_fee_T216(p_product, p_amount, p_txn_date);
      WHEN 'T217' THEN
        RETURN fn_fee_T217(p_product, p_amount, p_txn_date);
      WHEN 'T218' THEN
        RETURN fn_fee_T218(p_product, p_amount, p_txn_date);
      WHEN 'T219' THEN
        RETURN fn_fee_T219(p_product, p_amount, p_txn_date);
      WHEN 'T220' THEN
        RETURN fn_fee_T220(p_product, p_amount, p_txn_date);
      WHEN 'T221' THEN
        RETURN fn_fee_T221(p_product, p_amount, p_txn_date);
      WHEN 'T222' THEN
        RETURN fn_fee_T222(p_product, p_amount, p_txn_date);
      WHEN 'T223' THEN
        RETURN fn_fee_T223(p_product, p_amount, p_txn_date);
      WHEN 'T224' THEN
        RETURN fn_fee_T224(p_product, p_amount, p_txn_date);
      WHEN 'T225' THEN
        RETURN fn_fee_T225(p_product, p_amount, p_txn_date);
      WHEN 'T226' THEN
        RETURN fn_fee_T226(p_product, p_amount, p_txn_date);
      WHEN 'T227' THEN
        RETURN fn_fee_T227(p_product, p_amount, p_txn_date);
      WHEN 'T228' THEN
        RETURN fn_fee_T228(p_product, p_amount, p_txn_date);
      WHEN 'T229' THEN
        RETURN fn_fee_T229(p_product, p_amount, p_txn_date);
      WHEN 'T230' THEN
        RETURN fn_fee_T230(p_product, p_amount, p_txn_date);
      WHEN 'T231' THEN
        RETURN fn_fee_T231(p_product, p_amount, p_txn_date);
      WHEN 'T232' THEN
        RETURN fn_fee_T232(p_product, p_amount, p_txn_date);
      WHEN 'T233' THEN
        RETURN fn_fee_T233(p_product, p_amount, p_txn_date);
      WHEN 'T234' THEN
        RETURN fn_fee_T234(p_product, p_amount, p_txn_date);
      WHEN 'T235' THEN
        RETURN fn_fee_T235(p_product, p_amount, p_txn_date);
      WHEN 'T236' THEN
        RETURN fn_fee_T236(p_product, p_amount, p_txn_date);
      WHEN 'T237' THEN
        RETURN fn_fee_T237(p_product, p_amount, p_txn_date);
      WHEN 'T238' THEN
        RETURN fn_fee_T238(p_product, p_amount, p_txn_date);
      WHEN 'T239' THEN
        RETURN fn_fee_T239(p_product, p_amount, p_txn_date);
      WHEN 'T240' THEN
        RETURN fn_fee_T240(p_product, p_amount, p_txn_date);
      WHEN 'T241' THEN
        RETURN fn_fee_T241(p_product, p_amount, p_txn_date);
      WHEN 'T242' THEN
        RETURN fn_fee_T242(p_product, p_amount, p_txn_date);
      WHEN 'T243' THEN
        RETURN fn_fee_T243(p_product, p_amount, p_txn_date);
      WHEN 'T244' THEN
        RETURN fn_fee_T244(p_product, p_amount, p_txn_date);
      WHEN 'T245' THEN
        RETURN fn_fee_T245(p_product, p_amount, p_txn_date);
      WHEN 'T246' THEN
        RETURN fn_fee_T246(p_product, p_amount, p_txn_date);
      WHEN 'T247' THEN
        RETURN fn_fee_T247(p_product, p_amount, p_txn_date);
      WHEN 'T248' THEN
        RETURN fn_fee_T248(p_product, p_amount, p_txn_date);
      WHEN 'T249' THEN
        RETURN fn_fee_T249(p_product, p_amount, p_txn_date);
      WHEN 'T250' THEN
        RETURN fn_fee_T250(p_product, p_amount, p_txn_date);
      WHEN 'T251' THEN
        RETURN fn_fee_T251(p_product, p_amount, p_txn_date);
      WHEN 'T252' THEN
        RETURN fn_fee_T252(p_product, p_amount, p_txn_date);
      WHEN 'T253' THEN
        RETURN fn_fee_T253(p_product, p_amount, p_txn_date);
      WHEN 'T254' THEN
        RETURN fn_fee_T254(p_product, p_amount, p_txn_date);
      WHEN 'T255' THEN
        RETURN fn_fee_T255(p_product, p_amount, p_txn_date);
      WHEN 'T256' THEN
        RETURN fn_fee_T256(p_product, p_amount, p_txn_date);
      WHEN 'T257' THEN
        RETURN fn_fee_T257(p_product, p_amount, p_txn_date);
      WHEN 'T258' THEN
        RETURN fn_fee_T258(p_product, p_amount, p_txn_date);
      WHEN 'T259' THEN
        RETURN fn_fee_T259(p_product, p_amount, p_txn_date);
      WHEN 'T260' THEN
        RETURN fn_fee_T260(p_product, p_amount, p_txn_date);
      WHEN 'T261' THEN
        RETURN fn_fee_T261(p_product, p_amount, p_txn_date);
      WHEN 'T262' THEN
        RETURN fn_fee_T262(p_product, p_amount, p_txn_date);
      WHEN 'T263' THEN
        RETURN fn_fee_T263(p_product, p_amount, p_txn_date);
      WHEN 'T264' THEN
        RETURN fn_fee_T264(p_product, p_amount, p_txn_date);
      WHEN 'T265' THEN
        RETURN fn_fee_T265(p_product, p_amount, p_txn_date);
      WHEN 'T266' THEN
        RETURN fn_fee_T266(p_product, p_amount, p_txn_date);
      WHEN 'T267' THEN
        RETURN fn_fee_T267(p_product, p_amount, p_txn_date);
      WHEN 'T268' THEN
        RETURN fn_fee_T268(p_product, p_amount, p_txn_date);
      WHEN 'T269' THEN
        RETURN fn_fee_T269(p_product, p_amount, p_txn_date);
      WHEN 'T270' THEN
        RETURN fn_fee_T270(p_product, p_amount, p_txn_date);
      WHEN 'T271' THEN
        RETURN fn_fee_T271(p_product, p_amount, p_txn_date);
      WHEN 'T272' THEN
        RETURN fn_fee_T272(p_product, p_amount, p_txn_date);
      WHEN 'T273' THEN
        RETURN fn_fee_T273(p_product, p_amount, p_txn_date);
      WHEN 'T274' THEN
        RETURN fn_fee_T274(p_product, p_amount, p_txn_date);
      WHEN 'T275' THEN
        RETURN fn_fee_T275(p_product, p_amount, p_txn_date);
      WHEN 'T276' THEN
        RETURN fn_fee_T276(p_product, p_amount, p_txn_date);
      WHEN 'T277' THEN
        RETURN fn_fee_T277(p_product, p_amount, p_txn_date);
      WHEN 'T278' THEN
        RETURN fn_fee_T278(p_product, p_amount, p_txn_date);
      WHEN 'T279' THEN
        RETURN fn_fee_T279(p_product, p_amount, p_txn_date);
      WHEN 'T280' THEN
        RETURN fn_fee_T280(p_product, p_amount, p_txn_date);
      WHEN 'T281' THEN
        RETURN fn_fee_T281(p_product, p_amount, p_txn_date);
      WHEN 'T282' THEN
        RETURN fn_fee_T282(p_product, p_amount, p_txn_date);
      WHEN 'T283' THEN
        RETURN fn_fee_T283(p_product, p_amount, p_txn_date);
      WHEN 'T284' THEN
        RETURN fn_fee_T284(p_product, p_amount, p_txn_date);
      WHEN 'T285' THEN
        RETURN fn_fee_T285(p_product, p_amount, p_txn_date);
      WHEN 'T286' THEN
        RETURN fn_fee_T286(p_product, p_amount, p_txn_date);
      WHEN 'T287' THEN
        RETURN fn_fee_T287(p_product, p_amount, p_txn_date);
      WHEN 'T288' THEN
        RETURN fn_fee_T288(p_product, p_amount, p_txn_date);
      WHEN 'T289' THEN
        RETURN fn_fee_T289(p_product, p_amount, p_txn_date);
      WHEN 'T290' THEN
        RETURN fn_fee_T290(p_product, p_amount, p_txn_date);
      WHEN 'T291' THEN
        RETURN fn_fee_T291(p_product, p_amount, p_txn_date);
      WHEN 'T292' THEN
        RETURN fn_fee_T292(p_product, p_amount, p_txn_date);
      WHEN 'T293' THEN
        RETURN fn_fee_T293(p_product, p_amount, p_txn_date);
      WHEN 'T294' THEN
        RETURN fn_fee_T294(p_product, p_amount, p_txn_date);
      WHEN 'T295' THEN
        RETURN fn_fee_T295(p_product, p_amount, p_txn_date);
      WHEN 'T296' THEN
        RETURN fn_fee_T296(p_product, p_amount, p_txn_date);
      WHEN 'T297' THEN
        RETURN fn_fee_T297(p_product, p_amount, p_txn_date);
      WHEN 'T298' THEN
        RETURN fn_fee_T298(p_product, p_amount, p_txn_date);
      WHEN 'T299' THEN
        RETURN fn_fee_T299(p_product, p_amount, p_txn_date);
      WHEN 'T300' THEN
        RETURN fn_fee_T300(p_product, p_amount, p_txn_date);
      WHEN 'T301' THEN
        RETURN fn_fee_T301(p_product, p_amount, p_txn_date);
      WHEN 'T302' THEN
        RETURN fn_fee_T302(p_product, p_amount, p_txn_date);
      WHEN 'T303' THEN
        RETURN fn_fee_T303(p_product, p_amount, p_txn_date);
      WHEN 'T304' THEN
        RETURN fn_fee_T304(p_product, p_amount, p_txn_date);
      WHEN 'T305' THEN
        RETURN fn_fee_T305(p_product, p_amount, p_txn_date);
      WHEN 'T306' THEN
        RETURN fn_fee_T306(p_product, p_amount, p_txn_date);
      WHEN 'T307' THEN
        RETURN fn_fee_T307(p_product, p_amount, p_txn_date);
      WHEN 'T308' THEN
        RETURN fn_fee_T308(p_product, p_amount, p_txn_date);
      WHEN 'T309' THEN
        RETURN fn_fee_T309(p_product, p_amount, p_txn_date);
      WHEN 'T310' THEN
        RETURN fn_fee_T310(p_product, p_amount, p_txn_date);
      WHEN 'T311' THEN
        RETURN fn_fee_T311(p_product, p_amount, p_txn_date);
      WHEN 'T312' THEN
        RETURN fn_fee_T312(p_product, p_amount, p_txn_date);
      WHEN 'T313' THEN
        RETURN fn_fee_T313(p_product, p_amount, p_txn_date);
      WHEN 'T314' THEN
        RETURN fn_fee_T314(p_product, p_amount, p_txn_date);
      WHEN 'T315' THEN
        RETURN fn_fee_T315(p_product, p_amount, p_txn_date);
      WHEN 'T316' THEN
        RETURN fn_fee_T316(p_product, p_amount, p_txn_date);
      WHEN 'T317' THEN
        RETURN fn_fee_T317(p_product, p_amount, p_txn_date);
      WHEN 'T318' THEN
        RETURN fn_fee_T318(p_product, p_amount, p_txn_date);
      WHEN 'T319' THEN
        RETURN fn_fee_T319(p_product, p_amount, p_txn_date);
      WHEN 'T320' THEN
        RETURN fn_fee_T320(p_product, p_amount, p_txn_date);
      WHEN 'T321' THEN
        RETURN fn_fee_T321(p_product, p_amount, p_txn_date);
      WHEN 'T322' THEN
        RETURN fn_fee_T322(p_product, p_amount, p_txn_date);
      WHEN 'T323' THEN
        RETURN fn_fee_T323(p_product, p_amount, p_txn_date);
      WHEN 'T324' THEN
        RETURN fn_fee_T324(p_product, p_amount, p_txn_date);
      WHEN 'T325' THEN
        RETURN fn_fee_T325(p_product, p_amount, p_txn_date);
      WHEN 'T326' THEN
        RETURN fn_fee_T326(p_product, p_amount, p_txn_date);
      WHEN 'T327' THEN
        RETURN fn_fee_T327(p_product, p_amount, p_txn_date);
      WHEN 'T328' THEN
        RETURN fn_fee_T328(p_product, p_amount, p_txn_date);
      WHEN 'T329' THEN
        RETURN fn_fee_T329(p_product, p_amount, p_txn_date);
      WHEN 'T330' THEN
        RETURN fn_fee_T330(p_product, p_amount, p_txn_date);
      WHEN 'T331' THEN
        RETURN fn_fee_T331(p_product, p_amount, p_txn_date);
      WHEN 'T332' THEN
        RETURN fn_fee_T332(p_product, p_amount, p_txn_date);
      WHEN 'T333' THEN
        RETURN fn_fee_T333(p_product, p_amount, p_txn_date);
      WHEN 'T334' THEN
        RETURN fn_fee_T334(p_product, p_amount, p_txn_date);
      WHEN 'T335' THEN
        RETURN fn_fee_T335(p_product, p_amount, p_txn_date);
      WHEN 'T336' THEN
        RETURN fn_fee_T336(p_product, p_amount, p_txn_date);
      WHEN 'T337' THEN
        RETURN fn_fee_T337(p_product, p_amount, p_txn_date);
      WHEN 'T338' THEN
        RETURN fn_fee_T338(p_product, p_amount, p_txn_date);
      WHEN 'T339' THEN
        RETURN fn_fee_T339(p_product, p_amount, p_txn_date);
      WHEN 'T340' THEN
        RETURN fn_fee_T340(p_product, p_amount, p_txn_date);
      WHEN 'T341' THEN
        RETURN fn_fee_T341(p_product, p_amount, p_txn_date);
      WHEN 'T342' THEN
        RETURN fn_fee_T342(p_product, p_amount, p_txn_date);
      WHEN 'T343' THEN
        RETURN fn_fee_T343(p_product, p_amount, p_txn_date);
      WHEN 'T344' THEN
        RETURN fn_fee_T344(p_product, p_amount, p_txn_date);
      WHEN 'T345' THEN
        RETURN fn_fee_T345(p_product, p_amount, p_txn_date);
      WHEN 'T346' THEN
        RETURN fn_fee_T346(p_product, p_amount, p_txn_date);
      WHEN 'T347' THEN
        RETURN fn_fee_T347(p_product, p_amount, p_txn_date);
      WHEN 'T348' THEN
        RETURN fn_fee_T348(p_product, p_amount, p_txn_date);
      WHEN 'T349' THEN
        RETURN fn_fee_T349(p_product, p_amount, p_txn_date);
      WHEN 'T350' THEN
        RETURN fn_fee_T350(p_product, p_amount, p_txn_date);
      WHEN 'T351' THEN
        RETURN fn_fee_T351(p_product, p_amount, p_txn_date);
      WHEN 'T352' THEN
        RETURN fn_fee_T352(p_product, p_amount, p_txn_date);
      WHEN 'T353' THEN
        RETURN fn_fee_T353(p_product, p_amount, p_txn_date);
      WHEN 'T354' THEN
        RETURN fn_fee_T354(p_product, p_amount, p_txn_date);
      WHEN 'T355' THEN
        RETURN fn_fee_T355(p_product, p_amount, p_txn_date);
      WHEN 'T356' THEN
        RETURN fn_fee_T356(p_product, p_amount, p_txn_date);
      WHEN 'T357' THEN
        RETURN fn_fee_T357(p_product, p_amount, p_txn_date);
      WHEN 'T358' THEN
        RETURN fn_fee_T358(p_product, p_amount, p_txn_date);
      WHEN 'T359' THEN
        RETURN fn_fee_T359(p_product, p_amount, p_txn_date);
      WHEN 'T360' THEN
        RETURN fn_fee_T360(p_product, p_amount, p_txn_date);
      WHEN 'T361' THEN
        RETURN fn_fee_T361(p_product, p_amount, p_txn_date);
      WHEN 'T362' THEN
        RETURN fn_fee_T362(p_product, p_amount, p_txn_date);
      WHEN 'T363' THEN
        RETURN fn_fee_T363(p_product, p_amount, p_txn_date);
      WHEN 'T364' THEN
        RETURN fn_fee_T364(p_product, p_amount, p_txn_date);
      WHEN 'T365' THEN
        RETURN fn_fee_T365(p_product, p_amount, p_txn_date);
      WHEN 'T366' THEN
        RETURN fn_fee_T366(p_product, p_amount, p_txn_date);
      WHEN 'T367' THEN
        RETURN fn_fee_T367(p_product, p_amount, p_txn_date);
      WHEN 'T368' THEN
        RETURN fn_fee_T368(p_product, p_amount, p_txn_date);
      WHEN 'T369' THEN
        RETURN fn_fee_T369(p_product, p_amount, p_txn_date);
      WHEN 'T370' THEN
        RETURN fn_fee_T370(p_product, p_amount, p_txn_date);
      WHEN 'T371' THEN
        RETURN fn_fee_T371(p_product, p_amount, p_txn_date);
      WHEN 'T372' THEN
        RETURN fn_fee_T372(p_product, p_amount, p_txn_date);
      WHEN 'T373' THEN
        RETURN fn_fee_T373(p_product, p_amount, p_txn_date);
      WHEN 'T374' THEN
        RETURN fn_fee_T374(p_product, p_amount, p_txn_date);
      WHEN 'T375' THEN
        RETURN fn_fee_T375(p_product, p_amount, p_txn_date);
      WHEN 'T376' THEN
        RETURN fn_fee_T376(p_product, p_amount, p_txn_date);
      WHEN 'T377' THEN
        RETURN fn_fee_T377(p_product, p_amount, p_txn_date);
      WHEN 'T378' THEN
        RETURN fn_fee_T378(p_product, p_amount, p_txn_date);
      WHEN 'T379' THEN
        RETURN fn_fee_T379(p_product, p_amount, p_txn_date);
      WHEN 'T380' THEN
        RETURN fn_fee_T380(p_product, p_amount, p_txn_date);
      WHEN 'T381' THEN
        RETURN fn_fee_T381(p_product, p_amount, p_txn_date);
      WHEN 'T382' THEN
        RETURN fn_fee_T382(p_product, p_amount, p_txn_date);
      WHEN 'T383' THEN
        RETURN fn_fee_T383(p_product, p_amount, p_txn_date);
      WHEN 'T384' THEN
        RETURN fn_fee_T384(p_product, p_amount, p_txn_date);
      WHEN 'T385' THEN
        RETURN fn_fee_T385(p_product, p_amount, p_txn_date);
      WHEN 'T386' THEN
        RETURN fn_fee_T386(p_product, p_amount, p_txn_date);
      WHEN 'T387' THEN
        RETURN fn_fee_T387(p_product, p_amount, p_txn_date);
      WHEN 'T388' THEN
        RETURN fn_fee_T388(p_product, p_amount, p_txn_date);
      WHEN 'T389' THEN
        RETURN fn_fee_T389(p_product, p_amount, p_txn_date);
      WHEN 'T390' THEN
        RETURN fn_fee_T390(p_product, p_amount, p_txn_date);
      WHEN 'T391' THEN
        RETURN fn_fee_T391(p_product, p_amount, p_txn_date);
      WHEN 'T392' THEN
        RETURN fn_fee_T392(p_product, p_amount, p_txn_date);
      WHEN 'T393' THEN
        RETURN fn_fee_T393(p_product, p_amount, p_txn_date);
      WHEN 'T394' THEN
        RETURN fn_fee_T394(p_product, p_amount, p_txn_date);
      WHEN 'T395' THEN
        RETURN fn_fee_T395(p_product, p_amount, p_txn_date);
      WHEN 'T396' THEN
        RETURN fn_fee_T396(p_product, p_amount, p_txn_date);
      WHEN 'T397' THEN
        RETURN fn_fee_T397(p_product, p_amount, p_txn_date);
      WHEN 'T398' THEN
        RETURN fn_fee_T398(p_product, p_amount, p_txn_date);
      WHEN 'T399' THEN
        RETURN fn_fee_T399(p_product, p_amount, p_txn_date);
      WHEN 'T400' THEN
        RETURN fn_fee_T400(p_product, p_amount, p_txn_date);
      WHEN 'T401' THEN
        RETURN fn_fee_T401(p_product, p_amount, p_txn_date);
      WHEN 'T402' THEN
        RETURN fn_fee_T402(p_product, p_amount, p_txn_date);
      WHEN 'T403' THEN
        RETURN fn_fee_T403(p_product, p_amount, p_txn_date);
      WHEN 'T404' THEN
        RETURN fn_fee_T404(p_product, p_amount, p_txn_date);
      WHEN 'T405' THEN
        RETURN fn_fee_T405(p_product, p_amount, p_txn_date);
      WHEN 'T406' THEN
        RETURN fn_fee_T406(p_product, p_amount, p_txn_date);
      WHEN 'T407' THEN
        RETURN fn_fee_T407(p_product, p_amount, p_txn_date);
      WHEN 'T408' THEN
        RETURN fn_fee_T408(p_product, p_amount, p_txn_date);
      WHEN 'T409' THEN
        RETURN fn_fee_T409(p_product, p_amount, p_txn_date);
      WHEN 'T410' THEN
        RETURN fn_fee_T410(p_product, p_amount, p_txn_date);
      WHEN 'T411' THEN
        RETURN fn_fee_T411(p_product, p_amount, p_txn_date);
      WHEN 'T412' THEN
        RETURN fn_fee_T412(p_product, p_amount, p_txn_date);
      WHEN 'T413' THEN
        RETURN fn_fee_T413(p_product, p_amount, p_txn_date);
      WHEN 'T414' THEN
        RETURN fn_fee_T414(p_product, p_amount, p_txn_date);
      WHEN 'T415' THEN
        RETURN fn_fee_T415(p_product, p_amount, p_txn_date);
      WHEN 'T416' THEN
        RETURN fn_fee_T416(p_product, p_amount, p_txn_date);
      WHEN 'T417' THEN
        RETURN fn_fee_T417(p_product, p_amount, p_txn_date);
      WHEN 'T418' THEN
        RETURN fn_fee_T418(p_product, p_amount, p_txn_date);
      WHEN 'T419' THEN
        RETURN fn_fee_T419(p_product, p_amount, p_txn_date);
      WHEN 'T420' THEN
        RETURN fn_fee_T420(p_product, p_amount, p_txn_date);
      WHEN 'T421' THEN
        RETURN fn_fee_T421(p_product, p_amount, p_txn_date);
      WHEN 'T422' THEN
        RETURN fn_fee_T422(p_product, p_amount, p_txn_date);
      WHEN 'T423' THEN
        RETURN fn_fee_T423(p_product, p_amount, p_txn_date);
      WHEN 'T424' THEN
        RETURN fn_fee_T424(p_product, p_amount, p_txn_date);
      WHEN 'T425' THEN
        RETURN fn_fee_T425(p_product, p_amount, p_txn_date);
      WHEN 'T426' THEN
        RETURN fn_fee_T426(p_product, p_amount, p_txn_date);
      WHEN 'T427' THEN
        RETURN fn_fee_T427(p_product, p_amount, p_txn_date);
      WHEN 'T428' THEN
        RETURN fn_fee_T428(p_product, p_amount, p_txn_date);
      WHEN 'T429' THEN
        RETURN fn_fee_T429(p_product, p_amount, p_txn_date);
      WHEN 'T430' THEN
        RETURN fn_fee_T430(p_product, p_amount, p_txn_date);
      WHEN 'T431' THEN
        RETURN fn_fee_T431(p_product, p_amount, p_txn_date);
      WHEN 'T432' THEN
        RETURN fn_fee_T432(p_product, p_amount, p_txn_date);
      WHEN 'T433' THEN
        RETURN fn_fee_T433(p_product, p_amount, p_txn_date);
      WHEN 'T434' THEN
        RETURN fn_fee_T434(p_product, p_amount, p_txn_date);
      WHEN 'T435' THEN
        RETURN fn_fee_T435(p_product, p_amount, p_txn_date);
      WHEN 'T436' THEN
        RETURN fn_fee_T436(p_product, p_amount, p_txn_date);
      WHEN 'T437' THEN
        RETURN fn_fee_T437(p_product, p_amount, p_txn_date);
      WHEN 'T438' THEN
        RETURN fn_fee_T438(p_product, p_amount, p_txn_date);
      WHEN 'T439' THEN
        RETURN fn_fee_T439(p_product, p_amount, p_txn_date);
      WHEN 'T440' THEN
        RETURN fn_fee_T440(p_product, p_amount, p_txn_date);
      WHEN 'T441' THEN
        RETURN fn_fee_T441(p_product, p_amount, p_txn_date);
      WHEN 'T442' THEN
        RETURN fn_fee_T442(p_product, p_amount, p_txn_date);
      WHEN 'T443' THEN
        RETURN fn_fee_T443(p_product, p_amount, p_txn_date);
      WHEN 'T444' THEN
        RETURN fn_fee_T444(p_product, p_amount, p_txn_date);
      WHEN 'T445' THEN
        RETURN fn_fee_T445(p_product, p_amount, p_txn_date);
      WHEN 'T446' THEN
        RETURN fn_fee_T446(p_product, p_amount, p_txn_date);
      WHEN 'T447' THEN
        RETURN fn_fee_T447(p_product, p_amount, p_txn_date);
      WHEN 'T448' THEN
        RETURN fn_fee_T448(p_product, p_amount, p_txn_date);
      WHEN 'T449' THEN
        RETURN fn_fee_T449(p_product, p_amount, p_txn_date);
      WHEN 'T450' THEN
        RETURN fn_fee_T450(p_product, p_amount, p_txn_date);
      ELSE
        RAISE_APPLICATION_ERROR(-20041, 'Unknown tariff ' || p_tariff_code);
    END CASE;
  END fn_fee;

END PKG_FEE_SCHEDULE;
/
