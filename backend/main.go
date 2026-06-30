// Command server is the Logbook sync backend.
//
// With no arguments it serves /health and the authenticated /sync endpoints.
// With `migrate [up|down|status]` it applies the embedded SQL migrations and
// exits — so the same image self-migrates (e.g. via the Cloud Run migrate job),
// with no source tree or Cloud SQL Auth Proxy needed. See
// docs/backend-implementation-plan.md.
package main

import (
	"context"
	"database/sql"
	"embed"
	"errors"
	"log"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"

	_ "github.com/jackc/pgx/v5/stdlib" // database/sql driver ("pgx") for goose
	"github.com/pressly/goose/v3"

	"github.com/lauri-ra/logbook/backend/internal/db"
	"github.com/lauri-ra/logbook/backend/internal/server"
)

//go:embed db/migrations/*.sql
var migrationsFS embed.FS

const migrationsDir = "db/migrations"

func main() {
	if len(os.Args) > 1 && os.Args[1] == "migrate" {
		runMigrations(os.Args[2:])
		return
	}
	runServer()
}

func runServer() {
	// Cloud Run injects PORT; 8080 is the local default.
	port := os.Getenv("PORT")
	if port == "" {
		port = "8080"
	}
	dbURL := os.Getenv("DATABASE_URL")
	if dbURL == "" {
		log.Fatal("DATABASE_URL is required")
	}
	token := os.Getenv("API_TOKEN")
	if token == "" {
		log.Fatal("API_TOKEN is required (guards /sync/*)")
	}

	ctx := context.Background()
	pool, err := db.Connect(ctx, dbURL)
	if err != nil {
		log.Fatalf("connect db: %v", err)
	}
	defer pool.Close()

	srv := &http.Server{
		Addr:         ":" + port,
		Handler:      server.New(pool, token),
		ReadTimeout:  5 * time.Second,
		WriteTimeout: 10 * time.Second,
	}

	go func() {
		log.Printf("listening on :%s", port)
		if err := srv.ListenAndServe(); err != nil && !errors.Is(err, http.ErrServerClosed) {
			log.Fatalf("server error: %v", err)
		}
	}()

	// Cloud Run sends SIGTERM before stopping the instance; shut down cleanly.
	sigCtx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	<-sigCtx.Done()

	log.Println("shutting down")
	shutdownCtx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
	defer cancel()
	if err := srv.Shutdown(shutdownCtx); err != nil {
		log.Fatalf("shutdown error: %v", err)
	}
}

// runMigrations applies the embedded migrations against DATABASE_URL. The
// optional arg is up|down|status (default up). Migrations are baked into the
// binary, so the container self-migrates with no source tree or proxy.
func runMigrations(args []string) {
	dbURL := os.Getenv("DATABASE_URL")
	if dbURL == "" {
		log.Fatal("DATABASE_URL is required")
	}
	sqlDB, err := sql.Open("pgx", dbURL)
	if err != nil {
		log.Fatalf("open db: %v", err)
	}
	defer sqlDB.Close()

	goose.SetBaseFS(migrationsFS)
	if err := goose.SetDialect("postgres"); err != nil {
		log.Fatalf("goose dialect: %v", err)
	}

	cmd := "up"
	if len(args) > 0 {
		cmd = args[0]
	}
	switch cmd {
	case "up":
		err = goose.Up(sqlDB, migrationsDir)
	case "down":
		err = goose.Down(sqlDB, migrationsDir)
	case "status":
		err = goose.Status(sqlDB, migrationsDir)
	default:
		log.Fatalf("unknown migrate command %q (want up|down|status)", cmd)
	}
	if err != nil {
		log.Fatalf("migrate %s: %v", cmd, err)
	}
	log.Printf("migrate %s: ok", cmd)
}
