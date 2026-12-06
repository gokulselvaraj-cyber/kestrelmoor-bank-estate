CREATE OR REPLACE PACKAGE LEDGER.PKG_INTEREST AS
  -- Interest arithmetic shared by replica reports and the reconciliation job.
  -- Must give the same answer as mainframe program KMINT01.

  c_days_in_year CONSTANT PLS_INTEGER := 365;

  FUNCTION fn_daily_interest (p_balance IN NUMBER, p_gross_pct IN NUMBER) RETURN NUMBER;

  FUNCTION fn_aer_from_gross (p_gross_pct IN NUMBER, p_periods IN PLS_INTEGER DEFAULT 12) RETURN NUMBER;

  FUNCTION fn_month_interest (
    p_sort_code      IN VARCHAR2,
    p_account_number IN VARCHAR2,
    p_month_end      IN DATE
  ) RETURN NUMBER;

  PROCEDURE p_reconcile_accruals (p_business_date IN DATE);
END PKG_INTEREST;
/
