// Package api defines the sync wire contract (request payloads) and their
// validation. The HTTP handlers that consume it arrive in Phases B3/B4.
package api

// Enum values mirror the iOS raw values exactly, so client and server agree by
// construction. Validation here is membership-only; the client owns richer
// rules (e.g. which grades are valid for a discipline).

type Entity string

const (
	EntitySession  Entity = "session"
	EntityRoute    Entity = "route"
	EntityAttempt  Entity = "attempt"
	EntityRouteTag Entity = "routeTag"
)

func (e Entity) Valid() bool {
	switch e {
	case EntitySession, EntityRoute, EntityAttempt, EntityRouteTag:
		return true
	}
	return false
}

type Op string

const (
	OpUpsert Op = "upsert"
	OpDelete Op = "delete"
)

func (o Op) Valid() bool { return o == OpUpsert || o == OpDelete }

type Discipline string

const (
	DisciplineSport   Discipline = "sport"
	DisciplineBoulder Discipline = "boulder"
)

func (d Discipline) Valid() bool { return d == DisciplineSport || d == DisciplineBoulder }

type LocationType string

const (
	LocationIndoor  LocationType = "indoor"
	LocationOutdoor LocationType = "outdoor"
)

func (l LocationType) Valid() bool { return l == LocationIndoor || l == LocationOutdoor }

type WallAngle string

const (
	WallSlab     WallAngle = "slab"
	WallVertical WallAngle = "vertical"
	WallOverhang WallAngle = "overhang"
	WallRoof     WallAngle = "roof"
)

func (w WallAngle) Valid() bool {
	switch w {
	case WallSlab, WallVertical, WallOverhang, WallRoof:
		return true
	}
	return false
}

type AttemptResult string

const (
	ResultSent AttemptResult = "sent"
	ResultHung AttemptResult = "hung"
	ResultFell AttemptResult = "fell"
)

func (r AttemptResult) Valid() bool {
	switch r {
	case ResultSent, ResultHung, ResultFell:
		return true
	}
	return false
}

type AttemptStyle string

const (
	StyleLead    AttemptStyle = "lead"
	StyleTopRope AttemptStyle = "topRope"
)

func (s AttemptStyle) Valid() bool { return s == StyleLead || s == StyleTopRope }
