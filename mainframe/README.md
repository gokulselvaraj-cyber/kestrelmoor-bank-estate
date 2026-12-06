# KMLEDGER (mainframe)

Core ledger. Source of truth for balances, interest and postings.

| Member | What it does |
|---|---|
| KMPOST01 | Posts the day's payments from KM.PAYMENTS.DAILY |
| KMEODCHK | Checks posting control totals |
| KMINT01 | Daily interest accrual, pays on the last business night of the month |
| KMSTMT01 | Monthly statement extract |
| KMBAL00 | CICS balance enquiry (transaction KMBI) |
| KMFEE01 | Monthly account fees from KM.LEDGER.FEEPARM |
| KMDORM01 | Marks accounts dormant after 15 months with no posting |
| KMDDR01 | Credits back returned direct debits; blocks the account when the payer has died |

Schedules are in `schedules/KMLEDGER.controlm`. Copybooks are in `copybooks/`.
