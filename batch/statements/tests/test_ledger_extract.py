from decimal import Decimal
from pathlib import Path

import pytest

from km_statements.ledger_extract import ExtractError, read_extract


def rec(s: str) -> str:
    assert len(s) <= 80
    return s.ljust(80)


def write(tmp_path: Path, lines: list[str]) -> Path:
    p = tmp_path / "KMSTMT.D261130.dat"
    p.write_text("\n".join(lines) + "\n", encoding="ascii")
    return p


def test_reads_one_account(tmp_path):
    header = rec("H" + "401261" + "12345678" + "KMC-10000001" + "20261101" + "20261130" + "+" + "0000000100000")
    txn = rec("T20261103" + "TESCO STORES 2231".ljust(30) + "5411" + "-0000000002550" + "+0000000097450")
    close = rec("C+0000000097450" + "00000000000")
    stmts = list(read_extract(write(tmp_path, [header, txn, close])))
    assert len(stmts) == 1
    s = stmts[0]
    assert s.holder_id == "KMC-10000001"
    assert s.opening_balance == Decimal("1000.00")
    assert s.transactions[0].amount == Decimal("-25.50")
    assert s.closing_balance == Decimal("974.50")


def test_short_record_is_an_error(tmp_path):
    with pytest.raises(ExtractError):
        list(read_extract(write(tmp_path, ["Hshort"])))
