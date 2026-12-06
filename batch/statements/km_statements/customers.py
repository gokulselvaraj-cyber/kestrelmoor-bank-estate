from dataclasses import dataclass

import psycopg

SQL = '''
SELECT c.customer_id, c.title, c.first_name, c.last_name,
       a.line1, a.line2, a.town, a.postcode
  FROM customer.customer c
  JOIN customer.address a ON a.customer_id = c.customer_id AND a.valid_to IS NULL
 WHERE c.customer_id = ANY(%s)
'''


@dataclass(frozen=True)
class MailingAddress:
    customer_id: str
    name: str
    lines: tuple[str, ...]


def load_addresses(dsn: str, customer_ids: list[str]) -> dict[str, MailingAddress]:
    if not customer_ids:
        return {}
    with psycopg.connect(dsn) as conn, conn.cursor() as cur:
        cur.execute(SQL, (customer_ids,))
        out = {}
        for cid, title, first, last, line1, line2, town, postcode in cur.fetchall():
            lines = tuple(x for x in (line1, line2, town, postcode) if x)
            out[cid] = MailingAddress(cid, f"{title} {first} {last}".strip(), lines)
        return out
