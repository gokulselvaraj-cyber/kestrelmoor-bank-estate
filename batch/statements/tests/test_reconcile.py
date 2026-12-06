from decimal import Decimal

from km_statements.reconcile import ReconResult, read_control_total


def test_control_total_in_pence(tmp_path):
    p = tmp_path / "KMSTMT.D261130.ctl"
    p.write_text("1250 -1234567\n", encoding="ascii")
    assert read_control_total(p) == Decimal("-12345.67")


def test_missing_control_file_is_none(tmp_path):
    assert read_control_total(tmp_path / "nope.ctl") is None


def test_result_not_ok_when_accounts_missing():
    r = ReconResult(accounts_in_extract=2, missing=["40126112345678"])
    assert not r.ok
