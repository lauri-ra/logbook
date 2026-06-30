package server

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"net/url"
	"testing"
	"time"

	"github.com/lauri-ra/logbook/backend/internal/api"
)

func doPull(t *testing.T, h http.Handler, since time.Time) pullResponse {
	t.Helper()
	target := "/sync/pull"
	if !since.IsZero() {
		target += "?since=" + url.QueryEscape(since.Format(time.RFC3339Nano))
	}
	req := httptest.NewRequest(http.MethodGet, target, nil)
	req.Header.Set("Authorization", "Bearer "+testToken)
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, req)
	if rec.Code != http.StatusOK {
		t.Fatalf("pull code = %d, body = %s", rec.Code, rec.Body.String())
	}
	var resp pullResponse
	if err := json.Unmarshal(rec.Body.Bytes(), &resp); err != nil {
		t.Fatalf("decode response: %v", err)
	}
	return resp
}

func TestPull_ReturnsChangedSince(t *testing.T) {
	h, _ := newServer(t)
	sessID, routeID := newID(), newID()
	doPush(t, h,
		mkOp(t, api.EntitySession, api.OpUpsert, newID(), sessionPayload(sessID, 1)),
		mkOp(t, api.EntityRoute, api.OpUpsert, newID(), routePayload(routeID, 1)),
	)

	resp := doPull(t, h, time.Time{}) // no cursor → full snapshot
	if len(resp.Sessions) != 1 || len(resp.Routes) != 1 {
		t.Fatalf("got %d sessions, %d routes; want 1/1", len(resp.Sessions), len(resp.Routes))
	}
	if resp.Sessions[0].ID != sessID || resp.Routes[0].ID != routeID {
		t.Fatalf("unexpected ids: %s / %s", resp.Sessions[0].ID, resp.Routes[0].ID)
	}

	// Pulling again from the returned cursor yields nothing new.
	empty := doPull(t, h, resp.NextCursor)
	if n := len(empty.Sessions) + len(empty.Routes) + len(empty.Attempts) + len(empty.RouteTags); n != 0 {
		t.Fatalf("expected empty pull after cursor, got %d rows", n)
	}
}

func TestPull_IncludesTombstones(t *testing.T) {
	h, _ := newServer(t)
	routeID := newID()
	doPush(t, h, mkOp(t, api.EntityRoute, api.OpUpsert, newID(), routePayload(routeID, 1)))

	del := routePayload(routeID, 2)
	tombstoned := testTime.Add(time.Hour)
	del.DeletedAt = &tombstoned
	del.UpdatedAt = tombstoned
	doPush(t, h, mkOp(t, api.EntityRoute, api.OpDelete, newID(), del))

	resp := doPull(t, h, time.Time{})
	if len(resp.Routes) != 1 {
		t.Fatalf("got %d routes, want 1", len(resp.Routes))
	}
	if resp.Routes[0].DeletedAt == nil {
		t.Fatal("expected tombstoned route to carry deletedAt")
	}
	if resp.Routes[0].Version != 2 {
		t.Fatalf("route version = %d, want 2", resp.Routes[0].Version)
	}
}

func TestPull_EmptyWhenNothingChanged(t *testing.T) {
	h, _ := newServer(t)
	resp := doPull(t, h, time.Time{})
	if n := len(resp.Sessions) + len(resp.Routes) + len(resp.Attempts) + len(resp.RouteTags); n != 0 {
		t.Fatalf("expected empty pull, got %d rows", n)
	}
}

func TestPull_BadCursorIs400(t *testing.T) {
	h, _ := newServer(t)
	req := httptest.NewRequest(http.MethodGet, "/sync/pull?since=not-a-time", nil)
	req.Header.Set("Authorization", "Bearer "+testToken)
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, req)
	if rec.Code != http.StatusBadRequest {
		t.Fatalf("code = %d, want 400", rec.Code)
	}
}

func TestPull_RequiresToken(t *testing.T) {
	h, _ := newServer(t)
	req := httptest.NewRequest(http.MethodGet, "/sync/pull", nil)
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, req)
	if rec.Code != http.StatusUnauthorized {
		t.Fatalf("code = %d, want 401", rec.Code)
	}
}
