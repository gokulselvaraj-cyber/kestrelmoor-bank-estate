# Runbook: Mainframe end of day

1. KMEOD waits for KM.PAYMENTS.DAILY. If the payments export did not run, run DailyExportJob by hand from the payments-service admin endpoint, then release KMPAYW in Control-M.
2. KMEODCHK RC 8 means the posted count does not match the file. Do not rerun KMPOST01 before the ledger team has looked.
