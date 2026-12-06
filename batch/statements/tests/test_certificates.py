from datetime import date
from decimal import Decimal

from km_statements.certificates import Certificate, tax_year_bounds, tax_year_label


def test_tax_year_bounds():
    assert tax_year_bounds(2025) == (date(2025, 4, 6), date(2026, 4, 5))


def test_tax_year_label():
    assert tax_year_label(2025) == "2025/26"
    assert tax_year_label(2099) == "2099/00"


def test_isa_is_tax_free():
    c = Certificate("KMA-0000000001", "KMC-10000001", "ISA", "40-12-61", "12345678", "2025/26", Decimal("12.34"))
    assert c.tax_free
