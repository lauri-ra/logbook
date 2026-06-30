-- Pull queries (Phase B5, foundation). The cursor is server-clock based:
-- return every row whose server_received_at is newer than the cursor, INCLUDING
-- tombstones (deleted_at set), so a client learns about deletions too.

-- name: PullSessions :many
SELECT * FROM sessions WHERE server_received_at > $1 ORDER BY server_received_at, id;

-- name: PullRoutes :many
SELECT * FROM routes WHERE server_received_at > $1 ORDER BY server_received_at, id;

-- name: PullAttempts :many
SELECT * FROM attempts WHERE server_received_at > $1 ORDER BY server_received_at, id;

-- name: PullRouteTags :many
SELECT * FROM route_tags WHERE server_received_at > $1 ORDER BY server_received_at, id;
