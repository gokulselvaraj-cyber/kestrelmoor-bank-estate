import logging
import shutil
from dataclasses import dataclass
from datetime import date

from . import index
from .config import Settings
from .customers import load_addresses
from .ledger_extract import read_extract
from .merchants import load_categories
from .periods import extract_name, previous_month_end
from .render import Renderer
from .storage import StatementStore

log = logging.getLogger(__name__)


@dataclass
class Summary:
    accounts: int = 0
    written: int = 0
    skipped: int = 0
    failed: int = 0


def run_month(settings: Settings, period_end: date | None, dry_run: bool = False) -> Summary:
    period_end = period_end or previous_month_end(date.today())
    path = settings.landing_dir / extract_name(period_end)
    if not path.exists():
        raise FileNotFoundError(f"ledger extract not found: {path}")

    statements = list(read_extract(path))
    addresses = load_addresses(settings.db_dsn, sorted({s.holder_id for s in statements}))
    renderer = Renderer(settings.template, load_categories(settings.merchant_categories))
    store = None if dry_run else StatementStore(settings.gcs_project, settings.gcs_bucket, settings.gcs_prefix)

    summary = Summary(accounts=len(statements))
    for stmt in statements:
        address = addresses.get(stmt.holder_id)
        if address is None:
            log.warning("no current address for %s, account %s skipped", stmt.holder_id, stmt.account_key)
            summary.skipped += 1
            continue
        try:
            pdf, pages = renderer.pdf(stmt, address)
            if dry_run:
                summary.written += 1
                continue
            uri = store.put(stmt.account_key, stmt.period_end, pdf)
            index.record(settings.db_dsn, stmt, uri, pages)
            summary.written += 1
        except Exception:  # one bad account must not stop the month's run
            log.exception("statement failed for %s", stmt.account_key)
            summary.failed += 1

    if not dry_run and summary.failed == 0:
        settings.archive_dir.mkdir(parents=True, exist_ok=True)
        shutil.move(str(path), settings.archive_dir / path.name)
    return summary
