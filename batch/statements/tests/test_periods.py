from datetime import date

from km_statements.periods import extract_name, month_bounds, previous_month_end


def test_previous_month_end_in_january():
    assert previous_month_end(date(2027, 1, 1)) == date(2026, 12, 31)


def test_month_bounds_february_leap_year():
    assert month_bounds(date(2028, 2, 10)) == (date(2028, 2, 1), date(2028, 2, 29))


def test_extract_name():
    assert extract_name(date(2026, 11, 30)) == "KMSTMT.D261130.dat"
