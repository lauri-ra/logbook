-- Starter read queries to exercise sqlc codegen. The sync upsert / idempotency
-- queries are added in Phase B4.

-- name: GetSession :one
SELECT * FROM sessions WHERE id = $1;

-- name: GetRoute :one
SELECT * FROM routes WHERE id = $1;

-- name: GetAttempt :one
SELECT * FROM attempts WHERE id = $1;

-- name: GetRouteTag :one
SELECT * FROM route_tags WHERE id = $1;

-- name: ListLiveSessions :many
SELECT * FROM sessions
WHERE deleted_at IS NULL
ORDER BY session_date DESC;

-- name: CountSyncOperations :one
SELECT count(*) FROM sync_operations;
