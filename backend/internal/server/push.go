package server

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"sort"

	"github.com/jackc/pgx/v5"

	"github.com/lauri-ra/logbook/backend/internal/api"
	"github.com/lauri-ra/logbook/backend/internal/db"
)

const (
	statusApplied   = "applied"
	statusDuplicate = "duplicate"
	statusStale     = "stale"
	statusInvalid   = "invalid"
)

type opResult struct {
	OpID   string `json:"opId"`
	Status string `json:"status"`
}

type pushResponse struct {
	Results []opResult `json:"results"`
}

// handlePush ingests a batch of sync operations and returns a per-operation
// result. A malformed request envelope is a 400; individual bad operations come
// back as "invalid" with a 200.
func (s *Server) handlePush(w http.ResponseWriter, r *http.Request) {
	var req api.PushRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		http.Error(w, "invalid JSON body", http.StatusBadRequest)
		return
	}
	if len(req.Operations) == 0 {
		http.Error(w, "operations must not be empty", http.StatusBadRequest)
		return
	}

	results, err := s.applyBatch(r.Context(), req.Operations)
	if err != nil {
		http.Error(w, "internal error", http.StatusInternalServerError)
		return
	}
	writeJSON(w, http.StatusOK, pushResponse{Results: results})
}

// applyBatch applies every operation inside a single transaction. Parents are
// processed before children so attempt/link foreign keys are satisfied, and
// route↔tag links are reconciled in a final pass once routes and tags exist.
func (s *Server) applyBatch(ctx context.Context, ops []api.Operation) ([]opResult, error) {
	results := make([]opResult, len(ops))

	tx, err := s.pool.Begin(ctx)
	if err != nil {
		return nil, err
	}
	defer tx.Rollback(ctx)
	q := db.New(tx)

	type tagJob struct {
		routeID string
		tagIDs  []string
	}
	var tagJobs []tagJob

	for _, i := range dependencyOrder(ops) {
		op := ops[i]

		if err := api.ValidateOperation(op); err != nil {
			results[i] = opResult{op.OpID, statusInvalid}
			continue
		}

		exists, err := q.OperationExists(ctx, pgUUID(op.OpID))
		if err != nil {
			return nil, err
		}
		if exists {
			results[i] = opResult{op.OpID, statusDuplicate}
			continue
		}

		out, err := applyOne(ctx, q, op)
		if err != nil {
			return nil, err
		}

		if out.applied {
			results[i] = opResult{op.OpID, statusApplied}
			if op.Entity == api.EntityRoute && op.Op == api.OpUpsert {
				tagJobs = append(tagJobs, tagJob{routeID: out.entityID, tagIDs: out.tagIDs})
			}
		} else {
			results[i] = opResult{op.OpID, statusStale}
		}

		// Record every processed op (applied or stale) so a replay is a duplicate.
		if err := q.RecordOperation(ctx, db.RecordOperationParams{
			OpID:     pgUUID(op.OpID),
			Entity:   string(op.Entity),
			EntityID: pgUUID(out.entityID),
			Version:  int32(out.version),
		}); err != nil {
			return nil, err
		}
	}

	for _, job := range tagJobs {
		if err := q.DeleteRouteTagLinks(ctx, pgUUID(job.routeID)); err != nil {
			return nil, err
		}
		for _, tagID := range job.tagIDs {
			if err := q.InsertRouteTagLink(ctx, db.InsertRouteTagLinkParams{
				RouteID: pgUUID(job.routeID),
				TagID:   pgUUID(tagID),
			}); err != nil {
				return nil, err
			}
		}
	}

	if err := tx.Commit(ctx); err != nil {
		return nil, err
	}
	return results, nil
}

// dependencyOrder returns operation indices ordered parents-before-children,
// stable within a tier so causal client ordering is preserved.
func dependencyOrder(ops []api.Operation) []int {
	priority := map[api.Entity]int{
		api.EntitySession:  0,
		api.EntityRoute:    1,
		api.EntityRouteTag: 2,
		api.EntityAttempt:  3,
	}
	idx := make([]int, len(ops))
	for i := range ops {
		idx[i] = i
	}
	sort.SliceStable(idx, func(a, b int) bool {
		return priority[ops[idx[a]].Entity] < priority[ops[idx[b]].Entity]
	})
	return idx
}

type applyOutcome struct {
	applied  bool
	entityID string
	version  int
	tagIDs   []string
}

// applyOne runs the version-gated upsert or tombstone for a single operation.
func applyOne(ctx context.Context, q *db.Queries, op api.Operation) (applyOutcome, error) {
	payload, err := op.DecodePayload()
	if err != nil {
		return applyOutcome{}, err
	}

	switch p := payload.(type) {
	case *api.SessionPayload:
		out := applyOutcome{entityID: p.ID, version: p.Version}
		if op.Op == api.OpDelete {
			out.applied, err = oneRow(q.TombstoneSession(ctx, db.TombstoneSessionParams{
				ID: pgUUID(p.ID), DeletedAt: pgTimePtr(p.DeletedAt), UpdatedAt: pgTime(p.UpdatedAt), Version: int32(p.Version),
			}))
		} else {
			out.applied, err = oneRow(q.UpsertSession(ctx, db.UpsertSessionParams{
				ID:                    pgUUID(p.ID),
				CreatedAt:             pgTime(p.CreatedAt),
				UpdatedAt:             pgTime(p.UpdatedAt),
				DeletedAt:             pgTimePtr(p.DeletedAt),
				Version:               int32(p.Version),
				SessionDate:           pgTime(p.Date),
				LocationType:          string(p.LocationType),
				LocationName:          p.LocationName,
				NormalizedLocationKey: p.NormalizedLocationKey,
				Fatigue:               pgIntPtr(p.Fatigue),
				Skin:                  pgIntPtr(p.Skin),
				Sleep:                 pgIntPtr(p.Sleep),
				WarmedUp:              pgBoolPtr(p.WarmedUp),
				Notes:                 pgTextPtr(p.Notes),
				StartTime:             pgTimePtr(p.StartTime),
				EndTime:               pgTimePtr(p.EndTime),
			}))
		}
		return out, err

	case *api.RoutePayload:
		out := applyOutcome{entityID: p.ID, version: p.Version, tagIDs: p.TagIDs}
		if op.Op == api.OpDelete {
			out.applied, err = oneRow(q.TombstoneRoute(ctx, db.TombstoneRouteParams{
				ID: pgUUID(p.ID), DeletedAt: pgTimePtr(p.DeletedAt), UpdatedAt: pgTime(p.UpdatedAt), Version: int32(p.Version),
			}))
		} else {
			out.applied, err = oneRow(q.UpsertRoute(ctx, db.UpsertRouteParams{
				ID:           pgUUID(p.ID),
				CreatedAt:    pgTime(p.CreatedAt),
				UpdatedAt:    pgTime(p.UpdatedAt),
				DeletedAt:    pgTimePtr(p.DeletedAt),
				Version:      int32(p.Version),
				Name:         p.Name,
				Discipline:   string(p.Discipline),
				GradeRaw:     p.GradeRaw,
				WallAngle:    pgTextEnum(p.WallAngle),
				LocationName: pgTextPtr(p.LocationName),
			}))
		}
		return out, err

	case *api.AttemptPayload:
		out := applyOutcome{entityID: p.ID, version: p.Version}
		if op.Op == api.OpDelete {
			out.applied, err = oneRow(q.TombstoneAttempt(ctx, db.TombstoneAttemptParams{
				ID: pgUUID(p.ID), DeletedAt: pgTimePtr(p.DeletedAt), UpdatedAt: pgTime(p.UpdatedAt), Version: int32(p.Version),
			}))
		} else {
			out.applied, err = oneRow(q.UpsertAttempt(ctx, db.UpsertAttemptParams{
				ID:         pgUUID(p.ID),
				CreatedAt:  pgTime(p.CreatedAt),
				UpdatedAt:  pgTime(p.UpdatedAt),
				DeletedAt:  pgTimePtr(p.DeletedAt),
				Version:    int32(p.Version),
				Result:     string(p.Result),
				Style:      pgTextEnum(p.Style),
				OrderIndex: int32(p.OrderIndex),
				SessionID:  pgUUIDPtr(p.SessionID),
				RouteID:    pgUUIDPtr(p.RouteID),
			}))
		}
		return out, err

	case *api.RouteTagPayload:
		out := applyOutcome{entityID: p.ID, version: p.Version}
		if op.Op == api.OpDelete {
			out.applied, err = oneRow(q.TombstoneRouteTag(ctx, db.TombstoneRouteTagParams{
				ID: pgUUID(p.ID), DeletedAt: pgTimePtr(p.DeletedAt), UpdatedAt: pgTime(p.UpdatedAt), Version: int32(p.Version),
			}))
		} else {
			out.applied, err = oneRow(q.UpsertRouteTag(ctx, db.UpsertRouteTagParams{
				ID:             pgUUID(p.ID),
				CreatedAt:      pgTime(p.CreatedAt),
				UpdatedAt:      pgTime(p.UpdatedAt),
				DeletedAt:      pgTimePtr(p.DeletedAt),
				Version:        int32(p.Version),
				Name:           p.Name,
				NormalizedName: p.NormalizedName,
			}))
		}
		return out, err
	}
	return applyOutcome{}, errors.New("unhandled payload type")
}

// oneRow maps a version-gated query result to applied/stale: a returned row is
// "applied", no row is "stale" (gate failed), and any other error propagates.
func oneRow(_ any, err error) (bool, error) {
	if errors.Is(err, pgx.ErrNoRows) {
		return false, nil
	}
	if err != nil {
		return false, err
	}
	return true, nil
}
