# Runbook: Notifications dead-lettered

1. Read the reasons from `notifications.dlq`.
2. Fix the cause, then replay the messages with the dlq-replay tool.
