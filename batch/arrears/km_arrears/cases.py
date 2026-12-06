from datetime import date

import psycopg

from .rules import Exposure, Rules, stage_for

UPSERT = '''
INSERT INTO collections.arrears_case (sort_code, account_number, holder_id, excess, opened_on, stage, updated_on)
VALUES (%s, %s, %s, %s, %s, 1, %s)
ON CONFLICT (sort_code, account_number) WHERE closed_on IS NULL
DO UPDATE SET excess = EXCLUDED.excess, updated_on = EXCLUDED.updated_on
'''

CLOSE = '''
UPDATE collections.arrears_case SET closed_on = %s, close_reason = 'BACK_WITHIN_LIMIT'
 WHERE closed_on IS NULL AND (sort_code || account_number) <> ALL(%s)
'''

STAGE = '''
SELECT case_id, opened_on, last_payment_on FROM collections.arrears_case WHERE closed_on IS NULL
'''


def sync(dsn: str, exposures: list[Exposure], today: date, rules: Rules) -> dict[str, int]:
    keys = [e.sort_code + e.account_number for e in exposures]
    with psycopg.connect(dsn) as conn, conn.cursor() as cur:
        for e in exposures:
            cur.execute(UPSERT, (e.sort_code, e.account_number, e.holder_id, e.excess, today, today))
        cur.execute(CLOSE, (today, keys))
        closed = cur.rowcount
        cur.execute(STAGE)
        moved = 0
        for case_id, opened_on, last_payment_on in cur.fetchall():
            stage = stage_for(opened_on, today, rules, paid_since_open=last_payment_on is not None)
            if stage == 2:
                conn.execute("UPDATE collections.arrears_case SET stage = 2 WHERE case_id = %s AND stage = 1",
                             (case_id,))
                moved += 1
    return {"open_or_updated": len(exposures), "closed": closed, "stage2": moved}
