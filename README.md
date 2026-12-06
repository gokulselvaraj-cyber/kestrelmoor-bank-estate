# Kestrelmoor retail platform

Online and mobile banking for Kestrelmoor Bank personal and business customers: accounts, payments, cards,
customer records, statements and the core ledger on the mainframe.

## What is where

| Path | What it is | Tech |
|---|---|---|
| `services/accounts-service` | Accounts, balances, funds holds, standing orders | Java 17, Spring Boot |
| `services/payments-service` | Outbound payments, limits, fraud review, Clearwater submission | Java 17, Spring Boot |
| `services/customer-service` | Customer records, KYC, consents, complaints | C# .NET 8 |
| `services/cards-service` | Debit cards | Kotlin, Spring Boot |
| `services/notification-consumer` | Emails and SMS from Kafka events | Go |
| `web/gateway-bff` | Backend for the web app | Node 20, TypeScript |
| `web/customer-portal` | Online banking web app | React 18, TypeScript |
| `batch/statements` | Monthly PDF statements | Python 3.12 |
| `batch/arrears` | Daily arrears cases for collections | Python 3.12 |
| `mainframe/` | Core ledger KMLEDGER: posting, interest, statement extract | COBOL, JCL, CICS |
| `db/` | Oracle ledger replica packages, Postgres roles and views | PL/SQL, SQL |
| `contracts/` | OpenAPI, AsyncAPI, Avro, protobuf | |
| `infra/` | Terraform (GCP), Helm, Kubernetes | |
| `vendor/clearwater-sdk` | Clearwater Payment Network SDK, vendored | Java |

## Running locally

```
docker compose up -d postgres kafka schema-registry mailhog
make run-accounts      # or run-payments, run-bff, run-portal
```

Set `LOCAL_DB_PASSWORD` first. Service secrets come from the secret store in every environment; never put them in
this repository.

## Payment limits

Customers can send up to **£20,000 a day** in total from their current accounts, and up to the same amount in a
single payment. Payments above £5,000, or above £1,000 to a payee added in the last day, go to the fraud review
queue first.

## Environments

| Environment | Cluster | URL |
|---|---|---|
| dev | retail-dev | https://dev.online.kestrelmoor.example |
| test | retail-test | https://test.online.kestrelmoor.example |
| prod | retail-prod | https://online.kestrelmoor.example |

## Contributing

Branch from `main`, open a merge request, and get approval from the code owners in `CODEOWNERS`. Changes to
`contracts/` also need the architecture group.
