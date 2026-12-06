from decimal import Decimal

from km_statements.money import fmt_gbp, from_display


def test_from_display_negative():
    assert from_display("-", "0000000012345") == Decimal("-123.45")


def test_fmt_gbp_thousands():
    assert fmt_gbp(Decimal("12345.6")) == "£12,345.60"
    assert fmt_gbp(Decimal("-5")) == "-£5.00"
