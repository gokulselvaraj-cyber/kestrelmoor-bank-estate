import argparse
import logging
import sys
from datetime import date

from .config import load_settings
from .run import run_month


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(prog="km-statements")
    parser.add_argument("--config", default="config/statements.ini")
    parser.add_argument("--period-end", type=date.fromisoformat,
                        help="last day of the statement period (default: last day of previous month)")
    parser.add_argument("--dry-run", action="store_true", help="render but do not upload or index")
    args = parser.parse_args(argv)

    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(name)s %(message)s")
    settings = load_settings(args.config)
    summary = run_month(settings, args.period_end, dry_run=args.dry_run)
    logging.getLogger("km_statements").info("done: %s", summary)
    return 0 if summary.failed == 0 else 2


if __name__ == "__main__":
    sys.exit(main())
