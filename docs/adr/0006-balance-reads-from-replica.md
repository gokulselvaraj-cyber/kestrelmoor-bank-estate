# 0006. Read balances from the Oracle replica

- Status: Proposed
- Date: 2025-11-03

## Decision

accounts-service may read balances from the Oracle ledger replica instead of CICS, behind the flag `features.balance-from-replica`. The flag is on in dev and test. It stays off in production until the replica reconciliation report has been clean for 30 days and the ledger team signs it off.

## Why

CICS capacity is limited at month end. The replica lags the ledger by up to 15 minutes.
