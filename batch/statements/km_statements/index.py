import uuid

import psycopg

INSERT = '''
INSERT INTO accounts.statement_index
       (statement_id, account_id, period_start, period_end, object_uri, page_count)
SELECT %s, a.account_id, %s, %s, %s, %s
  FROM accounts.account a
 WHERE a.sort_code = %s AND a.account_number = %s
ON CONFLICT (account_id, period_end) DO NOTHING
'''


def record(dsn: str, stmt, uri: str, pages: int) -> bool:
    sort_code = f"{stmt.sort_code[:2]}-{stmt.sort_code[2:4]}-{stmt.sort_code[4:]}"
    with psycopg.connect(dsn) as conn, conn.cursor() as cur:
        cur.execute(INSERT, (uuid.uuid4(), stmt.period_start, stmt.period_end, uri, pages,
                             sort_code, stmt.account_number))
        return cur.rowcount == 1
