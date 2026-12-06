# 0004. Customer data stays in the UK

- Status: Accepted
- Date: 2023-06-20

## Decision

All customer personal data, including statements and documents, is stored and processed only in the GCP London region (`europe-west2`). Backups use the same region. No customer data in multi-region or US locations.

## Why

Our regulator and our customer terms promise UK residency. Any exception needs the Data Protection Officer's written approval.
