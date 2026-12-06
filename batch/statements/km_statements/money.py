from decimal import Decimal, ROUND_HALF_UP

PENNY = Decimal("0.01")


def from_display(sign: str, digits: str, decimals: int = 2) -> Decimal:
    # Zoned display amount from the mainframe: unsigned digits with an implied decimal point and a separate sign.
    value = Decimal(int(digits)).scaleb(-decimals)
    return -value if sign == "-" else value


def fmt_gbp(value: Decimal) -> str:
    q = value.quantize(PENNY, rounding=ROUND_HALF_UP)
    sign = "-" if q < 0 else ""
    return f"{sign}£{abs(q):,.2f}"
