from datetime import date
from decimal import Decimal

from km_arrears.rules import Exposure, Rules, qualifies, stage_for

RULES = Rules(days_over_limit=14, minimum_excess=Decimal("25.00"), stage2_after_days=45)


def exposure(balance, limit, first_over, product="CUR"):
    return Exposure("401261", "12345678", "KMC-10000001", product, Decimal(balance), Decimal(limit), first_over)


def test_excess_is_amount_past_limit():
    assert exposure("-1100.00", "1000.00", date(2026, 11, 1)).excess == Decimal("100.00")


def test_within_limit_has_no_excess():
    assert exposure("-900.00", "1000.00", date(2026, 11, 1)).excess == Decimal("0")


def test_qualifies_after_fourteen_days():
    e = exposure("-1100.00", "1000.00", date(2026, 11, 1))
    assert not qualifies(e, date(2026, 11, 14), RULES)
    assert qualifies(e, date(2026, 11, 15), RULES)


def test_small_excess_does_not_qualify():
    assert not qualifies(exposure("-1020.00", "1000.00", date(2026, 10, 1)), date(2026, 11, 30), RULES)


def test_savings_never_qualify():
    assert not qualifies(exposure("-500.00", "0", date(2026, 10, 1), product="SAV"), date(2026, 11, 30), RULES)


def test_stage_two_after_45_days_without_payment():
    assert stage_for(date(2026, 10, 1), date(2026, 11, 15), RULES, paid_since_open=False) == 2
    assert stage_for(date(2026, 10, 1), date(2026, 11, 15), RULES, paid_since_open=True) == 1
