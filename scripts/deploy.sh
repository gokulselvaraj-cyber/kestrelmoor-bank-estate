#!/usr/bin/env bash
# Deploy one service to one environment with the shared chart.
# Usage: scripts/deploy.sh <service> <env> <image-tag>
set -euo pipefail

service="${1:?service}"
env="${2:?env (dev|test|prod)}"
tag="${3:?image tag}"

case "$env" in
  dev|test|prod) ;;
  *) echo "unknown environment: $env" >&2; exit 2 ;;
esac

values="infra/helm/values-${service}-${env}.yaml"
if [[ ! -f "$values" ]]; then
  echo "no values file: $values" >&2
  exit 2
fi

gcloud container clusters get-credentials "retail-${env}" --region europe-west2 --project "km-retail-${env}"
helm upgrade --install "$service" infra/helm/km-service \
  --namespace retail \
  --values "$values" \
  --set image.tag="$tag" \
  --wait --timeout 10m

kubectl -n retail rollout status "deployment/${service}" --timeout=5m
