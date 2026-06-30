package server

import (
	"context"
	"net/http"
	"time"

	"github.com/jackc/pgx/v5/pgtype"

	"github.com/lauri-ra/logbook/backend/internal/api"
	"github.com/lauri-ra/logbook/backend/internal/db"
)

// pullResponse returns everything changed since the cursor, grouped by entity,
// plus the cursor to use next time. Payloads share the push wire shapes.
type pullResponse struct {
	Sessions   []api.SessionPayload  `json:"sessions"`
	Routes     []api.RoutePayload    `json:"routes"`
	Attempts   []api.AttemptPayload  `json:"attempts"`
	RouteTags  []api.RouteTagPayload `json:"routeTags"`
	NextCursor time.Time             `json:"nextCursor"`
}

// handlePull returns entities (including tombstones) whose server_received_at is
// newer than the `since` cursor. An absent cursor means "everything".
func (s *Server) handlePull(w http.ResponseWriter, r *http.Request) {
	var since time.Time
	if raw := r.URL.Query().Get("since"); raw != "" {
		t, err := time.Parse(time.RFC3339, raw)
		if err != nil {
			http.Error(w, "invalid `since` (want RFC3339)", http.StatusBadRequest)
			return
		}
		since = t
	}

	resp, err := s.pull(r.Context(), since)
	if err != nil {
		http.Error(w, "internal error", http.StatusInternalServerError)
		return
	}
	writeJSON(w, http.StatusOK, resp)
}

func (s *Server) pull(ctx context.Context, since time.Time) (pullResponse, error) {
	q := db.New(s.pool)
	cursor := pgTime(since)
	resp := pullResponse{
		Sessions:   []api.SessionPayload{},
		Routes:     []api.RoutePayload{},
		Attempts:   []api.AttemptPayload{},
		RouteTags:  []api.RouteTagPayload{},
		NextCursor: since,
	}

	sessions, err := q.PullSessions(ctx, cursor)
	if err != nil {
		return resp, err
	}
	for _, row := range sessions {
		resp.Sessions = append(resp.Sessions, sessionFromRow(row))
		resp.NextCursor = laterTime(resp.NextCursor, row.ServerReceivedAt)
	}

	routes, err := q.PullRoutes(ctx, cursor)
	if err != nil {
		return resp, err
	}
	for _, row := range routes {
		resp.Routes = append(resp.Routes, routeFromRow(row))
		resp.NextCursor = laterTime(resp.NextCursor, row.ServerReceivedAt)
	}

	attempts, err := q.PullAttempts(ctx, cursor)
	if err != nil {
		return resp, err
	}
	for _, row := range attempts {
		resp.Attempts = append(resp.Attempts, attemptFromRow(row))
		resp.NextCursor = laterTime(resp.NextCursor, row.ServerReceivedAt)
	}

	tags, err := q.PullRouteTags(ctx, cursor)
	if err != nil {
		return resp, err
	}
	for _, row := range tags {
		resp.RouteTags = append(resp.RouteTags, tagFromRow(row))
		resp.NextCursor = laterTime(resp.NextCursor, row.ServerReceivedAt)
	}

	return resp, nil
}

func laterTime(cur time.Time, t pgtype.Timestamptz) time.Time {
	if t.Valid && t.Time.After(cur) {
		return t.Time
	}
	return cur
}

// --- row -> wire payload mappers -------------------------------------------

func metaFromRow(id pgtype.UUID, createdAt, updatedAt, deletedAt pgtype.Timestamptz, version int32) api.Meta {
	return api.Meta{
		ID:        uuidStr(id),
		CreatedAt: timeVal(createdAt),
		UpdatedAt: timeVal(updatedAt),
		DeletedAt: timePtr(deletedAt),
		Version:   int(version),
	}
}

func sessionFromRow(r db.Session) api.SessionPayload {
	return api.SessionPayload{
		Meta:                  metaFromRow(r.ID, r.CreatedAt, r.UpdatedAt, r.DeletedAt, r.Version),
		Date:                  timeVal(r.SessionDate),
		LocationType:          api.LocationType(r.LocationType),
		LocationName:          r.LocationName,
		NormalizedLocationKey: r.NormalizedLocationKey,
		Fatigue:               intPtr(r.Fatigue),
		Skin:                  intPtr(r.Skin),
		Sleep:                 intPtr(r.Sleep),
		WarmedUp:              boolPtr(r.WarmedUp),
		Notes:                 strPtr(r.Notes),
		StartTime:             timePtr(r.StartTime),
		EndTime:               timePtr(r.EndTime),
	}
}

func routeFromRow(r db.Route) api.RoutePayload {
	return api.RoutePayload{
		Meta:         metaFromRow(r.ID, r.CreatedAt, r.UpdatedAt, r.DeletedAt, r.Version),
		Name:         r.Name,
		Discipline:   api.Discipline(r.Discipline),
		GradeRaw:     r.GradeRaw,
		WallAngle:    enumPtr[api.WallAngle](r.WallAngle),
		LocationName: strPtr(r.LocationName),
		// TagIDs is intentionally not populated in the B5 foundation; the pull
		// client (and route↔tag reconciliation on pull) lands with multi-device.
	}
}

func attemptFromRow(r db.Attempt) api.AttemptPayload {
	return api.AttemptPayload{
		Meta:       metaFromRow(r.ID, r.CreatedAt, r.UpdatedAt, r.DeletedAt, r.Version),
		Result:     api.AttemptResult(r.Result),
		Style:      enumPtr[api.AttemptStyle](r.Style),
		OrderIndex: int(r.OrderIndex),
		SessionID:  uuidStrPtr(r.SessionID),
		RouteID:    uuidStrPtr(r.RouteID),
	}
}

func tagFromRow(r db.RouteTag) api.RouteTagPayload {
	return api.RouteTagPayload{
		Meta:           metaFromRow(r.ID, r.CreatedAt, r.UpdatedAt, r.DeletedAt, r.Version),
		Name:           r.Name,
		NormalizedName: r.NormalizedName,
	}
}
