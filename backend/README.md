# Logbook Backend

The remote source of truth for the Logbook iOS app — a Go sync service backed by
PostgreSQL. See `docs/backend-implementation-plan.md` for the full plan.

## Stack

- Go (`net/http`) on Cloud Run
- PostgreSQL (Neon in prod, Docker Postgres locally)
- `pgx` driver, `sqlc` queries, `goose` migrations (from Phase B1)

## Quickstart

```sh
cp .env.example .env      # adjust if needed
make db-up                # start local Postgres
make run                  # start the server (http://localhost:8080)
curl localhost:8080/health
```

## Common tasks

| Command | What it does |
| --- | --- |
| `make run` | Run the server locally |
| `make build` | Build a static binary |
| `make test` | Run tests |
| `make db-up` / `make db-down` | Start / stop local Postgres |
| `make migrate` | Apply DB migrations (Phase B1) |
| `make generate` | Regenerate sqlc query code (Phase B1) |
