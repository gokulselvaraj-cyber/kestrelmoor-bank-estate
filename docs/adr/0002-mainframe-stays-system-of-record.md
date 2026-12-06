# 0002. The mainframe ledger stays the system of record

- Status: Accepted
- Date: 2023-03-02

## Decision

The digital platform does not keep its own balances. Balances come from KMLEDGER through CICS, and postings reach the ledger through the end-of-day batch.

## Why

Moving the ledger is a multi-year programme. Until then every service treats the ledger as the truth.
