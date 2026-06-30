# Logbook backend dev tasks. See docs/backend-implementation-plan.md.

# Load .env if present, so DATABASE_URL / API_TOKEN are available to targets.
ifneq (,$(wildcard .env))
include .env
export
endif

# Default to the local docker-compose Postgres if not provided via .env.
DATABASE_URL ?= postgres://logbook:logbook@localhost:5432/logbook?sslmode=disable

BINARY := server
GOBIN  := $(shell go env GOPATH)/bin
SQLC   := $(GOBIN)/sqlc

# Deploy knobs (see infra/README.md).
REGION ?= europe-north1
TAG    ?= v1

.PHONY: run build test test-db tidy db-up db-down tools generate \
        migrate migrate-down migrate-status push-image deploy migrate-prod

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

tools: ## Install the sqlc CLI (goose is used as a library, no CLI needed)
	go install github.com/sqlc-dev/sqlc/cmd/sqlc@latest

generate: ## Regenerate typed queries (sqlc)
	$(SQLC) generate

# --- migrations (run via the server binary's embedded SQL) -----------------

migrate: ## Apply DB migrations (up)
	DATABASE_URL="$(DATABASE_URL)" go run . migrate up

migrate-down: ## Roll back the last migration
	DATABASE_URL="$(DATABASE_URL)" go run . migrate down

migrate-status: ## Show migration status
	DATABASE_URL="$(DATABASE_URL)" go run . migrate status

# --- deploy (requires gcloud + terraform; see infra/README.md) -------------

push-image: ## Build + push the image to Artifact Registry via Cloud Build
	gcloud builds submit . --tag "$$(cd infra && terraform output -raw artifact_registry_repo)/logbook-api:$(TAG)"

deploy: ## Apply Terraform with the pushed image (updates service + migrate job)
	cd infra && terraform apply -var="image=$$(terraform output -raw artifact_registry_repo)/logbook-api:$(TAG)"

migrate-prod: ## Run migrations in Cloud Run (executes the migrate job)
	gcloud run jobs execute logbook-migrate --region "$(REGION)" --wait
