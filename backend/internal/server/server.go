// Package server wires the HTTP surface: routing, the bearer-token middleware,
// and the sync push handler.
package server

import (
	"encoding/json"
	"net/http"

	"github.com/jackc/pgx/v5/pgxpool"
)

// Server holds the dependencies shared by the handlers.
type Server struct {
	pool  *pgxpool.Pool
	token string
}

// New builds the HTTP handler. /health is open; /sync/* requires the token.
func New(pool *pgxpool.Pool, token string) http.Handler {
	s := &Server{pool: pool, token: token}
	mux := http.NewServeMux()
	mux.HandleFunc("GET /health", s.handleHealth)
	mux.Handle("POST /sync/push", s.bearerAuth(http.HandlerFunc(s.handlePush)))
	mux.Handle("GET /sync/pull", s.bearerAuth(http.HandlerFunc(s.handlePull)))
	return mux
}

// handleHealth is an unauthenticated liveness + DB-reachability check.
func (s *Server) handleHealth(w http.ResponseWriter, r *http.Request) {
	if err := s.pool.Ping(r.Context()); err != nil {
		writeJSON(w, http.StatusServiceUnavailable, map[string]string{"status": "db_unavailable"})
		return
	}
	writeJSON(w, http.StatusOK, map[string]string{"status": "ok"})
}

func writeJSON(w http.ResponseWriter, status int, v any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(v)
}
