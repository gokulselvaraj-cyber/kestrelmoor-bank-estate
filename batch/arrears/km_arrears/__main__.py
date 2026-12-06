import argparse
import configparser
import logging
import os
import re
import sys
from datetime import date
from decimal import Decimal

from .cases import sync
from .replica import load_exposures
from .rules import Rules, qualifies

_ENV = re.compile(r"\$\{([A-Z0-9_]+)\}")


def _x(v: str) -> str:
    return _ENV.sub(lambda m: os.environ.get(m.group(1), ""), v)


def main(argv=None) -> int:
    ap = argparse.ArgumentParser(prog="km-arrears")
    ap.add_argument("--config", default="config/arrears.ini")
    ap.add_argument("--date", type=date.fromisoformat, default=date.today())
    args = ap.parse_args(argv)
    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")

    cp = configparser.ConfigParser(interpolation=None)
    cp.read(args.config)
    rules = Rules(cp.getint("rules", "days_over_limit"), Decimal(cp["rules"]["minimum_excess_gbp"]),
                  cp.getint("rules", "stage2_after_days"))
    rep = cp["replica"]
    exposures = [e for e in load_exposures(rep["dsn"], rep["user"], _x(rep["password"]))
                 if qualifies(e, args.date, rules)]
    db = cp["cases"]
    dsn = f"host={_x(db['host'])} dbname={db['name']} user={db['user']} password={_x(db['password'])}"
    summary = sync(dsn, exposures, args.date, rules)
    logging.info("arrears %s: %s", args.date, summary)
    return 0


if __name__ == "__main__":
    sys.exit(main())
