# Checks a month's run before the extract is archived: every account in the extract has a statement_index row,
# and the extract's closing balances add up to the ledger control total sent with it (KMSTMT.Dyymmdd.ctl).
import logging
from dataclasses import dataclass, field
from decimal import Decimal
from pathlib import Path

import psycopg

from .ledger_extract import AccountStatement

log = logging.getLogger(__name__)


@dataclass
class ReconResult:
    accounts_in_extract: int = 0
    indexed: int = 0
    missing: list[str] = field(default_factory=list)
    extract_total: Decimal = Decimal("0")
    control_total: Decimal | None = None

    @property
    def ok(self) -> bool:
        totals_match = self.control_total is None or self.control_total == self.extract_total
        return not self.missing and totals_match


def read_control_total(ctl_path: Path) -> Decimal | None:
    # The control file has one line: record count, then the signed total of closing balances in pence.
    if not ctl_path.exists():
        return None
    count, pence = ctl_path.read_text(encoding="ascii").split()
    return Decimal(int(pence)).scaleb(-2)


def reconcile(dsn: str, statements: list[AccountStatement], ctl_path: Path) -> ReconResult:
    result = ReconResult(accounts_in_extract=len(statements))
    result.extract_total = sum((s.closing_balance for s in statements), Decimal("0"))
    result.control_total = read_control_total(ctl_path)
    if not statements:
        return result
    period_end = statements[0].period_end
    with psycopg.connect(dsn) as conn, conn.cursor() as cur:
        cur.execute(
            "SELECT a.sort_code, a.account_number FROM accounts.statement_index s "
            "JOIN accounts.account a ON a.account_id = s.account_id WHERE s.period_end = %s",
            (period_end,))
        indexed = {sc.replace("-", "") + acct for sc, acct in cur.fetchall()}
    result.indexed = len(indexed)
    result.missing = sorted(s.account_key for s in statements if s.account_key not in indexed)
    if not result.ok:
        log.error("reconciliation failed: %d missing, extract total %s, control total %s",
                  len(result.missing), result.extract_total, result.control_total)
    return result
