CREATE OR REPLACE PACKAGE LEDGER.PKG_FEE_SCHEDULE AS
  -- Fee tariffs for all products. One function per tariff code; call fn_fee for the right one.
  -- Tariff descriptions are in LEDGER.TARIFF. Amounts are GBP.

  FUNCTION fn_fee (
    p_tariff_code IN VARCHAR2,
    p_product     IN VARCHAR2,
    p_amount      IN NUMBER,
    p_txn_date    IN DATE DEFAULT TRUNC(SYSDATE)
  ) RETURN NUMBER;

  FUNCTION fn_card_fx_fee (p_product IN VARCHAR2, p_amount IN NUMBER, p_txn_date IN DATE) RETURN NUMBER;

  FUNCTION fn_tariff_count RETURN PLS_INTEGER;
END PKG_FEE_SCHEDULE;
/
