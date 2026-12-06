# Reader for the statement extract written by KMSTMT01 (copybook STMTREC). Fixed 80-byte records:
#   H  header      : type(1) sort(6) acct(8) holder(12) start(8) end(8) open-sign(1) open-bal(13)
#   T  transaction : type(1) date(8) desc(30) mcc(4) sign(1) amount(13) bal-sign(1) balance(13)
#   C  closing     : type(1) close-sign(1) close-bal(13) interest(11)
import logging
from dataclasses import dataclass, field
from datetime import date, datetime
from decimal import Decimal
from pathlib import Path
from typing import Iterator

from .money import from_display

RECORD_LENGTH = 80
log = logging.getLogger(__name__)


@dataclass
class Transaction:
    posted: date
    description: str
    mcc: str
    amount: Decimal
    balance: Decimal


@dataclass
class AccountStatement:
    sort_code: str
    account_number: str
    holder_id: str
    period_start: date
    period_end: date
    opening_balance: Decimal
    transactions: list[Transaction] = field(default_factory=list)
    closing_balance: Decimal = Decimal("0")
    interest_paid: Decimal = Decimal("0")

    @property
    def account_key(self) -> str:
        return f"{self.sort_code}{self.account_number}"


class ExtractError(ValueError):
    pass


def _d(s: str) -> date:
    return datetime.strptime(s, "%Y%m%d").date()


def parse_header(rec: str) -> AccountStatement:
    return AccountStatement(
        sort_code=rec[1:7],
        account_number=rec[7:15],
        holder_id=rec[15:27].strip(),
        period_start=_d(rec[27:35]),
        period_end=_d(rec[35:43]),
        opening_balance=from_display(rec[43], rec[44:57]),
    )


def parse_transaction(rec: str) -> Transaction:
    return Transaction(
        posted=_d(rec[1:9]),
        description=rec[9:39].rstrip(),
        mcc=rec[39:43],
        amount=from_display(rec[43], rec[44:57]),
        balance=from_display(rec[57], rec[58:71]),
    )


def parse_closing(rec: str, stmt: AccountStatement) -> None:
    stmt.closing_balance = from_display(rec[1], rec[2:15])
    stmt.interest_paid = from_display("+", rec[15:26])


def read_extract(path: Path) -> Iterator[AccountStatement]:
    current: AccountStatement | None = None
    with path.open("r", encoding="ascii", newline="") as fh:
        for lineno, raw in enumerate(fh, start=1):
            rec = raw.rstrip("\r\n")
            if len(rec) != RECORD_LENGTH:
                raise ExtractError(f"{path.name}:{lineno} length {len(rec)}, expected {RECORD_LENGTH}")
            kind = rec[0]
            if kind == "H":
                if current is not None:
                    raise ExtractError(f"{path.name}:{lineno} header before closing record")
                current = parse_header(rec)
            elif kind == "T":
                if current is None:
                    raise ExtractError(f"{path.name}:{lineno} transaction outside an account")
                current.transactions.append(parse_transaction(rec))
            elif kind == "C":
                if current is None:
                    raise ExtractError(f"{path.name}:{lineno} closing record outside an account")
                parse_closing(rec, current)
                check_balances(current)
                yield current
                current = None
            else:
                raise ExtractError(f"{path.name}:{lineno} unknown record type {kind!r}")
    if current is not None:
        raise ExtractError(f"{path.name}: file ends inside account {current.account_key}")


def check_balances(stmt: AccountStatement) -> None:
    expected = stmt.opening_balance + sum((t.amount for t in stmt.transactions), Decimal("0"))
    if expected != stmt.closing_balance:
        log.warning("balance mismatch on %s: opening+movements=%s closing=%s",
                    stmt.account_key, expected, stmt.closing_balance)
