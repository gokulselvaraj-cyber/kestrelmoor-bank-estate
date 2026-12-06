from dataclasses import dataclass
from datetime import date
from decimal import Decimal


@dataclass(frozen=True)
class Rules:
    days_over_limit: int
    minimum_excess: Decimal
    stage2_after_days: int


@dataclass(frozen=True)
class Exposure:
    sort_code: str
    account_number: str
    holder_id: str
    product_code: str
    ledger_balance: Decimal
    overdraft_limit: Decimal
    first_day_over: date

    @property
    def excess(self) -> Decimal:
        # How far past the arranged limit the account is (0 when within it).
        return max(Decimal("0"), -(self.ledger_balance + self.overdraft_limit))


def qualifies(e: Exposure, today: date, rules: Rules) -> bool:
    if e.product_code not in {"CUR", "CPL", "STU", "BUS"}:
        return False
    if e.excess < rules.minimum_excess:
        return False
    return (today - e.first_day_over).days >= rules.days_over_limit


def stage_for(case_opened: date, today: date, rules: Rules, paid_since_open: bool) -> int:
    if paid_since_open:
        return 1
    return 2 if (today - case_opened).days >= rules.stage2_after_days else 1
