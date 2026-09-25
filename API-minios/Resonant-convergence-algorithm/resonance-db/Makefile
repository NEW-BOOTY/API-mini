# © 2025 Devin B. Royal — Resonance DB Master Makefile
.PHONY: build run-dev run-compose run-helm test bench clean

build:
	@mkdir -p bin
	go build -o bin/resonance-db ./cmd/resonance-db

run-dev: build
	CONFIG=./configs/dev.yaml ./bin/resonance-db

run-compose:
	docker compose -f ./compose/docker-compose.yaml up -d

run-helm:
	helm upgrade --install resonance-db ./helm/resonance-db -f ./helm/resonance-db/values.yaml

test:
	bash ./scripts/smoke_test.sh

bench:
	bash ./scripts/benchmark.sh

clean:
	rm -rf bin/resonance-db
