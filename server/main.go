package main

import (
	"context"
	"crypto/sha256"
	"embed"
	"errors"
	"fmt"
	"io/fs"
	"log/slog"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
)

//go:embed migrations/*.sql
var migrations embed.FS

type postgresStore struct {
	pool *pgxpool.Pool
}

func (s postgresStore) findRoom(ctx context.Context, hash [sha256.Size]byte) (room, error) {
	var result room
	err := s.pool.QueryRow(ctx, `
		SELECT rooms.id, rooms.name
		FROM invitations
		JOIN rooms ON rooms.id = invitations.room_id
		WHERE invitations.code_hash = $1
		  AND (invitations.expires_at IS NULL OR invitations.expires_at > now())
	`, hash[:]).Scan(&result.ID, &result.Name)
	if errors.Is(err, pgx.ErrNoRows) {
		return room{}, errInvitation
	}
	return result, err
}

func (s postgresStore) initialize(ctx context.Context, devCode string) error {
	return pgx.BeginFunc(ctx, s.pool, func(tx pgx.Tx) error {
		// Serialize schema creation and seeding across startup processes.
		if _, err := tx.Exec(ctx, "SELECT pg_advisory_xact_lock(75263801)"); err != nil {
			return err
		}
		if err := applyMigrations(ctx, tx); err != nil {
			return err
		}
		if devCode == "" {
			return nil
		}
		if _, err := tx.Exec(ctx, `
			INSERT INTO rooms (id, name) VALUES ('voice-dev', 'Тестовая комната')
			ON CONFLICT (id) DO NOTHING
		`); err != nil {
			return err
		}
		hash := sha256.Sum256([]byte(devCode))
		_, err := tx.Exec(ctx, `
			INSERT INTO invitations (id, room_id, code_hash) VALUES ('local-dev', 'voice-dev', $1)
			ON CONFLICT (id) DO UPDATE SET code_hash = excluded.code_hash
		`, hash[:])
		return err
	})
}

func applyMigrations(ctx context.Context, tx pgx.Tx) error {
	if _, err := tx.Exec(ctx, "CREATE TABLE IF NOT EXISTS schema_migrations (name text PRIMARY KEY, applied_at timestamptz NOT NULL DEFAULT now())"); err != nil {
		return err
	}
	files, err := fs.Glob(migrations, "migrations/*.sql")
	if err != nil {
		return err
	}
	for _, file := range files {
		var applied bool
		err := tx.QueryRow(ctx, "SELECT EXISTS(SELECT 1 FROM schema_migrations WHERE name = $1)", file).Scan(&applied)
		if err != nil {
			return err
		}
		if applied {
			continue
		}
		sql, err := migrations.ReadFile(file)
		if err != nil {
			return err
		}
		if _, err := tx.Exec(ctx, string(sql)); err != nil {
			return fmt.Errorf("apply %s: %w", file, err)
		}
		if _, err := tx.Exec(ctx, "INSERT INTO schema_migrations (name) VALUES ($1)", file); err != nil {
			return err
		}
	}
	return nil
}

func main() {
	if len(os.Args) == 2 && os.Args[1] == "ready" {
		probe := http.Client{Timeout: 2 * time.Second}
		response, err := probe.Get("http://127.0.0.1:8080/readyz")
		if err != nil {
			os.Exit(1)
		}
		response.Body.Close()
		if response.StatusCode != http.StatusOK {
			os.Exit(1)
		}
		return
	}
	if err := run(); err != nil {
		slog.Error("Voysik API stopped", "error", err)
		os.Exit(1)
	}
}

func run() error {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()

	issuer, err := newTokenIssuer(
		os.Getenv("VOYSIK_LIVEKIT_URL"),
		os.Getenv("VOYSIK_LIVEKIT_KEY"),
		os.Getenv("VOYSIK_LIVEKIT_SECRET"),
	)
	if err != nil {
		return err
	}
	dsn := os.Getenv("VOYSIK_DATABASE_URL")
	if dsn == "" {
		return errors.New("VOYSIK_DATABASE_URL is required")
	}
	startup, cancel := context.WithTimeout(ctx, 10*time.Second)
	defer cancel()
	pool, err := pgxpool.New(startup, dsn)
	if err != nil {
		return errors.New("invalid database configuration")
	}
	defer pool.Close()

	store := postgresStore{pool: pool}
	devInvite := os.Getenv("VOYSIK_DEV_INVITE")
	if err := store.initialize(startup, devInvite); err != nil {
		return fmt.Errorf("initialize database: %w", err)
	}
	if password := os.Getenv("VOYSIK_DEV_ACCOUNT_PASSWORD"); password != "" {
		if !validNewPassword(password) {
			return errors.New("invalid development account password")
		}
		if err := store.seedDevelopmentAccount(startup, password, os.Getenv("VOYSIK_DEV_ACCOUNT_PROFILE_ID")); err != nil {
			return fmt.Errorf("initialize development account: %w", err)
		}
	}
	if _, err := pool.Exec(startup, "DELETE FROM account_sessions WHERE expires_at <= now()"); err != nil {
		return fmt.Errorf("clean expired account sessions: %w", err)
	}
	cancel()

	address := os.Getenv("VOYSIK_LISTEN_ADDR")
	if address == "" {
		address = "127.0.0.1:8080"
	}
	accounts := &accountServer{
		store: store, registrationOpen: os.Getenv("VOYSIK_ALLOW_REGISTRATION") == "true",
		passwordSlots: make(chan struct{}, 4),
	}
	api := &apiServer{ready: pool.Ping, tokens: issuer, accounts: accounts}
	if devInvite != "" {
		api.findRoom = store.findRoom
	}
	server := &http.Server{
		Addr:              address,
		Handler:           api.routes(),
		ReadHeaderTimeout: 5 * time.Second,
		ReadTimeout:       10 * time.Second,
		WriteTimeout:      10 * time.Second,
		IdleTimeout:       60 * time.Second,
	}
	serve := make(chan error, 1)
	go func() {
		slog.Info("Voysik API starting", "address", address)
		serve <- server.ListenAndServe()
	}()
	select {
	case err := <-serve:
		return err
	case <-ctx.Done():
		shutdown, cancel := context.WithTimeout(context.Background(), 5*time.Second)
		defer cancel()
		return server.Shutdown(shutdown)
	}
}
