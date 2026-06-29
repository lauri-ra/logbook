package db

import (
	"context"
	"database/sql"
	"log"
	"os"
	"testing"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	_ "github.com/jackc/pgx/v5/stdlib" // registers the "pgx" database/sql driver for goose
	"github.com/pressly/goose/v3"
)

// TestMain applies migrations once against TEST_DATABASE_URL before running the
// DB tests. goose tracks applied versions, so repeated runs are no-ops.
func TestMain(m *testing.M) {
	if url := os.Getenv("TEST_DATABASE_URL"); url != "" {
		if err := migrateTestDB(url); err != nil {
			log.Fatalf("test migrate: %v", err)
		}
	}
	os.Exit(m.Run())
}

func migrateTestDB(url string) error {
	sqlDB, err := sql.Open("pgx", url)
	if err != nil {
		return err
	}
	defer sqlDB.Close()
	if err := goose.SetDialect("postgres"); err != nil {
		return err
	}
	return goose.Up(sqlDB, "../../db/migrations")
}

func testPool(t *testing.T) *pgxpool.Pool {
	t.Helper()
	url := os.Getenv("TEST_DATABASE_URL")
	if url == "" {
		t.Skip("TEST_DATABASE_URL not set; skipping DB tests (run `make db-up` then `make test-db`)")
	}
	pool, err := pgxpool.New(context.Background(), url)
	if err != nil {
		t.Fatalf("connect: %v", err)
	}
	t.Cleanup(pool.Close)
	return pool
}

// begin opens a transaction that is rolled back at test end, keeping each
// subtest isolated without leaving rows behind.
func begin(t *testing.T, pool *pgxpool.Pool) pgx.Tx {
	t.Helper()
	tx, err := pool.Begin(context.Background())
	if err != nil {
		t.Fatalf("begin: %v", err)
	}
	t.Cleanup(func() { _ = tx.Rollback(context.Background()) })
	return tx
}

func must(t *testing.T, err error) {
	t.Helper()
	if err != nil {
		t.Fatalf("query: %v", err)
	}
}

func TestSchema(t *testing.T) {
	pool := testPool(t)
	ctx := context.Background()

	t.Run("all tables exist", func(t *testing.T) {
		for _, tbl := range []string{"sessions", "routes", "attempts", "route_tags", "route_tag_links", "sync_operations"} {
			var exists bool
			must(t, pool.QueryRow(ctx,
				`SELECT EXISTS (SELECT FROM information_schema.tables WHERE table_name = $1)`, tbl).Scan(&exists))
			if !exists {
				t.Fatalf("table %s missing", tbl)
			}
		}
	})

	t.Run("enum and nullable round-trip", func(t *testing.T) {
		tx := begin(t, pool)
		var routeID string
		must(t, tx.QueryRow(ctx, `
			INSERT INTO routes (id, created_at, updated_at, version, name, discipline, grade_raw, wall_angle)
			VALUES (gen_random_uuid(), now(), now(), 1, 'Test Route', 'sport', '7a+', 'overhang')
			RETURNING id::text`).Scan(&routeID))

		var discipline, grade string
		var wallAngle, locationName *string
		must(t, tx.QueryRow(ctx,
			`SELECT discipline, grade_raw, wall_angle, location_name FROM routes WHERE id = $1`, routeID).
			Scan(&discipline, &grade, &wallAngle, &locationName))

		if discipline != "sport" || grade != "7a+" {
			t.Fatalf("enum round-trip: got %q / %q", discipline, grade)
		}
		if wallAngle == nil || *wallAngle != "overhang" {
			t.Fatalf("wall_angle round-trip: %v", wallAngle)
		}
		if locationName != nil {
			t.Fatalf("expected NULL location_name, got %q", *locationName)
		}
	})

	t.Run("attempt FK set null on session hard-delete", func(t *testing.T) {
		tx := begin(t, pool)
		var sessionID, routeID, attemptID string
		must(t, tx.QueryRow(ctx, `
			INSERT INTO sessions (id, created_at, updated_at, version, session_date, location_type, location_name, normalized_location_key)
			VALUES (gen_random_uuid(), now(), now(), 1, now(), 'indoor', 'Boulderhouse', 'boulderhouse')
			RETURNING id::text`).Scan(&sessionID))
		must(t, tx.QueryRow(ctx, `
			INSERT INTO routes (id, created_at, updated_at, version, name, discipline, grade_raw)
			VALUES (gen_random_uuid(), now(), now(), 1, 'R', 'boulder', '6A')
			RETURNING id::text`).Scan(&routeID))
		must(t, tx.QueryRow(ctx, `
			INSERT INTO attempts (id, created_at, updated_at, version, result, order_index, session_id, route_id)
			VALUES (gen_random_uuid(), now(), now(), 1, 'sent', 0, $1, $2)
			RETURNING id::text`, sessionID, routeID).Scan(&attemptID))

		if _, err := tx.Exec(ctx, `DELETE FROM sessions WHERE id = $1`, sessionID); err != nil {
			t.Fatalf("delete session: %v", err)
		}

		var sid *string
		must(t, tx.QueryRow(ctx, `SELECT session_id::text FROM attempts WHERE id = $1`, attemptID).Scan(&sid))
		if sid != nil {
			t.Fatalf("expected session_id NULL after hard-delete, got %q", *sid)
		}
	})

	t.Run("route-tag link", func(t *testing.T) {
		tx := begin(t, pool)
		var routeID, tagID string
		must(t, tx.QueryRow(ctx, `
			INSERT INTO routes (id, created_at, updated_at, version, name, discipline, grade_raw)
			VALUES (gen_random_uuid(), now(), now(), 1, 'R', 'sport', '6a')
			RETURNING id::text`).Scan(&routeID))
		must(t, tx.QueryRow(ctx, `
			INSERT INTO route_tags (id, created_at, updated_at, version, name, normalized_name)
			VALUES (gen_random_uuid(), now(), now(), 1, 'Crimpy', 'crimpy')
			RETURNING id::text`).Scan(&tagID))

		if _, err := tx.Exec(ctx, `INSERT INTO route_tag_links (route_id, tag_id) VALUES ($1, $2)`, routeID, tagID); err != nil {
			t.Fatalf("link: %v", err)
		}
		var n int
		must(t, tx.QueryRow(ctx,
			`SELECT count(*) FROM route_tag_links WHERE route_id = $1 AND tag_id = $2`, routeID, tagID).Scan(&n))
		if n != 1 {
			t.Fatalf("want 1 link, got %d", n)
		}
	})

	t.Run("sync_operations dedup by op_id", func(t *testing.T) {
		tx := begin(t, pool)
		var opID string
		must(t, tx.QueryRow(ctx, `
			INSERT INTO sync_operations (op_id, entity, entity_id, version)
			VALUES (gen_random_uuid(), 'route', gen_random_uuid(), 1)
			RETURNING op_id::text`).Scan(&opID))

		_, err := tx.Exec(ctx, `
			INSERT INTO sync_operations (op_id, entity, entity_id, version)
			VALUES ($1, 'route', gen_random_uuid(), 1)`, opID)
		if err == nil {
			t.Fatal("expected duplicate op_id to violate the primary key")
		}
	})
}
