# Local development shortcuts. See README.md.
.PHONY: up down run-accounts run-payments run-customer run-bff run-portal test

up:
	docker compose up -d postgres kafka schema-registry mailhog

down:
	docker compose down

run-accounts:
	cd services/accounts-service && mvn spring-boot:run -Dspring-boot.run.profiles=dev

run-payments:
	cd services/payments-service && mvn spring-boot:run -Dspring-boot.run.profiles=dev

run-customer:
	cd services/customer-service && dotnet run --project src/Kestrelmoor.Customer

run-bff:
	cd web/gateway-bff && npm run dev

run-portal:
	cd web/customer-portal && npm run dev

test:
	cd services/accounts-service && mvn -q test
	cd services/payments-service && mvn -q test
	cd services/notification-consumer && go test ./...
	cd batch/statements && PYTHONPATH=. pytest -q
	cd batch/arrears && PYTHONPATH=. pytest -q
