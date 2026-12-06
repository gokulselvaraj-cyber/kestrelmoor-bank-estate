#!/usr/bin/env bash
# Smoke test after a deploy: health endpoints only, no customer data.
set -euo pipefail

env="${1:?env}"
fail=0
for svc in accounts-service payments-service cards-service; do
  url="http://${svc}.${env}.kestrelmoor.internal:8080/actuator/health/readiness"
  if curl -fsS --max-time 5 "$url" >/dev/null; then
    echo "ok   $svc"
  else
    echo "FAIL $svc ($url)"
    fail=1
  fi
done
for svc in customer-service gateway-bff; do
  path=$([[ "$svc" == customer-service ]] && echo /health || echo /healthz)
  if curl -fsS --max-time 5 "http://${svc}.${env}.kestrelmoor.internal:8080${path}" >/dev/null; then
    echo "ok   $svc"
  else
    echo "FAIL $svc"
    fail=1
  fi
done
exit $fail
