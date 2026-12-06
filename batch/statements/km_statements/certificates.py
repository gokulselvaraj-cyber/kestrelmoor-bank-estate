# Annual interest certificates (tax year 6 April to 5 April) for savings accounts.
# Gross interest only: UK banks no longer deduct tax at source.
import logging
from dataclasses import dataclass
from datetime import date
from decimal import Decimal

import psycopg

log = logging.getLogger(__name__)

SQL = '''
SELECT a.account_id, a.party_id, a.product_code, a.sort_code, a.account_number,
       COALESCE(SUM(t.amount), 0) AS gross_interest
  FROM accounts.account a
  LEFT JOIN accounts.interest_posting t
    ON t.account_id = a.account_id
   AND t.posted_on BETWEEN %s AND %s
 WHERE a.product_code IN ('SAV', 'ISA', 'FIX', 'JNR', 'CPL')
 GROUP BY a.account_id, a.party_id, a.product_code, a.sort_code, a.account_number
HAVING COALESCE(SUM(t.amount), 0) > 0
'''


@dataclass(frozen=True)
class Certificate:
    account_id: str
    party_id: str
    product_code: str
    sort_code: str
    account_number: str
    tax_year: str
    gross_interest: Decimal

    @property
    def tax_free(self) -> bool:
        # ISA interest is tax free and is shown on the certificate for information only.
        return self.product_code == "ISA"


def tax_year_bounds(tax_year_start: int) -> tuple[date, date]:
    return date(tax_year_start, 4, 6), date(tax_year_start + 1, 4, 5)


def tax_year_label(tax_year_start: int) -> str:
    return f"{tax_year_start}/{str(tax_year_start + 1)[-2:]}"


def load_certificates(dsn: str, tax_year_start: int) -> list[Certificate]:
    start, end = tax_year_bounds(tax_year_start)
    label = tax_year_label(tax_year_start)
    with psycopg.connect(dsn) as conn, conn.cursor() as cur:
        cur.execute(SQL, (start, end))
        rows = cur.fetchall()
    certs = [Certificate(r[0], r[1], r[2], r[3], r[4], label, Decimal(r[5])) for r in rows]
    log.info("tax year %s: %d certificates", label, len(certs))
    return certs
