# Runbook: Payments failing

1. Check the Clearwater status page and the `ClearwaterLatencyHigh` alert.
2. Look at payments-service logs for `CW_` reason codes.
3. If Clearwater is down, put the banner on the portal; payments stay in the review queue or fail cleanly.
