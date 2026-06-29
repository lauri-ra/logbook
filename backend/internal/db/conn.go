// Package db holds the database connection helper and the sqlc-generated
// queries and models (see sqlc.yaml; regenerate with `make generate`).
package db

import (
	"context"

	"github.com/jackc/pgx/v5/pgxpool"
)

// Connect opens a pooled connection to the given Postgres URL.
func Connect(ctx context.Context, url string) (*pgxpool.Pool, error) {
	return pgxpool.New(ctx, url)
}
