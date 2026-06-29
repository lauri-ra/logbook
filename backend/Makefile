# Logbook backend dev tasks. See docs/backend-implementation-plan.md.

# Load .env if present, so DATABASE_URL / API_TOKEN are available to targets.
ifneq (,$(wildcard .env))
include .env
export
endif

BINARY := server

.PHONY: run build test tidy db-up db-down migrate generate

run: ## Run the server locally
	go run .

build: ## Build a static binary
	CGO_ENABLED=0 go build -o $(BINARY) .

test: ## Run all tests
	go test ./...

tidy: ## Tidy go.mod / go.sum
	go mod tidy

db-up: ## Start local Postgres (docker compose)
	docker compose up -d

db-down: ## Stop local Postgres
	docker compose down

# --- Wired in Phase B1 ---
migrate: ## Apply DB migrations (goose)
	@echo "migrate: wired in Phase B1 (goose)"

generate: ## Regenerate typed queries (sqlc)
	@echo "generate: wired in Phase B1 (sqlc)"
