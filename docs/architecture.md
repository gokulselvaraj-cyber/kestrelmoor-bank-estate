# Architecture overview

Kestrelmoor runs a two-speed estate: the core ledger stays on the mainframe (KMLEDGER), and the digital channels
run as services on GKE in London (`europe-west2`).

## Ledger and digital

- The mainframe is the system of record for balances, interest and postings. accounts-service reads balances from
  CICS program KMBAL00 through the CICS Transaction Gateway.
- An Oracle read replica of the ledger is kept up to date every 15 minutes. Reading balances from it is behind
  the feature flag `features.balance-from-replica` (see ADR-0006).
- Outbound payments are posted to the ledger once a day: payments-service writes `KM.PAYMENTS.DAILY` at 21:00,
  and Control-M job KMEOD posts it at 21:30.

## Events

Kafka topics carry Avro events (`contracts/avro`): `accounts.opened`, `payments.settled`, `payments.failed`.
notification-consumer turns them into emails and SMS; cards-service orders a card on `accounts.opened`.

## Statements

On the last business day the mainframe writes the statement extract (KMSTMT01) and sends it to the landing zone.
On the 1st of the month at 02:00 the statements batch renders PDFs and stores them in Cloud Storage. Statement
PDFs are kept in `europe-west2` with the rest of the customer data, for 7 years.

## External parties

| Party | Used by | How |
|---|---|---|
| Clearwater Payment Network | payments-service | REST, vendored SDK |
| Northbridge FX | payments-service | gRPC quotes |
| Northgate Card Processing | cards-service | REST |
| PingPost SMS | notification-consumer | REST |
| Address lookup | customer-service | REST |
| AI gateway (internal) | customer-service | complaint summaries |

## Diagrams

See `docs/diagrams/context.mmd` and `docs/diagrams/payment-flow.puml`.
