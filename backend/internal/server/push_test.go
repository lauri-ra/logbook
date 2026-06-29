package server

import (
	"bytes"
	"context"
	"database/sql"
	"encoding/json"
	"log"
	"net/http"
	"net/http/httptest"
	"os"
	"testing"
	"time"

	"github.com/google/uuid"
	"github.com/jackc/pgx/v5/pgxpool"
	_ "github.com/jackc/pgx/v5/stdlib" // registers the "pgx" database/sql driver for goose
	"github.com/pressly/goose/v3"

	"github.com/lauri-ra/logbook/backend/internal/api"
)

const (
	testToken     = "test-token"
	migrationsDir = "../../db/migrations"
)

var testTime = time.Date(2026, 1, 2, 10, 0, 0, 0, time.UTC)

func TestMain(m *testing.M) {
	if url := os.Getenv("TEST_DATABASE_URL"); url != "" {
		sqlDB, err := sql.Open("pgx", url)
		if err != nil {
			log.Fatalf("open: %v", err)
		}
		if err := goose.SetDialect("postgres"); err != nil {
			log.Fatalf("dialect: %v", err)
		}
		if err := goose.Up(sqlDB, migrationsDir); err != nil {
			log.Fatalf("migrate: %v", err)
		}
		sqlDB.Close()
	}
	os.Exit(m.Run())
}

// --- harness ---------------------------------------------------------------

func newServer(t *testing.T) (http.Handler, *pgxpool.Pool) {
	t.Helper()
	url := os.Getenv("TEST_DATABASE_URL")
	if url == "" {
		t.Skip("TEST_DATABASE_URL not set; run `make db-up` then `make test-db`")
	}
	pool, err := pgxpool.New(context.Background(), url)
	if err != nil {
		t.Fatalf("connect: %v", err)
	}
	t.Cleanup(pool.Close)
	if _, err := pool.Exec(context.Background(),
		`TRUNCATE sessions, routes, attempts, route_tags, route_tag_links, sync_operations CASCADE`); err != nil {
		t.Fatalf("reset: %v", err)
	}
	return New(pool, testToken), pool
}

func newID() string { return uuid.NewString() }

func mkOp(t *testing.T, entity api.Entity, op api.Op, opID string, payload any) api.Operation {
	t.Helper()
	raw, err := json.Marshal(payload)
	if err != nil {
		t.Fatalf("marshal payload: %v", err)
	}
	return api.Operation{OpID: opID, Entity: entity, Op: op, Payload: raw}
}

func doPush(t *testing.T, h http.Handler, ops ...api.Operation) pushResponse {
	t.Helper()
	body, _ := json.Marshal(api.PushRequest{Operations: ops})
	req := httptest.NewRequest(http.MethodPost, "/sync/push", bytes.NewReader(body))
	req.Header.Set("Authorization", "Bearer "+testToken)
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, req)
	if rec.Code != http.StatusOK {
		t.Fatalf("push code = %d, body = %s", rec.Code, rec.Body.String())
	}
	var resp pushResponse
	if err := json.Unmarshal(rec.Body.Bytes(), &resp); err != nil {
		t.Fatalf("decode response: %v", err)
	}
	return resp
}

func statusByOp(resp pushResponse) map[string]string {
	m := make(map[string]string, len(resp.Results))
	for _, r := range resp.Results {
		m[r.OpID] = r.Status
	}
	return m
}

func count(t *testing.T, pool *pgxpool.Pool, table string) int {
	t.Helper()
	var n int
	if err := pool.QueryRow(context.Background(), "SELECT count(*) FROM "+table).Scan(&n); err != nil {
		t.Fatalf("count %s: %v", table, err)
	}
	return n
}

func routeState(t *testing.T, pool *pgxpool.Pool, id string) (version int, deleted bool, grade string) {
	t.Helper()
	var del *time.Time
	if err := pool.QueryRow(context.Background(),
		`SELECT version, deleted_at, grade_raw FROM routes WHERE id = $1`, id).Scan(&version, &del, &grade); err != nil {
		t.Fatalf("route state: %v", err)
	}
	return version, del != nil, grade
}

// --- payload builders ------------------------------------------------------

func sessionPayload(id string, version int) api.SessionPayload {
	return api.SessionPayload{
		Meta:                  api.Meta{ID: id, CreatedAt: testTime, UpdatedAt: testTime, Version: version},
		Date:                  testTime,
		LocationType:          api.LocationIndoor,
		LocationName:          "Boulderhouse",
		NormalizedLocationKey: "boulderhouse",
	}
}

func routePayload(id string, version int) api.RoutePayload {
	return api.RoutePayload{
		Meta:       api.Meta{ID: id, CreatedAt: testTime, UpdatedAt: testTime, Version: version},
		Name:       "Route",
		Discipline: api.DisciplineSport,
		GradeRaw:   "7a",
	}
}

func attemptPayload(id string, version int) api.AttemptPayload {
	return api.AttemptPayload{
		Meta:       api.Meta{ID: id, CreatedAt: testTime, UpdatedAt: testTime, Version: version},
		Result:     api.ResultSent,
		OrderIndex: 0,
	}
}

func tagPayload(id string, version int) api.RouteTagPayload {
	return api.RouteTagPayload{
		Meta:           api.Meta{ID: id, CreatedAt: testTime, UpdatedAt: testTime, Version: version},
		Name:           "Crimpy",
		NormalizedName: "crimpy",
	}
}

// --- tests -----------------------------------------------------------------

func TestPush_NewEntitiesLand(t *testing.T) {
	h, pool := newServer(t)
	ctx := context.Background()

	sessID, routeID, tagID, attID := newID(), newID(), newID(), newID()
	route := routePayload(routeID, 1)
	route.TagIDs = []string{tagID}
	att := attemptPayload(attID, 1)
	att.SessionID = &sessID
	att.RouteID = &routeID

	resp := doPush(t, h,
		mkOp(t, api.EntitySession, api.OpUpsert, newID(), sessionPayload(sessID, 1)),
		mkOp(t, api.EntityRoute, api.OpUpsert, newID(), route),
		mkOp(t, api.EntityRouteTag, api.OpUpsert, newID(), tagPayload(tagID, 1)),
		mkOp(t, api.EntityAttempt, api.OpUpsert, newID(), att),
	)
	for _, r := range resp.Results {
		if r.Status != statusApplied {
			t.Fatalf("op %s = %s, want applied", r.OpID, r.Status)
		}
	}

	for table, want := range map[string]int{
		"sessions": 1, "routes": 1, "attempts": 1, "route_tags": 1, "route_tag_links": 1,
	} {
		if got := count(t, pool, table); got != want {
			t.Fatalf("%s count = %d, want %d", table, got, want)
		}
	}

	var sid, rid string
	if err := pool.QueryRow(ctx,
		`SELECT session_id::text, route_id::text FROM attempts WHERE id = $1`, attID).Scan(&sid, &rid); err != nil {
		t.Fatalf("attempt fks: %v", err)
	}
	if sid != sessID || rid != routeID {
		t.Fatalf("attempt FKs = %s / %s, want %s / %s", sid, rid, sessID, routeID)
	}
}

func TestPush_IdempotentReplay(t *testing.T) {
	h, pool := newServer(t)
	opID := newID()
	op := mkOp(t, api.EntityRoute, api.OpUpsert, opID, routePayload(newID(), 1))

	if got := statusByOp(doPush(t, h, op))[opID]; got != statusApplied {
		t.Fatalf("first push = %s, want applied", got)
	}
	if got := statusByOp(doPush(t, h, op))[opID]; got != statusDuplicate {
		t.Fatalf("replay = %s, want duplicate", got)
	}
	if got := count(t, pool, "routes"); got != 1 {
		t.Fatalf("routes = %d, want 1 (no duplicate row)", got)
	}
	if got := count(t, pool, "sync_operations"); got != 1 {
		t.Fatalf("sync_operations = %d, want 1", got)
	}
}

func TestPush_StaleVersion(t *testing.T) {
	h, pool := newServer(t)
	routeID := newID()

	op2 := newID()
	r2 := routePayload(routeID, 2)
	r2.GradeRaw = "8a"
	if got := statusByOp(doPush(t, h, mkOp(t, api.EntityRoute, api.OpUpsert, op2, r2)))[op2]; got != statusApplied {
		t.Fatalf("v2 = %s, want applied", got)
	}

	op1 := newID()
	r1 := routePayload(routeID, 1)
	r1.GradeRaw = "6a"
	if got := statusByOp(doPush(t, h, mkOp(t, api.EntityRoute, api.OpUpsert, op1, r1)))[op1]; got != statusStale {
		t.Fatalf("v1 = %s, want stale", got)
	}
	if ver, _, grade := routeState(t, pool, routeID); ver != 2 || grade != "8a" {
		t.Fatalf("stale push mutated row: ver=%d grade=%s", ver, grade)
	}

	op3 := newID()
	r3 := routePayload(routeID, 3)
	r3.GradeRaw = "8b"
	if got := statusByOp(doPush(t, h, mkOp(t, api.EntityRoute, api.OpUpsert, op3, r3)))[op3]; got != statusApplied {
		t.Fatalf("v3 = %s, want applied", got)
	}
	if ver, _, grade := routeState(t, pool, routeID); ver != 3 || grade != "8b" {
		t.Fatalf("v3 not applied: ver=%d grade=%s", ver, grade)
	}
}

func TestPush_Delete(t *testing.T) {
	h, pool := newServer(t)
	routeID := newID()

	doPush(t, h, mkOp(t, api.EntityRoute, api.OpUpsert, newID(), routePayload(routeID, 1)))

	del := routePayload(routeID, 2)
	tombstoned := testTime.Add(time.Hour)
	del.DeletedAt = &tombstoned
	del.UpdatedAt = tombstoned
	opID := newID()
	if got := statusByOp(doPush(t, h, mkOp(t, api.EntityRoute, api.OpDelete, opID, del)))[opID]; got != statusApplied {
		t.Fatalf("delete = %s, want applied", got)
	}

	if ver, deleted, _ := routeState(t, pool, routeID); !deleted || ver != 2 {
		t.Fatalf("not tombstoned: ver=%d deleted=%v", ver, deleted)
	}
	if got := count(t, pool, "routes"); got != 1 {
		t.Fatalf("routes = %d, want 1 (tombstone, not hard delete)", got)
	}
}

func TestPush_InvalidOpSkipped(t *testing.T) {
	h, pool := newServer(t)

	bad := routePayload(newID(), 1)
	bad.Discipline = "trad"
	badOp, goodOp := newID(), newID()

	resp := doPush(t, h,
		mkOp(t, api.EntityRoute, api.OpUpsert, badOp, bad),
		mkOp(t, api.EntityRoute, api.OpUpsert, goodOp, routePayload(newID(), 1)),
	)
	sb := statusByOp(resp)
	if sb[badOp] != statusInvalid {
		t.Fatalf("bad op = %s, want invalid", sb[badOp])
	}
	if sb[goodOp] != statusApplied {
		t.Fatalf("good op = %s, want applied", sb[goodOp])
	}
	if got := count(t, pool, "routes"); got != 1 {
		t.Fatalf("routes = %d, want 1 (only the valid op lands)", got)
	}
}

func TestPush_DependencyOrder(t *testing.T) {
	h, pool := newServer(t)
	ctx := context.Background()

	sessID, routeID, attID := newID(), newID(), newID()
	att := attemptPayload(attID, 1)
	att.SessionID = &sessID
	att.RouteID = &routeID

	// Attempt listed first, before the parents it references.
	resp := doPush(t, h,
		mkOp(t, api.EntityAttempt, api.OpUpsert, newID(), att),
		mkOp(t, api.EntityRoute, api.OpUpsert, newID(), routePayload(routeID, 1)),
		mkOp(t, api.EntitySession, api.OpUpsert, newID(), sessionPayload(sessID, 1)),
	)
	for _, r := range resp.Results {
		if r.Status != statusApplied {
			t.Fatalf("op %s = %s, want applied", r.OpID, r.Status)
		}
	}

	var sid, rid string
	if err := pool.QueryRow(ctx,
		`SELECT session_id::text, route_id::text FROM attempts WHERE id = $1`, attID).Scan(&sid, &rid); err != nil {
		t.Fatalf("attempt fks: %v", err)
	}
	if sid != sessID || rid != routeID {
		t.Fatalf("attempt FKs not set: sid=%s rid=%s", sid, rid)
	}
}
