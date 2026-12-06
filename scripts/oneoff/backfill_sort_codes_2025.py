# One-off, March 2025: business accounts opened before the BUS sort code existed were given the retail sort code.
# This rewrote them in accounts.account. Already run in prod on 2025-03-18 (change CHG-2025-0311). Kept for audit.
import os
import sys

import psycopg

SQL = '''
UPDATE accounts.account
   SET sort_code = '40-12-74'
 WHERE product_code = 'BUS'
   AND sort_code = '40-12-61'
   AND opened_at < '2025-03-01'
'''


def main() -> int:
    if os.environ.get("CONFIRM") != "yes":
        print("set CONFIRM=yes to run")
        return 1
    with psycopg.connect(os.environ["DSN"]) as conn:
        n = conn.execute(SQL).rowcount
        print(f"updated {n} accounts")
    return 0


if __name__ == "__main__":
    sys.exit(main())
