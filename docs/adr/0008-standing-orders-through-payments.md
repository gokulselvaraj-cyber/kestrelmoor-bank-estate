# 0008. Standing orders go through payments-service

- Status: Accepted
- Date: 2026-05-06

## Decision

accounts-service pays standing orders by calling payments-service with its own token on behalf of the customer, so limits and review rules apply in the same way as app payments.

## Why

One place for payment rules.
