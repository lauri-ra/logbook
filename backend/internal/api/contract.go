package api

import (
	"encoding/json"
	"fmt"
	"time"
)

// Meta holds the sync-ready fields present on every entity payload. Field names
// are the camelCase keys the iOS client will encode.
type Meta struct {
	ID        string     `json:"id"`
	CreatedAt time.Time  `json:"createdAt"`
	UpdatedAt time.Time  `json:"updatedAt"`
	DeletedAt *time.Time `json:"deletedAt,omitempty"`
	Version   int        `json:"version"`
}

// SessionPayload is the wire form of a ClimbSession.
type SessionPayload struct {
	Meta
	Date                  time.Time    `json:"date"`
	LocationType          LocationType `json:"locationType"`
	LocationName          string       `json:"locationName"`
	NormalizedLocationKey string       `json:"normalizedLocationKey"`
	Fatigue               *int         `json:"fatigue,omitempty"`
	Skin                  *int         `json:"skin,omitempty"`
	Sleep                 *int         `json:"sleep,omitempty"`
	WarmedUp              *bool        `json:"warmedUp,omitempty"`
	Notes                 *string      `json:"notes,omitempty"`
	StartTime             *time.Time   `json:"startTime,omitempty"`
	EndTime               *time.Time   `json:"endTime,omitempty"`
}

// RoutePayload is the wire form of a Route. TagIDs carries the route↔tag
// membership; the push handler reconciles it into route_tag_links (Phase B4).
type RoutePayload struct {
	Meta
	Name         string     `json:"name"`
	Discipline   Discipline `json:"discipline"`
	GradeRaw     string     `json:"gradeRaw"`
	WallAngle    *WallAngle `json:"wallAngle,omitempty"`
	LocationName *string    `json:"locationName,omitempty"`
	TagIDs       []string   `json:"tagIds,omitempty"`
}

// AttemptPayload is the wire form of an Attempt. SessionID/RouteID are nullable,
// mirroring the iOS nullify relationship.
type AttemptPayload struct {
	Meta
	Result     AttemptResult `json:"result"`
	Style      *AttemptStyle `json:"style,omitempty"`
	OrderIndex int           `json:"orderIndex"`
	SessionID  *string       `json:"sessionId,omitempty"`
	RouteID    *string       `json:"routeId,omitempty"`
}

// RouteTagPayload is the wire form of a RouteTag.
type RouteTagPayload struct {
	Meta
	Name           string `json:"name"`
	NormalizedName string `json:"normalizedName"`
}

// Operation is a single sync operation in a push batch.
type Operation struct {
	OpID    string          `json:"opId"`
	Entity  Entity          `json:"entity"`
	Op      Op              `json:"op"`
	Payload json.RawMessage `json:"payload"`
}

// PushRequest is the body of POST /sync/push.
type PushRequest struct {
	Operations []Operation `json:"operations"`
}

// DecodePayload decodes the operation payload into the concrete type for its
// entity: one of *SessionPayload, *RoutePayload, *AttemptPayload, or
// *RouteTagPayload. Callers should validate first via ValidateOperation.
func (op Operation) DecodePayload() (any, error) {
	switch op.Entity {
	case EntitySession:
		var p SessionPayload
		if err := json.Unmarshal(op.Payload, &p); err != nil {
			return nil, err
		}
		return &p, nil
	case EntityRoute:
		var p RoutePayload
		if err := json.Unmarshal(op.Payload, &p); err != nil {
			return nil, err
		}
		return &p, nil
	case EntityAttempt:
		var p AttemptPayload
		if err := json.Unmarshal(op.Payload, &p); err != nil {
			return nil, err
		}
		return &p, nil
	case EntityRouteTag:
		var p RouteTagPayload
		if err := json.Unmarshal(op.Payload, &p); err != nil {
			return nil, err
		}
		return &p, nil
	}
	return nil, fmt.Errorf("unknown entity %q", op.Entity)
}
