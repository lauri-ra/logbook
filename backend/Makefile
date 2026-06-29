# Logbook backend dev tasks. See docs/backend-implementation-plan.md.

# Load .env if present, so DATABASE_URL / API_TOKEN are available to targets.
ifneq (,$(wildcard .env))
include .env
export
endif

# Default to the local docker-compose Postgres if not provided via .env.
DATABASE_URL ?= postgres://logbook:logbook@localhost:5432/logbook?sslmode=disable

BINARY := server
GOBIN := $(shell go env GOPATH)/bin
GOOSE := $(GOBIN)/goose
SQLC := $(GOBIN)/sqlc
MIGRATIONS := db/migrations

.PHONY: run build test test-db tidy db-up db-down tools migrate migrate-down generate

run: ## Run the server locally
	go run .

build: ## Build a static binary
	CGO_ENABLED=0 go build -o $(BINARY) .

test: ## Run tests (DB tests skip unless TEST_DATABASE_URL is set)
	go test ./...

test-db: ## Run tests against local Postgres
	TEST_DATABASE_URL="$(DATABASE_URL)" go test ./...

tidy: ## Tidy go.mod / go.sum
	go mod tidy

db-up: ## Start local Postgres (docker compose)
	docker compose up -d

db-down: ## Stop local Postgres
	docker compose down

tools: ## Install goose + sqlc CLIs into GOPATH/bin
	go install github.com/pressly/goose/v3/cmd/goose@latest
	go install github.com/sqlc-dev/sqlc/cmd/sqlc@latest

migrate: ## Apply DB migrations (goose up)
	$(GOOSE) -dir $(MIGRATIONS) postgres "$(DATABASE_URL)" up

migrate-down: ## Roll back the last migration (goose down)
	$(GOOSE) -dir $(MIGRATIONS) postgres "$(DATABASE_URL)" down

generate: ## Regenerate typed queries (sqlc)
	$(SQLC) generate
