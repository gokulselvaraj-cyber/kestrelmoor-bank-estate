from calendar import monthrange
from datetime import date, timedelta


def previous_month_end(today: date) -> date:
    return today.replace(day=1) - timedelta(days=1)


def month_bounds(period_end: date) -> tuple[date, date]:
    start = period_end.replace(day=1)
    last = monthrange(period_end.year, period_end.month)[1]
    return start, period_end.replace(day=last)


def extract_name(period_end: date) -> str:
    # Matches the dataset name the end-of-day SFTP step writes: KMSTMT.Dyymmdd.dat
    return f"KMSTMT.D{period_end:%y%m%d}.dat"
