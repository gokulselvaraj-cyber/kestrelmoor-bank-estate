# 0003. Kafka with Avro for domain events

- Status: Accepted
- Date: 2023-05-11

## Decision

Services publish domain events to Kafka with Avro schemas registered in the schema registry. Schemas live in `contracts/avro` and are backwards compatible.

## Why

Notification and card ordering are asynchronous and must not slow down the customer's request.
