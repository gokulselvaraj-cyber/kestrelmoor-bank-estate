from datetime import date
from decimal import Decimal

import oracledb

from .rules import Exposure

# First day over the limit comes from the transaction history: the earliest post date since the balance
# last went below -(overdraft limit).
SQL = '''
SELECT a.SORT_CODE, a.ACCOUNT_NUMBER, a.HOLDER_ID, a.PRODUCT_CODE, a.LEDGER_BALANCE, a.OVERDRAFT_LIMIT,
       (SELECT MIN(t.POST_DATE)
          FROM LEDGER.TXN_HISTORY t
         WHERE t.SORT_CODE = a.SORT_CODE AND t.ACCOUNT_NUMBER = a.ACCOUNT_NUMBER
           AND t.BALANCE_AFTER < -a.OVERDRAFT_LIMIT
           AND t.POST_DATE > NVL((SELECT MAX(u.POST_DATE) FROM LEDGER.TXN_HISTORY u
                                   WHERE u.SORT_CODE = a.SORT_CODE AND u.ACCOUNT_NUMBER = a.ACCOUNT_NUMBER
                                     AND u.BALANCE_AFTER >= -a.OVERDRAFT_LIMIT), DATE '1900-01-01')
       ) AS FIRST_DAY_OVER
  FROM LEDGER.ACCOUNT_MIRROR a
 WHERE a.STATUS = 'A'
   AND a.LEDGER_BALANCE < -a.OVERDRAFT_LIMIT
'''


def load_exposures(dsn: str, user: str, password: str) -> list[Exposure]:
    out: list[Exposure] = []
    with oracledb.connect(user=user, password=password, dsn=dsn) as conn:
        with conn.cursor() as cur:
            cur.execute(SQL)
            for sc, acct, holder, product, bal, limit, first in cur:
                if first is None:
                    continue
                out.append(Exposure(sc, acct, holder, product, Decimal(str(bal)), Decimal(str(limit)),
                                    first.date() if hasattr(first, "date") else first))
    return out
