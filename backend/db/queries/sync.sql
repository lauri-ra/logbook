-- Sync push queries (Phase B4). Each upsert is version-gated: the ON CONFLICT
-- branch only fires when the incoming version is strictly newer, and RETURNING
-- yields a row only when something was actually written. A query that returns
-- no rows means the operation was stale (older/equal version) — not an error.

-- name: OperationExists :one
SELECT EXISTS (SELECT 1 FROM sync_operations WHERE op_id = $1);

-- name: RecordOperation :exec
INSERT INTO sync_operations (op_id, entity, entity_id, version)
VALUES ($1, $2, $3, $4);

-- name: UpsertSession :one
INSERT INTO sessions (
    id, created_at, updated_at, deleted_at, version,
    session_date, location_type, location_name, normalized_location_key,
    fatigue, skin, sleep, warmed_up, notes, start_time, end_time
) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $12, $13, $14, $15, $16)
ON CONFLICT (id) DO UPDATE SET
    updated_at = excluded.updated_at,
    deleted_at = excluded.deleted_at,
    version = excluded.version,
    session_date = excluded.session_date,
    location_type = excluded.location_type,
    location_name = excluded.location_name,
    normalized_location_key = excluded.normalized_location_key,
    fatigue = excluded.fatigue,
    skin = excluded.skin,
    sleep = excluded.sleep,
    warmed_up = excluded.warmed_up,
    notes = excluded.notes,
    start_time = excluded.start_time,
    end_time = excluded.end_time,
    server_received_at = now()
WHERE excluded.version > sessions.version
RETURNING id;

-- name: UpsertRoute :one
INSERT INTO routes (
    id, created_at, updated_at, deleted_at, version,
    name, discipline, grade_raw, wall_angle, location_name
) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)
ON CONFLICT (id) DO UPDATE SET
    updated_at = excluded.updated_at,
    deleted_at = excluded.deleted_at,
    version = excluded.version,
    name = excluded.name,
    discipline = excluded.discipline,
    grade_raw = excluded.grade_raw,
    wall_angle = excluded.wall_angle,
    location_name = excluded.location_name,
    server_received_at = now()
WHERE excluded.version > routes.version
RETURNING id;

-- name: UpsertAttempt :one
INSERT INTO attempts (
    id, created_at, updated_at, deleted_at, version,
    result, style, order_index, session_id, route_id
) VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10)
ON CONFLICT (id) DO UPDATE SET
    updated_at = excluded.updated_at,
    deleted_at = excluded.deleted_at,
    version = excluded.version,
    result = excluded.result,
    style = excluded.style,
    order_index = excluded.order_index,
    session_id = excluded.session_id,
    route_id = excluded.route_id,
    server_received_at = now()
WHERE excluded.version > attempts.version
RETURNING id;

-- name: UpsertRouteTag :one
INSERT INTO route_tags (
    id, created_at, updated_at, deleted_at, version, name, normalized_name
) VALUES ($1, $2, $3, $4, $5, $6, $7)
ON CONFLICT (id) DO UPDATE SET
    updated_at = excluded.updated_at,
    deleted_at = excluded.deleted_at,
    version = excluded.version,
    name = excluded.name,
    normalized_name = excluded.normalized_name,
    server_received_at = now()
WHERE excluded.version > route_tags.version
RETURNING id;

-- name: TombstoneSession :one
UPDATE sessions SET deleted_at = $2, updated_at = $3, version = $4, server_received_at = now()
WHERE id = $1 AND $4 > version
RETURNING id;

-- name: TombstoneRoute :one
UPDATE routes SET deleted_at = $2, updated_at = $3, version = $4, server_received_at = now()
WHERE id = $1 AND $4 > version
RETURNING id;

-- name: TombstoneAttempt :one
UPDATE attempts SET deleted_at = $2, updated_at = $3, version = $4, server_received_at = now()
WHERE id = $1 AND $4 > version
RETURNING id;

-- name: TombstoneRouteTag :one
UPDATE route_tags SET deleted_at = $2, updated_at = $3, version = $4, server_received_at = now()
WHERE id = $1 AND $4 > version
RETURNING id;

-- name: DeleteRouteTagLinks :exec
DELETE FROM route_tag_links WHERE route_id = $1;

-- name: InsertRouteTagLink :exec
INSERT INTO route_tag_links (route_id, tag_id) VALUES ($1, $2)
ON CONFLICT DO NOTHING;
