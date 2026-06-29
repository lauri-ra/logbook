-- +goose Up

-- Day + location container for attempts. Identity (client-side) is
-- session_date (calendar day) + location_type + normalized_location_key.
CREATE TABLE sessions (
    id                      uuid PRIMARY KEY,
    created_at              timestamptz NOT NULL,
    updated_at              timestamptz NOT NULL,
    deleted_at              timestamptz,
    version                 integer     NOT NULL,
    session_date            timestamptz NOT NULL,
    location_type           text        NOT NULL,
    location_name           text        NOT NULL,
    normalized_location_key text        NOT NULL,
    fatigue                 integer,
    skin                    integer,
    sleep                   integer,
    warmed_up               boolean,
    notes                   text,
    start_time              timestamptz,
    end_time                timestamptz,
    server_received_at      timestamptz NOT NULL DEFAULT now()
);

-- Reusable route/problem referenced by attempts.
CREATE TABLE routes (
    id                 uuid PRIMARY KEY,
    created_at         timestamptz NOT NULL,
    updated_at         timestamptz NOT NULL,
    deleted_at         timestamptz,
    version            integer     NOT NULL,
    name               text        NOT NULL,
    discipline         text        NOT NULL,
    grade_raw          text        NOT NULL,
    wall_angle         text,
    location_name      text,
    server_received_at timestamptz NOT NULL DEFAULT now()
);

-- Reusable style tag applied to many routes.
CREATE TABLE route_tags (
    id                 uuid PRIMARY KEY,
    created_at         timestamptz NOT NULL,
    updated_at         timestamptz NOT NULL,
    deleted_at         timestamptz,
    version            integer     NOT NULL,
    name               text        NOT NULL,
    normalized_name    text        NOT NULL,
    server_received_at timestamptz NOT NULL DEFAULT now()
);

-- A single structured attempt event on a route within a session.
-- FKs are nullable + ON DELETE SET NULL, mirroring the iOS .nullify rule:
-- deletes are tombstones (deleted_at), never hard cascades onto entities.
CREATE TABLE attempts (
    id                 uuid PRIMARY KEY,
    created_at         timestamptz NOT NULL,
    updated_at         timestamptz NOT NULL,
    deleted_at         timestamptz,
    version            integer     NOT NULL,
    result             text        NOT NULL,
    style              text,
    order_index        integer     NOT NULL,
    session_id         uuid REFERENCES sessions(id) ON DELETE SET NULL,
    route_id           uuid REFERENCES routes(id)   ON DELETE SET NULL,
    server_received_at timestamptz NOT NULL DEFAULT now()
);

-- Route <-> RouteTag many-to-many. Membership is reconciled by the push
-- handler (Phase B4); link rows are not entities, so a hard cascade is fine.
CREATE TABLE route_tag_links (
    route_id uuid NOT NULL REFERENCES routes(id)     ON DELETE CASCADE,
    tag_id   uuid NOT NULL REFERENCES route_tags(id) ON DELETE CASCADE,
    PRIMARY KEY (route_id, tag_id)
);

-- Idempotency log: a seen op_id makes a replayed operation a no-op (Phase B4).
CREATE TABLE sync_operations (
    op_id       uuid PRIMARY KEY,
    entity      text        NOT NULL,
    entity_id   uuid        NOT NULL,
    version     integer     NOT NULL,
    received_at timestamptz NOT NULL DEFAULT now()
);

-- Indexes for sync queries.
CREATE INDEX idx_sessions_updated_at    ON sessions (updated_at);
CREATE INDEX idx_routes_updated_at      ON routes (updated_at);
CREATE INDEX idx_route_tags_updated_at  ON route_tags (updated_at);
CREATE INDEX idx_attempts_updated_at    ON attempts (updated_at);
CREATE INDEX idx_attempts_session_id    ON attempts (session_id);
CREATE INDEX idx_attempts_route_id      ON attempts (route_id);
CREATE INDEX idx_route_tag_links_tag_id ON route_tag_links (tag_id);

-- +goose Down
DROP TABLE IF EXISTS sync_operations;
DROP TABLE IF EXISTS route_tag_links;
DROP TABLE IF EXISTS attempts;
DROP TABLE IF EXISTS route_tags;
DROP TABLE IF EXISTS routes;
DROP TABLE IF EXISTS sessions;
