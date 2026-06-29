package api

import (
	"encoding/json"
	"strings"
	"testing"
	"time"
)

func ptr[T any](v T) *T { return &v }

const testID = "11111111-1111-1111-1111-111111111111"

func validMeta() Meta {
	ts := time.Date(2026, 1, 2, 10, 0, 0, 0, time.UTC)
	return Meta{ID: testID, CreatedAt: ts, UpdatedAt: ts, Version: 1}
}

func validSession() SessionPayload {
	return SessionPayload{
		Meta:                  validMeta(),
		Date:                  time.Date(2026, 1, 2, 0, 0, 0, 0, time.UTC),
		LocationType:          LocationIndoor,
		LocationName:          "Boulderhouse",
		NormalizedLocationKey: "boulderhouse",
	}
}

func validRoute() RoutePayload {
	return RoutePayload{Meta: validMeta(), Name: "Test Route", Discipline: DisciplineSport, GradeRaw: "7a+"}
}

func validAttempt() AttemptPayload {
	return AttemptPayload{Meta: validMeta(), Result: ResultSent, OrderIndex: 0}
}

func validRouteTag() RouteTagPayload {
	return RouteTagPayload{Meta: validMeta(), Name: "Crimpy", NormalizedName: "crimpy"}
}

func TestPayloadValidate(t *testing.T) {
	tests := []struct {
		name     string
		validate func() error
		wantErr  bool
	}{
		{"valid session", validSession().Validate, false},
		{"session bad location type", func() error { p := validSession(); p.LocationType = "gym"; return p.Validate() }, true},
		{"session fatigue too high", func() error { p := validSession(); p.Fatigue = ptr(6); return p.Validate() }, true},
		{"session fatigue too low", func() error { p := validSession(); p.Fatigue = ptr(0); return p.Validate() }, true},
		{"session valid fatigue", func() error { p := validSession(); p.Fatigue = ptr(3); return p.Validate() }, false},
		{"session end before start", func() error {
			p := validSession()
			start := time.Date(2026, 1, 2, 18, 0, 0, 0, time.UTC)
			end := start.Add(-time.Hour)
			p.StartTime, p.EndTime = &start, &end
			return p.Validate()
		}, true},
		{"session end after start", func() error {
			p := validSession()
			start := time.Date(2026, 1, 2, 18, 0, 0, 0, time.UTC)
			end := start.Add(time.Hour)
			p.StartTime, p.EndTime = &start, &end
			return p.Validate()
		}, false},
		{"session blank location name", func() error { p := validSession(); p.LocationName = "  "; return p.Validate() }, true},

		{"valid route", validRoute().Validate, false},
		{"route bad discipline", func() error { p := validRoute(); p.Discipline = "trad"; return p.Validate() }, true},
		{"route bad wall angle", func() error { p := validRoute(); p.WallAngle = ptr(WallAngle("steep")); return p.Validate() }, true},
		{"route valid wall angle", func() error { p := validRoute(); p.WallAngle = ptr(WallOverhang); return p.Validate() }, false},
		{"route empty grade", func() error { p := validRoute(); p.GradeRaw = ""; return p.Validate() }, true},
		{"route bad tag id", func() error { p := validRoute(); p.TagIDs = []string{"not-a-uuid"}; return p.Validate() }, true},
		{"route good tag id", func() error { p := validRoute(); p.TagIDs = []string{testID}; return p.Validate() }, false},

		{"valid attempt", validAttempt().Validate, false},
		{"attempt bad result", func() error { p := validAttempt(); p.Result = "flashed"; return p.Validate() }, true},
		{"attempt bad style", func() error { p := validAttempt(); p.Style = ptr(AttemptStyle("solo")); return p.Validate() }, true},
		{"attempt valid style", func() error { p := validAttempt(); p.Style = ptr(StyleLead); return p.Validate() }, false},
		{"attempt negative order", func() error { p := validAttempt(); p.OrderIndex = -1; return p.Validate() }, true},

		{"valid route tag", validRouteTag().Validate, false},
		{"route tag empty name", func() error { p := validRouteTag(); p.Name = ""; return p.Validate() }, true},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if err := tt.validate(); (err != nil) != tt.wantErr {
				t.Fatalf("got err = %v, wantErr = %v", err, tt.wantErr)
			}
		})
	}
}

func op(t *testing.T, entity Entity, o Op, payload any) Operation {
	t.Helper()
	raw, err := json.Marshal(payload)
	if err != nil {
		t.Fatalf("marshal payload: %v", err)
	}
	return Operation{OpID: testID, Entity: entity, Op: o, Payload: raw}
}

func TestValidateOperation(t *testing.T) {
	t.Run("valid upsert", func(t *testing.T) {
		if err := ValidateOperation(op(t, EntityRoute, OpUpsert, validRoute())); err != nil {
			t.Fatalf("unexpected: %v", err)
		}
	})
	t.Run("bad opId", func(t *testing.T) {
		o := op(t, EntityRoute, OpUpsert, validRoute())
		o.OpID = "nope"
		if err := ValidateOperation(o); err == nil {
			t.Fatal("expected bad opId error")
		}
	})
	t.Run("unknown entity", func(t *testing.T) {
		if err := ValidateOperation(Operation{OpID: testID, Entity: "widget", Op: OpUpsert, Payload: json.RawMessage(`{}`)}); err == nil {
			t.Fatal("expected unknown entity error")
		}
	})
	t.Run("unknown op", func(t *testing.T) {
		if err := ValidateOperation(op(t, EntityRoute, "patch", validRoute())); err == nil {
			t.Fatal("expected unknown op error")
		}
	})
	t.Run("meta version too low", func(t *testing.T) {
		r := validRoute()
		r.Version = 0
		if err := ValidateOperation(op(t, EntityRoute, OpUpsert, r)); err == nil {
			t.Fatal("expected version error")
		}
	})
	t.Run("malformed payload", func(t *testing.T) {
		bad := Operation{OpID: testID, Entity: EntityRoute, Op: OpUpsert, Payload: json.RawMessage(`{"version":"x"}`)}
		if err := ValidateOperation(bad); err == nil {
			t.Fatal("expected decode error")
		}
	})
	t.Run("delete requires deletedAt", func(t *testing.T) {
		if err := ValidateOperation(op(t, EntityRoute, OpDelete, validRoute())); err == nil {
			t.Fatal("expected missing deletedAt error")
		}
	})
	t.Run("valid delete with minimal payload", func(t *testing.T) {
		m := validMeta()
		now := m.UpdatedAt
		m.DeletedAt = &now
		// No name/discipline/grade — deletes only need valid meta + a tombstone.
		if err := ValidateOperation(op(t, EntityRoute, OpDelete, RoutePayload{Meta: m})); err != nil {
			t.Fatalf("unexpected: %v", err)
		}
	})
}

func TestValidatePushRequest(t *testing.T) {
	t.Run("empty operations", func(t *testing.T) {
		if err := ValidatePushRequest(PushRequest{}); err == nil {
			t.Fatal("expected empty error")
		}
	})
	t.Run("valid batch", func(t *testing.T) {
		req := PushRequest{Operations: []Operation{
			op(t, EntitySession, OpUpsert, validSession()),
			op(t, EntityRoute, OpUpsert, validRoute()),
			op(t, EntityAttempt, OpUpsert, validAttempt()),
			op(t, EntityRouteTag, OpUpsert, validRouteTag()),
		}}
		if err := ValidatePushRequest(req); err != nil {
			t.Fatalf("unexpected: %v", err)
		}
	})
	t.Run("reports offending operation index", func(t *testing.T) {
		bad := validRoute()
		bad.Discipline = "trad"
		req := PushRequest{Operations: []Operation{
			op(t, EntitySession, OpUpsert, validSession()),
			op(t, EntityRoute, OpUpsert, bad),
		}}
		err := ValidatePushRequest(req)
		if err == nil {
			t.Fatal("expected error")
		}
		if !strings.Contains(err.Error(), "operations[1]") {
			t.Fatalf("expected operation index in error, got: %v", err)
		}
	})
}
