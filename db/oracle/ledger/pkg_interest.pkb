CREATE OR REPLACE PACKAGE BODY LEDGER.PKG_INTEREST AS

  FUNCTION fn_daily_interest (p_balance IN NUMBER, p_gross_pct IN NUMBER) RETURN NUMBER IS
  BEGIN
    IF p_balance IS NULL OR p_balance <= 0 OR NVL(p_gross_pct, 0) <= 0 THEN
      RETURN 0;
    END IF;
    -- Actual/365 fixed, as KMINT01. Kept to 5 decimal places like ACCT-ACCRUED-INT.
    RETURN ROUND(p_balance * p_gross_pct / 100 / c_days_in_year, 5);
  END fn_daily_interest;

  FUNCTION fn_aer_from_gross (p_gross_pct IN NUMBER, p_periods IN PLS_INTEGER DEFAULT 12) RETURN NUMBER IS
  BEGIN
    RETURN ROUND((POWER(1 + p_gross_pct / 100 / p_periods, p_periods) - 1) * 100, 3);
  END fn_aer_from_gross;

  FUNCTION fn_month_interest (
    p_sort_code      IN VARCHAR2,
    p_account_number IN VARCHAR2,
    p_month_end      IN DATE
  ) RETURN NUMBER IS
    l_total NUMBER := 0;
  BEGIN
    SELECT NVL(SUM(AMOUNT), 0)
      INTO l_total
      FROM LEDGER.TXN_HISTORY
     WHERE SORT_CODE = p_sort_code
       AND ACCOUNT_NUMBER = p_account_number
       AND TXN_TYPE = 'IN'
       AND POST_DATE BETWEEN TRUNC(p_month_end, 'MM') AND p_month_end;
    RETURN l_total;
  END fn_month_interest;

  PROCEDURE p_reconcile_accruals (p_business_date IN DATE) IS
    l_breaks PLS_INTEGER := 0;
  BEGIN
    FOR r IN (
      SELECT a.SORT_CODE, a.ACCOUNT_NUMBER, a.LEDGER_BALANCE, a.ACCRUED_INTEREST, a.PRODUCT_CODE
        FROM LEDGER.ACCOUNT_MIRROR a
       WHERE a.PRODUCT_CODE IN ('SAV', 'ISA', 'FIX', 'JNR')
         AND a.STATUS = 'A'
    ) LOOP
      IF r.ACCRUED_INTEREST < 0 THEN
        l_breaks := l_breaks + 1;
        DBMS_OUTPUT.PUT_LINE('NEGATIVE ACCRUAL ' || r.SORT_CODE || r.ACCOUNT_NUMBER);
      END IF;
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('RECONCILE ' || TO_CHAR(p_business_date, 'YYYY-MM-DD') || ' BREAKS=' || l_breaks);
  END p_reconcile_accruals;

END PKG_INTEREST;
/
