#!/usr/bin/env bash
# Runs Flyway migrations for the Maven services against an environment's database before a deploy.
# cards-service (Gradle) runs its migrations at start-up.
set -euo pipefail

env="${1:?env}"
for svc in accounts-service payments-service; do
  echo "migrating $svc"
  (cd "services/$svc" && mvn -q flyway:migrate \
     -Dflyway.url="jdbc:postgresql://kmbank-${env}.sql.kestrelmoor.internal:5432/kmbank" \
     -Dflyway.user="${FLYWAY_USER:?}" -Dflyway.password="${FLYWAY_PASSWORD:?}") || exit 1
done
