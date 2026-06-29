package api

import (
	"encoding/json"
	"fmt"
	"strings"

	"github.com/google/uuid"
)

// ValidationError identifies the offending field and a human-readable reason.
type ValidationError struct {
	Field string
	Msg   string
}

func (e *ValidationError) Error() string { return fmt.Sprintf("%s: %s", e.Field, e.Msg) }

func invalid(field, msg string) error { return &ValidationError{Field: field, Msg: msg} }

// ValidatePushRequest validates the envelope and every operation, failing on
// the first problem with an indexed, descriptive error.
func ValidatePushRequest(r PushRequest) error {
	if len(r.Operations) == 0 {
		return invalid("operations", "must not be empty")
	}
	for i, op := range r.Operations {
		if err := ValidateOperation(op); err != nil {
			return fmt.Errorf("operations[%d]: %w", i, err)
		}
	}
	return nil
}

// ValidateOperation validates one operation's envelope and decoded payload.
// Upserts get full domain validation; deletes only need valid meta + a tombstone
// marker, since the payload may carry just id/version.
func ValidateOperation(op Operation) error {
	if err := validateUUID("opId", op.OpID); err != nil {
		return err
	}
	if !op.Entity.Valid() {
		return invalid("entity", fmt.Sprintf("unknown entity %q", op.Entity))
	}
	if !op.Op.Valid() {
		return invalid("op", fmt.Sprintf("unknown op %q", op.Op))
	}

	meta, validatePayload, err := decodePayload(op.Entity, op.Payload)
	if err != nil {
		return invalid("payload", err.Error())
	}
	if err := meta.validate(); err != nil {
		return err
	}

	switch op.Op {
	case OpDelete:
		if meta.DeletedAt == nil {
			return invalid("deletedAt", "required for a delete operation")
		}
	case OpUpsert:
		if err := validatePayload(); err != nil {
			return err
		}
	}
	return nil
}

// decodePayload unmarshals the raw payload for the given entity and returns its
// meta plus a closure that runs the entity's domain validation.
func decodePayload(entity Entity, raw json.RawMessage) (Meta, func() error, error) {
	switch entity {
	case EntitySession:
		var p SessionPayload
		if err := json.Unmarshal(raw, &p); err != nil {
			return Meta{}, nil, err
		}
		return p.Meta, p.Validate, nil
	case EntityRoute:
		var p RoutePayload
		if err := json.Unmarshal(raw, &p); err != nil {
			return Meta{}, nil, err
		}
		return p.Meta, p.Validate, nil
	case EntityAttempt:
		var p AttemptPayload
		if err := json.Unmarshal(raw, &p); err != nil {
			return Meta{}, nil, err
		}
		return p.Meta, p.Validate, nil
	case EntityRouteTag:
		var p RouteTagPayload
		if err := json.Unmarshal(raw, &p); err != nil {
			return Meta{}, nil, err
		}
		return p.Meta, p.Validate, nil
	}
	return Meta{}, nil, fmt.Errorf("unknown entity %q", entity)
}

func (m Meta) validate() error {
	if err := validateUUID("id", m.ID); err != nil {
		return err
	}
	if m.Version < 1 {
		return invalid("version", "must be >= 1")
	}
	if m.CreatedAt.IsZero() {
		return invalid("createdAt", "required")
	}
	if m.UpdatedAt.IsZero() {
		return invalid("updatedAt", "required")
	}
	return nil
}

func (p SessionPayload) Validate() error {
	if !p.LocationType.Valid() {
		return invalid("locationType", fmt.Sprintf("invalid value %q", p.LocationType))
	}
	if strings.TrimSpace(p.LocationName) == "" {
		return invalid("locationName", "required")
	}
	if strings.TrimSpace(p.NormalizedLocationKey) == "" {
		return invalid("normalizedLocationKey", "required")
	}
	if p.Date.IsZero() {
		return invalid("date", "required")
	}
	if err := validateRating("fatigue", p.Fatigue); err != nil {
		return err
	}
	if err := validateRating("skin", p.Skin); err != nil {
		return err
	}
	if err := validateRating("sleep", p.Sleep); err != nil {
		return err
	}
	if p.StartTime != nil && p.EndTime != nil && p.EndTime.Before(*p.StartTime) {
		return invalid("endTime", "must be on or after startTime")
	}
	return nil
}

// Validate applies thin route checks. Validating that gradeRaw is a real grade
// for the discipline is intentionally left to the client (the iOS app owns the
// French/Font grade ladders); duplicating them here would re-derive client
// logic the plan deliberately keeps off the server.
func (p RoutePayload) Validate() error {
	if strings.TrimSpace(p.Name) == "" {
		return invalid("name", "required")
	}
	if !p.Discipline.Valid() {
		return invalid("discipline", fmt.Sprintf("invalid value %q", p.Discipline))
	}
	if strings.TrimSpace(p.GradeRaw) == "" {
		return invalid("gradeRaw", "required")
	}
	if p.WallAngle != nil && !p.WallAngle.Valid() {
		return invalid("wallAngle", fmt.Sprintf("invalid value %q", *p.WallAngle))
	}
	for i, id := range p.TagIDs {
		if err := validateUUID(fmt.Sprintf("tagIds[%d]", i), id); err != nil {
			return err
		}
	}
	return nil
}

func (p AttemptPayload) Validate() error {
	if !p.Result.Valid() {
		return invalid("result", fmt.Sprintf("invalid value %q", p.Result))
	}
	if p.Style != nil && !p.Style.Valid() {
		return invalid("style", fmt.Sprintf("invalid value %q", *p.Style))
	}
	if p.OrderIndex < 0 {
		return invalid("orderIndex", "must be >= 0")
	}
	if p.SessionID != nil {
		if err := validateUUID("sessionId", *p.SessionID); err != nil {
			return err
		}
	}
	if p.RouteID != nil {
		if err := validateUUID("routeId", *p.RouteID); err != nil {
			return err
		}
	}
	return nil
}

func (p RouteTagPayload) Validate() error {
	if strings.TrimSpace(p.Name) == "" {
		return invalid("name", "required")
	}
	if strings.TrimSpace(p.NormalizedName) == "" {
		return invalid("normalizedName", "required")
	}
	return nil
}

func validateUUID(field, s string) error {
	if s == "" {
		return invalid(field, "required")
	}
	if _, err := uuid.Parse(s); err != nil {
		return invalid(field, "must be a valid UUID")
	}
	return nil
}

func validateRating(field string, v *int) error {
	if v == nil {
		return nil
	}
	if *v < 1 || *v > 5 {
		return invalid(field, "must be between 1 and 5")
	}
	return nil
}
